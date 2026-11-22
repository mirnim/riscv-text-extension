/*
cdecoder.c - c source to a base64 decoding algorithm implementation

This is part of the libb64 project, and has been placed in the public domain.
For details, see http://sourceforge.net/projects/libb64
*/

#include <b64/cdecode.h>
#include <stdint.h>

/*
 * Word-at-a-time helpers with the riscv_cpu core's custom instructions
 * (custom-0 opcode 0x0B, funct7 0): 4 base64 chars per 32-bit word, checked
 * with TCOR, translated with TCORL and packed with PACK6; otherwise the same
 * code as cdecode_simd.c, built for rv32i.  Lanes are little-endian
 * (RISC-V): lane 0 is the lowest address.  Words are only loaded from
 * 4-byte-aligned addresses; unaligned input is funnel-shifted out of two
 * aligned words.
 * No load touches a byte outside the input.
 */
#define B64_ONES	0x01010101U
#define B64_HIGHS	0x80808080U
#define B64_SPLAT(c)	(B64_ONES * (uint32_t)(unsigned char)(c))

/* p must be word aligned; saying so lets gcc emit one lw. */
static inline uint32_t b64_load_word(const char* p)
{
	uint32_t w;
	__builtin_memcpy(&w, __builtin_assume_aligned(p, 4), 4);
	return w;
}

/* The aligned word at a, reading only its bytes at or after p (a <= p, and
 * a + 4 inside the input).  The bytes before p, which may lie before the
 * input, read as 0; the funnel shift drops them anyway. */
static inline uint32_t b64_load_word_from(const char* a, const char* p)
{
	uint32_t w = 0;

	if (a == p)
		return b64_load_word(a);
	for (; p < a + 4; p++)
		w |= (uint32_t)(unsigned char)*p << (8 * (p - a));
	return w;
}

/* The 4 bytes that start sh/8 bytes into aligned word lo (sh = 0, 8, 16 or
 * 24); hi is the next aligned word.  (hi << 1) << (31 - sh) is hi << (32 - sh)
 * without the undefined shift by 32 when sh is 0. */
static inline uint32_t b64_funnel(uint32_t lo, uint32_t hi, uint32_t sh)
{
	return (lo >> sh) | ((hi << 1) << (31 - sh));
}

/* TCOR's second operand: lanes in [lo, hi] (wrapping past 0xFF when lo > hi),
 * or equal to c0 or c1, match. */
#define B64_TCOR_PAT(lo, hi, c0, c1) \
	((uint32_t)(unsigned char)(lo) | (uint32_t)(unsigned char)(hi) << 8 | \
	 (uint32_t)(unsigned char)(c0) << 16 | (uint32_t)(unsigned char)(c1) << 24)

/* TCOR: bit i set if lane i of x matches pat (B64_TCOR_PAT). */
static inline uint32_t b64_tcor(uint32_t x, uint32_t pat)
{
	uint32_t r;
	__asm__(".insn r 0x0B, 0, 0, %0, %1, %2" : "=r"(r) : "r"(x), "r"(pat));
	return r;
}

/* TCORL: 0xFF in each lane of x that matches pat, 0 in the others. */
static inline uint32_t b64_tcorl(uint32_t x, uint32_t pat)
{
	uint32_t r;
	__asm__(".insn r 0x0B, 1, 0, %0, %1, %2" : "=r"(r) : "r"(x), "r"(pat));
	return r;
}

/* PACK6: the 6-bit groups in bits [5:0] of lanes 0-3 (lane 0 first) as one
 * 24-bit string, its 3 bytes in lanes 0-2 in memory order. */
static inline uint32_t b64_pack6(uint32_t x)
{
	uint32_t r;
	__asm__(".insn r 0x0B, 2, 0, %0, %1, x0" : "=r"(r) : "r"(x));
	return r;
}

/* Four chars (one per lane) -> their 3 bytes, lanes 0-2 of *v in memory
 * order.  Returns 0, leaving *v alone, if any lane is not in the base64
 * alphabet. */
static inline int b64_decode_word(uint32_t x, uint32_t* v)
{
	/* Letters fold to 'a'-'z' when bit 5 is set (no other byte does); digits,
	 * '+' and '/' are checked as they are.  Exact for every byte value. */
	if ((b64_tcor(x | B64_SPLAT(0x20), B64_TCOR_PAT('a', 'z', 'a', 'a')) |
	     b64_tcor(x, B64_TCOR_PAT('0', '9', '+', '/'))) != 0xF)
		return 0;

	/* PACK6 keeps bits [5:0] of each lane, so each lane only needs x plus
	 * its offset mod 64: 'A' +63, 'a' +63+58, '0' +63+5, '+' +63+20,
	 * '/' +63+20-3, each class's share selected by its TCORL lane mask.
	 * Every lane stays in 0-0xFF ('z' + 121 = 0xF3): nothing crosses lanes. */
	*v = b64_pack6(x + B64_SPLAT(63)
		       + (b64_tcorl(x, B64_TCOR_PAT('a', 'z', 'a', 'a')) & B64_SPLAT(58))
		       + (b64_tcorl(x, B64_TCOR_PAT('0', '9', '0', '0')) & B64_SPLAT(5))
		       + (b64_tcorl(x, B64_TCOR_PAT('+', '+', '/', '/')) & B64_SPLAT(20))
		       - (b64_tcorl(x, B64_TCOR_PAT('/', '/', '/', '/')) & B64_SPLAT(3)));
	return 1;
}

