/*
cdecoder.c - c source to a base64 decoding algorithm implementation

This is part of the libb64 project, and has been placed in the public domain.
For details, see http://sourceforge.net/projects/libb64
*/

#include <b64/cdecode.h>
#include <stdint.h>

/*
 * SWAR ("SIMD within a register") helpers: 4 base64 chars per 32-bit word,
 * RV32IM + Zbb ALU ops.  Same code as cdecode_simd.c: no Zbb builtin
 * shortens it, so Zbb only enters through gcc's own choices (e.g. andn).
 * Lanes are little-endian (RISC-V): lane 0 is the lowest address.  Words
 * are only loaded from 4-byte-aligned addresses; unaligned input is
 * funnel-shifted out of two aligned words.  No load touches a byte outside
 * the input.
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

/* 0x80 in each lane of x in [lo, hi]; every lane of x must be < 0x80, so
 * adding a constant <= 0x80 cannot carry into the next lane. */
static inline uint32_t b64_in_range(uint32_t x, uint32_t lo, uint32_t hi)
{
	return (x + B64_SPLAT(0x80 - lo)) & ~(x + B64_SPLAT(0x80 - (hi + 1))) & B64_HIGHS;
}

/* Four chars (one per lane) -> their 6-bit values, one per lane, in *v.
 * Returns 0, leaving *v alone, if any lane is not in the base64 alphabet. */
static inline int b64_decode_word(uint32_t x, uint32_t* v)
{
	uint32_t upper, lower, digit, sign, slash;

	if ((x & B64_HIGHS) != 0)
		return 0;
	upper = b64_in_range(x, 'A', 'Z');
	lower = b64_in_range(x, 'a', 'z');
	digit = b64_in_range(x, '0', '9');
	/* '+' and '/' are the lanes where (x | 4) == '/'. */
	sign = ~(((x | B64_SPLAT(0x04)) ^ B64_SPLAT('/')) + B64_SPLAT(0x7F)) & B64_HIGHS;
	if ((upper | lower | digit | sign) != B64_HIGHS)
		return 0;

	/* v = x - 'A', x - 'a' + 26, x - '0' + 52, x - '+' + 62 or x - '/' + 63.
	 * Lane offsets are shifted out of the 0x80 masks where that is cheaper;
	 * no lane goes below 0 or above 0xFF, so nothing crosses lanes. */
	slash = x & (sign >> 5);			/* 0x04 in '/' lanes */
	*v = x
	   + (digit >> 5)				/* +4 */
	   + ((sign - (sign >> 7)) & B64_SPLAT(19))	/* +19 */
	   - (slash - (slash >> 2))			/* -3 for '/' */
	   - ((upper >> 1) | (upper >> 7))		/* -0x41 */
	   - ((lower - (lower >> 7)) & B64_SPLAT(0x47));	/* -0x47 */
	return 1;
}

/* Four 6-bit values (lanes 0-3) -> the 24-bit value v0:v1:v2:v3, whose bytes,
 * high to low, are the 3 output bytes. */
static inline uint32_t b64_pack4(uint32_t v)
{
	uint32_t pairs = ((v & 0x00FF00FFU) << 6) | ((v >> 8) & 0x00FF00FFU);	/* v0:v1, v2:v3 */

	return ((pairs << 20) >> 8) | (pairs >> 16);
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
		uint32_t v, bytes;

		if (!b64_decode_word(b64_funnel(w0, w1, sh), &v))
			break;
		bytes = b64_pack4(v);
		out[0] = (char)(bytes >> 16);
		out[1] = (char)(bytes >> 8);
		out[2] = (char)bytes;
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
