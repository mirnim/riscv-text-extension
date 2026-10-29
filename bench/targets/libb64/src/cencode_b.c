/*
cencoder.c - c source to a base64 encoding algorithm implementation

This is part of the libb64 project, and has been placed in the public domain.
For details, see http://sourceforge.net/projects/libb64
*/

#include <b64/cencode.h>
#include <stdint.h>

/*
 * SWAR ("SIMD within a register") helpers: 4 base64 chars per 32-bit word,
 * RV32IM + Zbb ALU ops.  Lanes are little-endian (RISC-V): lane 0 is the
 * lowest address.  Words are only loaded from and stored to 4-byte-aligned
 * addresses; unaligned input is funnel-shifted out of two aligned words.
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

/* Store w at p; aligned is a constant at each call site. */
static inline void b64_store_word(char* p, uint32_t w, const int aligned)
{
	if (aligned)
		__builtin_memcpy(__builtin_assume_aligned(p, 4), &w, 4);
	else
	{
		p[0] = (char)w;
		p[1] = (char)(w >> 8);
		p[2] = (char)(w >> 16);
		p[3] = (char)(w >> 24);
	}
}

/* Split 3 input bytes (lanes 0-2 of t; lane 3 is ignored) into their four
 * 6-bit values, one per lane, in output order.  Zbb: rev8 turns the bytes
 * into the big-endian 24-bit value b0:b1:b2, whose 6-bit fields are then
 * plain shifts. */
static inline uint32_t b64_split3(uint32_t t)
{
	uint32_t v = __builtin_bswap32(t) >> 8;

	return (v >> 18)			/* b0[7:2] */
	     | ((v >> 4) & 0x00003F00U)		/* b0[1:0] b1[7:4] */
	     | ((v << 10) & 0x003F0000U)	/* b1[3:0] b2[7:6] */
	     | ((v << 24) & 0x3F000000U);	/* b2[5:0] */
}

/* 0x80 in each lane of v (values 0..63) that is >= n.  v + (0x80 - n) <= 0xBF,
 * so no lane carries into the next. */
static inline uint32_t b64_ge(uint32_t v, uint32_t n)
{
	return (v + B64_SPLAT(0x80 - n)) & B64_HIGHS;
}

/* Four 6-bit values (one per lane) -> their base64 chars: 'A' + v, then
 * +6 from 26 ('a'), -75 from 52 ('0'), -15 from 62 ('+'), +3 from 63 ('/').
 * Every intermediate lane value stays within 0..255, so the word-wide adds
 * and subtracts never carry or borrow across lanes.  The small offsets are
 * shifted out of the 0x80 masks (0x04 | 0x02, 0x10 - 0x01, 0x02 | 0x01). */
static inline uint32_t b64_encode_word(uint32_t v)
{
	uint32_t ge26 = b64_ge(v, 26), ge52 = b64_ge(v, 52);
	uint32_t ge62 = b64_ge(v, 62), ge63 = b64_ge(v, 63);

	return v + B64_SPLAT('A')
	     + ((ge26 >> 5) | (ge26 >> 6))
	     - ((ge52 - (ge52 >> 7)) & B64_SPLAT(75))
	     - ((ge62 >> 3) - (ge62 >> 7))
	     + ((ge63 >> 6) | (ge63 >> 7));
}

/* Encode `rounds` times 12 bytes from in into 16 chars at out.  Round k reads
 * the 4 aligned words that start at the one holding in[12 * k], which must
 * all lie inside the input.  out_aligned is a constant at each call site, so
 * each gets a loop with only its own stores. */
__attribute__((always_inline)) static inline void b64_encode_rounds_(const char* in, char* out,
								 size_t rounds, const int out_aligned)
{
	uint32_t sh = 8 * (uint32_t)((uintptr_t)in & 3);
	const char* a = in - (sh >> 3);
	uint32_t w0;

	if (rounds == 0)
		return;
	w0 = b64_load_word_from(a, in);
	for (; rounds != 0; rounds--)
	{
		uint32_t w1 = b64_load_word(a + 4);
		uint32_t w2 = b64_load_word(a + 8);
		uint32_t w3 = b64_load_word(a + 12);
		uint32_t x0 = b64_funnel(w0, w1, sh);	/* bytes 0-3 */
		uint32_t x1 = b64_funnel(w1, w2, sh);	/* bytes 4-7 */
		uint32_t x2 = b64_funnel(w2, w3, sh);	/* bytes 8-11 */

		b64_store_word(out, b64_encode_word(b64_split3(x0)), out_aligned);
		b64_store_word(out + 4, b64_encode_word(b64_split3((x0 >> 24) | (x1 << 8))), out_aligned);
		b64_store_word(out + 8, b64_encode_word(b64_split3((x1 >> 16) | (x2 << 16))), out_aligned);
		b64_store_word(out + 12, b64_encode_word(b64_split3(x2 >> 8)), out_aligned);
		out += 16;
		a += 12;
		w0 = w3;
	}
}

/* Out of line, so that the many mask constants of the word loop do not
 * compete for registers with the per-char code of base64_encode_block().
 * Without pre-RA scheduling, gcc keeps the 4 words of a round apart instead
 * of interleaving them, which ran out of registers and spilled. */