/* Decode 4 chars at a time from in while all of them are alphabet chars,
 * 3 bytes each to out; stops at the first word holding anything else.  Each
 * word is funnel-shifted out of two aligned words, which must both lie
 * inside the input.  Out of
 * line, so its mask constants do not compete for registers with the
 * per-char code.  Returns the number of chars consumed. */
__attribute__((noinline)) static size_t b64_decode_words(const char* in, const char* end, char* out)
{
	const char* start = in;
	uint32_t sh = 8 * (uint32_t)((uintptr_t)in & 3);
	const char* a = in - (sh >> 3);
	uint32_t w0;

	if (end - a < 8)
		return 0;
	w0 = b64_load_word_from(a, in);
	while (end - a >= 8)
	{
		uint32_t w1 = b64_load_word(a + 4);
		uint32_t v;

		if (!b64_decode_word(b64_funnel(w0, w1, sh), &v))
			break;
		out[0] = (char)v;
		out[1] = (char)(v >> 8);
		out[2] = (char)(v >> 16);
		out += 3;
		in += 4;
		a += 4;
		w0 = w1;
	}
	return (size_t)(in - start);
}

/*
 * Calculate a maximum required buffer length for decoded output based on input size.
 *
 * Return the value as size_t
 */

size_t base64_decode_maxlength(size_t encode_len)
{
	return encode_len / 4 * 3 + 2;
}

int base64_decode_value(signed char value_in)
{
	static const signed char decoding[] = {62,-1,-1,-1,63,52,53,54,55,56,57,58,59,60,61,-1,-1,-1,-2,-1,-1,-1,0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,-1,-1,-1,-1,-1,-1,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51};

	if (value_in < (signed char) '+')
		return -1;
	
	value_in -= (signed char) '+';
	
	if (value_in >= (signed char) (sizeof(decoding) / sizeof(*decoding)) )
		return -1;

	return decoding[value_in];
}

void base64_init_decodestate(base64_decodestate* state_in)
{
	state_in->step = step_a;
	state_in->plainchar = 0;
}

size_t base64_decode_block(const char* code_in, const size_t length_in, void* plaintext_out, base64_decodestate* state_in)
{
	const char* codechar = code_in;
	char* plainchar = plaintext_out;
	int fragment;

	*plainchar = state_in->plainchar;

	switch (state_in->step)
	{
		for(;;)
		{
	case step_a:
			/* Groups of 4 alphabet chars -> 3 bytes, a word at a time.  '=',
			 * line breaks and other skipped chars stop it; the per-char code
			 * below takes over until the next group starts. */
			if (code_in + length_in - codechar > 4)
			{
				size_t n = b64_decode_words(codechar, code_in + length_in, plainchar);

				codechar += n;
				plainchar += n / 4 * 3;
			}
			do {
				if (codechar == code_in+length_in)
				{
					state_in->step = step_a;
					state_in->plainchar = *plainchar;
					return (size_t)(plainchar - (char *) plaintext_out);
				}
				fragment = base64_decode_value(*codechar++);
			} while (fragment < 0);
			*plainchar    = (fragment & 0x03f) << 2;
	case step_b:
			do {
				if (codechar == code_in+length_in)
				{
					state_in->step = step_b;
					state_in->plainchar = *plainchar;
					return (size_t)(plainchar - (char *) plaintext_out);
				}
				fragment = base64_decode_value(*codechar++);
			} while (fragment < 0);
			*plainchar++ |= (fragment & 0x030) >> 4;
			*plainchar    = (fragment & 0x00f) << 4;
	case step_c:
			do {
				if (codechar == code_in+length_in)
				{
					state_in->step = step_c;
					state_in->plainchar = *plainchar;
					return (size_t)(plainchar - (char *) plaintext_out);
				}
				fragment = base64_decode_value(*codechar++);
			} while (fragment < 0);
			*plainchar++ |= (fragment & 0x03c) >> 2;
			*plainchar    = (fragment & 0x003) << 6;
	case step_d:
			do {
				if (codechar == code_in+length_in)
				{
					state_in->step = step_d;
					state_in->plainchar = *plainchar;
					return (size_t)(plainchar - (char *) plaintext_out);
				}
				fragment = base64_decode_value(*codechar++);
			} while (fragment < 0);
			*plainchar++   |= (fragment & 0x03f);
		}
	}
	/* control should not reach here */
	return (size_t) (plainchar - (char *) plaintext_out);
}