__attribute__((noinline, optimize("no-schedule-insns"))) static void b64_encode_rounds(const char* in, char* out, size_t rounds)
{
	if (((uintptr_t)out & 3) == 0)
		b64_encode_rounds_(in, out, rounds, 1);
	else
		b64_encode_rounds_(in, out, rounds, 0);
}

void base64_init_encodestate(base64_encodestate* state_in)
{
	state_in->step = step_A;
	state_in->result = 0;
	state_in->stepcount = 0;
	state_in->chars_per_line = BASE64_CENC_DEFCPL;
}

/*
 * Calculate required length of buffer for encoded string when using encoder state structure state_in for encoding
 * and when having input data of size plain_len
 *
 * Return encoded length, or 0 if encoded length + one additional null byte would exceed range of size_t
 */

size_t base64_encode_length(size_t plain_len, base64_encodestate* state_in)
{
	size_t retmax = 0, retval;
	size_t cpl = state_in->chars_per_line;

	/*
	 * Check for integer overflow. Takes into consideration that gcc may optimise out
	 * naive integer overflow checks based on the C standard saying the result of overflow is undefined.
	 */
	retmax = ~retmax;
	retval = (plain_len + 2) / 3;
	if(retval > retmax / 4)
		return 0;

	retval *= 4;

	/* Calculate number of linebreaks */
	if(retval && cpl)
	{
		size_t numbreaks;

		numbreaks = (retval - 1) / cpl + 1;

		retmax -= retval;

		/* Make sure there's always room for one additional 0 byte on top of our return value */
		if(numbreaks < retmax)
			return numbreaks + retval;
		else
			return 0;
	}
	else
		return retval;
}

char base64_encode_value(signed char value_in)
{
	static const char* encoding = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
	if (value_in > 63) return '=';
	return encoding[(int)value_in];
}

#define CHECK_BREAK()				\
do						\
{						\
  if (cpl && state_in->stepcount >= cpl)	\
  {						\
    *codechar++ = '\n';				\
    state_in->stepcount = 0;			\
  }						\
  state_in->stepcount++;			\
} while(0);

size_t base64_encode_block(const void* plaintext_in, const size_t length_in, char* code_out, base64_encodestate* state_in)
{
	const char* plainchar = plaintext_in;
	const char* const plaintextend = plainchar + length_in;
	char* codechar = code_out;
	size_t cpl = state_in->chars_per_line;
	char result;
	char fragment;

	result = state_in->result;

	switch (state_in->step)
	{
		for(;;)
		{
	case step_A:
			/* Whole groups, 4 at a time: 12 bytes -> 16 chars, while no line
			 * break is due within them.  Same output and stepcount as the
			 * per-char code below, which handles the rest.  Round k reads the
			 * 16 bytes from the aligned word holding plainchar[12 * k], so it
			 * needs 16 - (plainchar & 3) bytes left. */
			if (plaintextend - plainchar >= 16)
			{
				size_t span = (size_t)(plaintextend - plainchar) + ((uintptr_t)plainchar & 3);
				size_t rounds = (span - 16) / 12 + 1;

				if (cpl != 0)
				{
					size_t room = state_in->stepcount < cpl ? (cpl - state_in->stepcount) / 16 : 0;
					if (room < rounds)
						rounds = room;
				}
				b64_encode_rounds(plainchar, codechar, rounds);
				plainchar += 12 * rounds;
				codechar += 16 * rounds;
				state_in->stepcount += 16 * rounds;
			}
			if (plainchar == plaintextend)
			{
				state_in->result = result;
				state_in->step = step_A;
				return (size_t)(codechar - code_out);
			}

			CHECK_BREAK();

			fragment = *plainchar++;
			result = (fragment & 0x0fc) >> 2;
			*codechar++ = base64_encode_value(result);
			result = (fragment & 0x003) << 4;
	case step_B:
			if (plainchar == plaintextend)
			{
				state_in->result = result;
				state_in->step = step_B;
				return (size_t)(codechar - code_out);
			}

			CHECK_BREAK();

			fragment = *plainchar++;
			result |= (fragment & 0x0f0) >> 4;
			*codechar++ = base64_encode_value(result);
			result = (fragment & 0x00f) << 2;
	case step_C:
			if (plainchar == plaintextend)
			{
				state_in->result = result;
				state_in->step = step_C;
				return (size_t)(codechar - code_out);
			}

			CHECK_BREAK();

			fragment = *plainchar++;
			result |= (fragment & 0x0c0) >> 6;
			*codechar++ = base64_encode_value(result);

			CHECK_BREAK();

			result = (fragment & 0x03f) >> 0;
			*codechar++ = base64_encode_value(result);
		}
	}
	/* control should not reach here */
	return (size_t) (codechar - code_out);
}

size_t base64_encode_blockend(char* code_out, base64_encodestate* state_in)
{
	char* codechar = code_out;
	size_t cpl = state_in->chars_per_line;

	switch (state_in->step)
	{
	case step_B:
		CHECK_BREAK();
		*codechar++ = base64_encode_value(state_in->result);
		CHECK_BREAK();
		*codechar++ = '=';
		CHECK_BREAK();
		*codechar++ = '=';
		break;
	case step_C:
		CHECK_BREAK();
		*codechar++ = base64_encode_value(state_in->result);
		CHECK_BREAK();
		*codechar++ = '=';
		break;
	case step_A:
		break;
	}
	if(state_in->chars_per_line)
		*codechar++ = '\n';

	return (size_t) (codechar - code_out);
}
