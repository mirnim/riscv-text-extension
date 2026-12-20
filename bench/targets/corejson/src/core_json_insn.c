/*
 * coreJSON
 * Copyright (C) 2020 Amazon.com, Inc. or its affiliates.  All Rights Reserved.
 *
 * SPDX-License-Identifier: MIT
 *
 * Permission is hereby granted, free of charge, to any person obtaining a copy of
 * this software and associated documentation files (the "Software"), to deal in
 * the Software without restriction, including without limitation the rights to
 * use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
 * the Software, and to permit persons to whom the Software is furnished to do so,
 * subject to the following conditions:
 *
 * The above copyright notice and this permission notice shall be included in all
 * copies or substantial portions of the Software.
 *
 * THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 * IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
 * FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
 * COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
 * IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
 * CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
 */

/**
 * @file core_json.c
 * @brief The source file that implements the user-facing functions in core_json.h.
 */

#include <limits.h>
#include <stddef.h>
#include <stdint.h>
#include "core_json.h"

/** @cond DO_NOT_DOCUMENT */

/* A compromise to satisfy both MISRA and CBMC */
typedef union
{
    char c;
    uint8_t u;
} char_;

#if (CHAR_MIN == 0)
#define isascii_(x) ((x) <= '\x7F')
#else
#define isascii_(x) ((x) >= '\0')
#endif
#define iscntrl_(x) (isascii_(x) && ((x) < ' '))
#define isdigit_(x) (((x) >= '0') && ((x) <= '9'))
/* Which custom instructions the core has; see the word-at-a-time helpers
 * below. */
#ifndef INSN_TCOR
#define INSN_TCOR 1
#endif
#ifndef INSN_UTF8
#define INSN_UTF8 1
#endif

/* NB. This is whitespace as defined by the JSON standard (ECMA-404).
 * With TCOR: one TCOR on the char in lane 0; the zero lanes above it never
 * match. */
#if INSN_TCOR
#define isspace_(x) \
    (tcor((uint32_t)(uint8_t)(x), TCOR_PAT('\t', '\n', ' ', '\r')) != 0U)
#else
#define isspace_(x)                   \
    (((x) == ' ') || ((x) == '\t') || \
     ((x) == '\n') || ((x) == '\r'))
#endif

#define isOpenBracket_(x) (((x) == '{') || ((x) == '['))
#define isCloseBracket_(x) (((x) == '}') || ((x) == ']'))
#define isCurlyPair_(x, y) (((x) == '{') && ((y) == '}'))
#define isSquarePair_(x, y) (((x) == '[') && ((y) == ']'))
#define isMatchingBracket_(x, y) (isCurlyPair_(x, y) || isSquarePair_(x, y))
#define isSquareOpen_(x) ((x) == '[')
#define isSquareClose_(x) ((x) == ']')
#define isCurlyOpen_(x) ((x) == '{')
#define isCurlyClose_(x) ((x) == '}')

/*
 * Word-at-a-time helpers with the riscv_cpu core's custom instructions
 * (custom-0 opcode 0x0B, funct7 0): classify 4 chars per 32-bit word.  Lanes
 * are little-endian (RISC-V): lane 0 is the lowest address.  A mask is TCOR's
 * result: bit i is set where lane i matches.  It is exact (no carries between
 * lanes), and its lowest set bit is the first hit, which is all firstByte()
 * looks at.  Otherwise the same code as core_json_simd.c.
 *
 * INSN_TCOR and INSN_UTF8 say which of the two instructions the core has
 * (build.sh's insn-tcor and insn-utf8 variants turn one off).  Without one,
 * the code is the best plain RV32IM code for that part:
 *   - no TCOR: core_json_simd.c's masks, with 0x80 set in each flagged lane.
 *     They are "first-exact": they may also flag lanes ABOVE the first real
 *     hit (a borrow or carry out of a hit lane leaks into the next one), but
 *     never a lane below it.
 *   - no UTF8SEQ: core_json_simd.c's check of one multi-byte char at a time.
 *
 * Words are loaded from 4-byte-aligned addresses only, and no load touches a
 * byte outside buf[0..max): where an aligned word would straddle either end
 * of the buffer, only its in-buffer bytes are read, one by one (loadBytes()).
 */
#define W_ONES (0x01010101U)
#define W_HIGHS (0x80808080U)
#define W_SPLAT(c) (W_ONES * (uint32_t)(uint8_t)(c))

/* Masks of lanes, 0 <= off <= 3: all lanes, lanes at or after lane off, and
 * lanes below lane 4 - off. */
#if INSN_TCOR
#define LANES_ALL (0xFU)
#define lanesFrom_(off) ((0xFU << (off)) & 0xFU)
#define lanesBelow_(off) (0xFU >> (off))
#else
#define LANES_ALL (0xFFFFFFFFU)
#define lanesFrom_(off) (0xFFFFFFFFU << (8U * (off)))
#define lanesBelow_(off) (0xFFFFFFFFU >> (8U * (off)))
#endif

/* TCOR's second operand: lanes in [lo, hi] (wrapping past 0xFF when lo > hi),
 * or equal to c0 or c1, match. */
#define TCOR_PAT(lo, hi, c0, c1)                                        \
    ((uint32_t)(uint8_t)(lo) | ((uint32_t)(uint8_t)(hi) << 8) |        \
     ((uint32_t)(uint8_t)(c0) << 16) | ((uint32_t)(uint8_t)(c1) << 24))

#if INSN_TCOR
/* TCOR: bit i set if lane i of x matches pat (TCOR_PAT). */
static inline uint32_t tcor(uint32_t x,
                            uint32_t pat)
{
    uint32_t r;

    __asm__ (".insn r 0x0B, 0, 0, %0, %1, %2" : "=r" (r) : "r" (x), "r" (pat));
    return r;
}
#endif

#if INSN_UTF8
/* UTF8SEQ: bit i set if lane i of cur breaks a UTF-8 multi-byte sequence,
 * given the 3 bytes before it (the top 3 lanes of prev, the previous word):
 * a continuation byte where none is expected or the reverse, or the byte
 * after E0 / ED / F0 / F4 outside A0-BF / 80-9F / 90-BF / 80-8F. */
static inline uint32_t utf8seq(uint32_t cur,
                               uint32_t prev)
{
    uint32_t r;

    __asm__ (".insn r 0x0B, 2, 0, %0, %1, %2" : "=r" (r) : "r" (cur), "r" (prev));
    return r;
}
#endif

/* After a char that needs handling inside a string (escape, non-ASCII),
 * stay bytewise until this many plain chars in a row; 2-8 measured the same. */
#ifndef STRING_PLAIN_RUN
#define STRING_PLAIN_RUN 4U
#endif
/* Digit runs are checked bytewise for up to this many chars before
 * switching to words. */
#ifndef DIGIT_SCALAR_RUN
#define DIGIT_SCALAR_RUN 0U
#endif
/* min( max, i + n ); requires i <= max. */
#define scalarLimit_(i, max, n) \
    ((((max) - (i)) > (n)) ? ((i) + (n)) : (max))

/* p must be word aligned and p[0..3] inside the buffer.  Saying it is aligned
 * lets gcc emit one lw; otherwise strict-align rv32 copies the word bytewise. */
static inline uint32_t loadWord(const char *p)
{
    uint32_t w;

    __builtin_memcpy(&w, __builtin_assume_aligned(p, sizeof(w)), sizeof(w));
    return w;
}

/* Byte offset of p within its aligned word. */
static inline uint32_t wordOffset(const char *p)
{
    return (uint32_t)((uintptr_t)p & 3U);
}

/* q[0..n-1] as the low lanes of a word, other lanes 0; 1 <= n <= 3.  For the
 * words that straddle an end of the buffer, whose other bytes must not be
 * read. */
static inline uint32_t loadBytes(const char *q,
                                 size_t n)
{
    uint32_t w = (uint8_t)q[0];

    if (n > 1U)
    {
        w |= (uint32_t)(uint8_t)q[1] << 8;

        if (n > 2U)
        {
            w |= (uint32_t)(uint8_t)q[2] << 16;
        }
    }

    return w;
}

/* True if the aligned word at a lies entirely inside [lo, hi). */
#define wordInside_(a, lo, hi) \
    (((uintptr_t)(a) >= (uintptr_t)(lo)) && (((uintptr_t)(hi) - (uintptr_t)(a)) >= 4U))

/* buf[i..i+3] as a word, built from aligned loads; lanes at or past buf[max]
 * are 0.  Requires i < max. */
static inline uint32_t loadWordAt(const char *buf,
                                  size_t i,
                                  size_t max)
{
    const char *p = &buf[i];
    const char *end = &buf[max];
    uint32_t off = wordOffset(p);
    const char *a = &p[-(ptrdiff_t)off];
    size_t left = max - i;
    uint32_t w = 0U;

    if (wordInside_(a, buf, end) && ((off == 0U) || wordInside_(&a[4], buf, end)))
    {
        w = loadWord(a) >> (8U * off);

        if (off != 0U)
        {
            w |= loadWord(&a[4]) << (32U - (8U * off));
        }
    }
    else if (left >= 4U)
    {
        w = loadBytes(p, 3U) | ((uint32_t)(uint8_t)p[3] << 24);
    }
    else
    {
        w = loadBytes(p, left);
    }

    return w;
}

#if INSN_TCOR
/* Index of the lowest set bit of a TCOR mask (the first flagged lane); m
 * must be non-zero.  Two bits per m in one constant. */
static inline size_t firstByte(uint32_t m)
{
    return (size_t)((0x12131210U >> (m << 1)) & 3U);
}

/* Lanes that are not JSON whitespace (' ', '\t', '\n', '\r'). */
static inline uint32_t notSpaceMask(uint32_t x)
{
    return tcor(x, TCOR_PAT('\t', '\n', ' ', '\r')) ^ 0xFU;
}

/* '"', '\\', a control char (< 0x20) or a non-ASCII byte: the range
 * 0x80-0x1F wraps past 0xFF. */
static inline uint32_t stringStopMask(uint32_t x)
{
    return tcor(x, TCOR_PAT(0x80U, 0x1FU, '"', '\\'));
}

/* Lanes that are not ASCII digits. */
static inline uint32_t notDigitMask(uint32_t x)
{
    return tcor(x, TCOR_PAT('0', '9', '0', '0')) ^ 0xFU;
}
#else
/* Index of the lowest non-zero lane (for a mask: the lowest flagged lane);
 * m must be non-zero.  rv32im has no ctz, so pick the half, then the lane,
 * without branches. */
static inline size_t firstByte(uint32_t m)
{
    uint32_t half = (uint32_t)((m << 16) == 0U) << 4; /* 16 if lanes 0-1 are zero */
    uint32_t n = m >> half;

    return (size_t)((half >> 3) + (uint32_t)((n & 0xFFU) == 0U));
}

/* First-exact: lanes that are not JSON whitespace (' ', '\t', '\n', '\r').
 * Every carry or borrow below starts in a non-whitespace lane:
 * > 0x20 or >= 0x80, < 0x09, 0x0B-0x0C and 0x0E-0x1F. */
static inline uint32_t notSpaceMask(uint32_t x)
{
    uint32_t above = (x + W_SPLAT(0x7FU - 0x20U)) | x;
    uint32_t below = x - W_SPLAT('\t');
    uint32_t vtff = (x + W_SPLAT(0x80U - 0x0BU)) & ~(x + W_SPLAT(0x80U - 0x0DU));
    uint32_t ctl = (x + W_SPLAT(0x80U - 0x0EU)) & ~(x + W_SPLAT(0x80U - 0x20U));

    return (above | below | vtff | ctl) & W_HIGHS;
}

/* First-exact: '"', '\\', a control char (< 0x20) or a non-ASCII byte.
 * x - 0x20 also sets bit 7 for some lanes >= 0x80, which are hits anyway. */
static inline uint32_t stringStopMask(uint32_t x)
{
    uint32_t q = x ^ W_SPLAT('"');
    uint32_t b = x ^ W_SPLAT('\\');

    return ((q - W_ONES) | (b - W_ONES) | (x - W_SPLAT(0x20U)) | x) & W_HIGHS;
}

/* First-exact: lanes that are not ASCII digits. */
static inline uint32_t notDigitMask(uint32_t x)
{
    return ((x - W_SPLAT('0')) | (x + W_SPLAT(0x7FU - '9')) | x) & W_HIGHS;
}
#endif

/*
 * Index of the first lane flagged by MASK in buf[i..max), or max; requires
 * i < max.
 *
 * The first word is the aligned one holding buf[i], shifted down so that
 * lane 0 is buf[i]; the lanes shifted in on top are cut off before the
 * search.  Whole words follow, then the 1-3 bytes left at the end, if any.
 * A word that would straddle an end of the buffer is built from its
 * in-buffer bytes only; its other lanes are 0, and a hit in a lane past the
 * end means no hit.
 *
 * Always inlined: gcc would otherwise keep these out of line, and the call
 * would cost plain strings a stack frame.
 */
#define SWAR_FIND(name, MASK)                                                  \
    __attribute__((always_inline)) static inline size_t name(const char *buf,  \
                                                             size_t i,         \
                                                             size_t max)       \
    {                                                                          \
        const char *p = &buf[i];                                               \
        const char *end = &buf[max];                                           \
        uint32_t off = wordOffset(p);                                          \
        const char *a = &p[-(ptrdiff_t)off];                                   \
        size_t n = 4U - off; /* bytes from p to the next word */               \
        uint32_t x = wordInside_(a, buf, end) ?                                \
                     (loadWord(a) >> (8U * off)) :                             \
                     loadBytes(p, (n < (max - i)) ? n : (max - i));            \
        uint32_t m = MASK(x) & lanesBelow_(off);                               \
                                                                               \
        if (m == 0U)                                                           \
        {                                                                      \
            do                                                                 \
            {                                                                  \
                a = &a[4];                                                     \
                if (a >= end)                                                  \
                {                                                              \
                    return max;                                                \
                }                                                              \
                x = ((end - a) >= 4) ? loadWord(a) :                           \
                    loadBytes(a, (size_t)(end - a));                           \
                m = MASK(x);                                                   \
            } while (m == 0U);                                                 \
            p = a;                                                             \
        }                                                                      \
                                                                               \
        p = &p[firstByte(m)];                                                  \
        return (p < end) ? (size_t)(p - buf) : max;                            \
    }

SWAR_FIND(findNotSpace, notSpaceMask)
SWAR_FIND(findStringStop, stringStopMask)
SWAR_FIND(findNotDigit, notDigitMask)

/**
 * @brief Skip the rest of a run of whitespace, 4 chars at a time.
 *
 * A leaf, so it needs no stack frame, and the mask constants are only built
 * for runs longer than one char.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in] i  The index at which to begin.
 * @param[in] max  The size of the buffer.
 *
 * @return the index of the first non-whitespace char, or max.
 */
__attribute__((noinline)) static size_t skipSpaceRun(const char *buf,
                                                     size_t i,
                                                     size_t max)
{
    return findNotSpace(buf, i, max);
}

/**
 * @brief Advance buffer index beyond whitespace.
 *
 * A single whitespace char (": ", ",\n") is handled inline; longer runs
 * continue in skipSpaceRun().
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 */
__attribute__((always_inline)) static inline void skipSpace(const char *buf,
                                                            size_t *start,
                                                            size_t max)
{
    size_t i = *start;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U));

    if ((i < max) && isspace_(buf[i]))
    {
        i++;

        if ((i < max) && isspace_(buf[i]))
        {
            i = skipSpaceRun(buf, i, max);
        }

        *start = i;
    }
}

/**
 * @brief Convert four hexadecimal characters, packed in a word, to an integer.
 *
 * @param[in] x  The characters; lane 0 is the most significant digit.
 * @param[out] outValue  The value of the hex digits, written only on success.
 *
 * @return true if all four lanes are hex digits; false otherwise.
 */
#if INSN_TCOR
static bool hexWordToInt(uint32_t x,
                         uint16_t *outValue)
{
    bool ret = false;

    /* '0'-'9', or 'a'-'f' after setting bit 5 (which only 'A'-'F' and
     * 'a'-'f' reach): exact for every byte value. */
    uint32_t digit = tcor(x, TCOR_PAT('0', '9', '0', '0'));
    uint32_t alpha = tcor(x | W_SPLAT(0x20U), TCOR_PAT('a', 'f', 'a', 'a'));

    if ((digit | alpha) == 0xFU)
    {
        /* Low nibble is the value for '0'-'9', value - 9 for letters, the
         * only hex digits with bit 6 set. */
        uint32_t letter = (x >> 6) & W_ONES;
        uint32_t n = (x & 0x0F0F0F0FU) + (letter << 3) + letter;
        /* Pairs: lane 0 = (n0 << 4) | n1, lane 2 = (n2 << 4) | n3. */
        uint32_t pairs = ((n << 4) | (n >> 8)) & 0x00FF00FFU;

        *outValue = (uint16_t)((pairs << 8) | (pairs >> 16));
        ret = true;
    }

    return ret;
}
#else
static bool hexWordToInt(uint32_t x,
                         uint16_t *outValue)
{
    bool ret = false;

    /* With no lane >= 0x80, adding a constant <= 0x80 cannot carry out of a
     * lane, so the range tests below are exact. */
    if ((x & W_HIGHS) == 0U)
    {
        uint32_t lower = x | W_SPLAT(0x20U); /* 'A'-'F' -> 'a'-'f' */
        uint32_t digit = (x + W_SPLAT(0x80U - '0')) & ~(x + W_SPLAT(0x80U - ('9' + 1)));
        uint32_t alpha = (lower + W_SPLAT(0x80U - 'a')) & ~(lower + W_SPLAT(0x80U - ('f' + 1)));

        if (((digit | alpha) & W_HIGHS) == W_HIGHS)
        {
            /* Low nibble is the value for '0'-'9', value - 9 for letters, the
             * only hex digits with bit 6 set. */
            uint32_t letter = (x >> 6) & W_ONES;
            uint32_t n = (x & 0x0F0F0F0FU) + (letter << 3) + letter;
            /* Pairs: lane 0 = (n0 << 4) | n1, lane 2 = (n2 << 4) | n3. */
            uint32_t pairs = ((n << 4) | (n >> 8)) & 0x00FF00FFU;

            *outValue = (uint16_t)((pairs << 8) | (pairs >> 16));
            ret = true;
        }
    }

    return ret;
}
#endif

/**
 * @brief Advance buffer index beyond a single \u Unicode
 * escape sequence and output the value.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 * @param[out] outValue  The value of the hex digits.
 *
 * @return true if a valid escape sequence was present;
 * false otherwise.
 */
static bool skipOneHexEscape(const char *buf,
                             size_t *start,
                             size_t max,
                             uint16_t *outValue)
{
    bool ret = false;
    size_t i = 0U, end = 0U;
    uint16_t value = 0U;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U) && (outValue != NULL));

    i = *start;
#define HEX_ESCAPE_LENGTH (6U) /* e.g., \u1234 */
    /* MISRA Ref 14.3.1 [Configuration dependent invariant] */
    /* More details at: https://github.com/FreeRTOS/coreJSON/blob/main/MISRA.md#rule-143 */
    /* coverity[misra_c_2012_rule_14_3_violation] */
    end = i + HEX_ESCAPE_LENGTH;

    if ((end > i) && (end < max) && (buf[i] == '\\') && (buf[i + 1U] == 'u'))
    {
        /* All four digits at once. */
        if (hexWordToInt(loadWordAt(buf, i + 2U, max), &value) == true)
        {
            i = end;
        }
    }

    if (i == end)
    {
        ret = true;
        *outValue = value;
        *start = i;
    }

    return ret;
}

/**
 * @brief Advance buffer index beyond one or a pair of \u Unicode escape sequences.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 *
 * Surrogate pairs are two escape sequences that together denote
 * a code point outside the Basic Multilingual Plane.  They must
 * occur as a pair with the first "high" value in [U+D800, U+DBFF],
 * and the second "low" value in [U+DC00, U+DFFF].
 *
 * @return true if a valid escape sequence was present;
 * false otherwise.
 */
#define isHighSurrogate(x) (((x) >= 0xD800U) && ((x) <= 0xDBFFU))
#define isLowSurrogate(x) (((x) >= 0xDC00U) && ((x) <= 0xDFFFU))

static bool skipHexEscape(const char *buf,
                          size_t *start,
                          size_t max)
{
    bool ret = false;
    size_t i = 0U;
    uint16_t value = 0U;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U));

    i = *start;

    if (skipOneHexEscape(buf, &i, max, &value) == true)
    {
        if (isHighSurrogate(value))
        {
            if ((skipOneHexEscape(buf, &i, max, &value) == true) &&
                (isLowSurrogate(value)))
            {
                ret = true;
            }
        }
        else if (isLowSurrogate(value))
        {
            /* premature low surrogate */
        }
        else
        {
            ret = true;
        }
    }

    if (ret == true)
    {
        *start = i;
    }

    return ret;
}

/**
 * @brief Advance buffer index beyond an escape sequence.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 *
 * @return true if a valid escape sequence was present;
 * false otherwise.
 */
static bool skipEscape(const char *buf,
                       size_t *start,
                       size_t max)
{
    bool ret = false;
    size_t i = 0U;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U));

    i = *start;

    if ((i < (max - 1U)) && (buf[i] == '\\'))
    {
        char c = buf[i + 1U];

        switch (c)
        {
        case 'u':
            ret = skipHexEscape(buf, &i, max);
            break;

        case '"':
        case '\\':
        case '/':
        case 'b':
        case 'f':
        case 'n':
        case 'r':
        case 't':
            i += 2U;
            ret = true;
            break;

        default:
            break;
        }
    }

    if (ret == true)
    {
        *start = i;
    }

    return ret;
}

#if INSN_UTF8
#if INSN_TCOR
/* Stops a UTF-8 run: a control char, '"' or '\\' (bytes past the end of
 * the buffer read as 0, a control char). */
#define UTF8_RUN_STOP_PAT TCOR_PAT(0x00U, 0x1FU, '"', '\\')
/* Bytes that are never valid in UTF-8: C0, C1 and F5-FF. */
#define UTF8_BAD_PAT TCOR_PAT(0xF5U, 0xFFU, 0xC0U, 0xC1U)
#else
/* First-exact: stops a UTF-8 run: a control char, '"' or '\\' (bytes past
 * the end of the buffer read as 0, a control char).  Borrows only start in
 * those lanes, and lanes >= 0x80 are cut off. */
static inline uint32_t utf8RunStopMask(uint32_t x)
{
    uint32_t q = x ^ W_SPLAT('"');
    uint32_t b = x ^ W_SPLAT('\\');

    return ((q - W_ONES) | (b - W_ONES) | (x - W_SPLAT(0x20U))) & ~x & W_HIGHS;
}

/* First-exact: bytes that are never valid in UTF-8: C0, C1 and F5-FF.  The
 * F5-FF test adds to 7 bits, so it cannot carry out of a lane. */
static inline uint32_t utf8BadMask(uint32_t x)
{
    uint32_t c0 = (x ^ W_SPLAT(0xC0U)) & W_SPLAT(0xFEU); /* 0 for C0, C1 */
    uint32_t f5 = ((x & ~W_HIGHS) + W_SPLAT(0x80U - 0x75U)) & x;

    return (((c0 - W_ONES) & ~c0) | f5) & W_HIGHS;
}

/* A UTF8SEQ result as a mask: bit i to bit 7 of lane i. */
static inline uint32_t utf8SeqLanes(uint32_t u)
{
    return (u * 0x10204080U) & W_HIGHS;
}
#endif

/* The aligned word at a, reading only its bytes inside buf[0..max); the
 * others are 0. */
static inline uint32_t loadWordIn(const char *buf,
                                  const char *a,
                                  size_t max)
{
    uint32_t w = 0U;
    uint32_t k = 0U;

    if (wordInside_(a, buf, &buf[max]))
    {
        w = loadWord(a);
    }
    else
    {
        for (k = 0U; k < 4U; k++)
        {
            uintptr_t q = (uintptr_t)a + k;

            if ((q >= (uintptr_t)buf) && (q < (uintptr_t)&buf[max]))
            {
                w |= (uint32_t)(uint8_t)a[k] << (8U * k);
            }
        }
    }

    return w;
}

/**
 * @brief Skip string text that holds non-ASCII chars, a word at a time.
 *
 * Each aligned word is checked with UTF8SEQ, which flags a byte that breaks
 * a multi-byte sequence given the bytes before it, and one TCOR for bytes
 * never valid in UTF-8.  The run ends at the first control char, '"' or
 * '\\', which the caller handles; a sequence cut short by that char is
 * flagged at its lane.  Lanes before buf[*start] are only context: they hold
 * complete chars already checked.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index of a non-ASCII char; on success, the index
 * of the char that ends the run (max at the end of the buffer).
 * @param[in] max  The size of the buffer.
 *
 * @return true if the run was valid UTF-8; false otherwise.
 */
static bool skipUTF8Run(const char *buf,
                        size_t *start,
                        size_t max)
{
    bool ret = false;
    const char *p = &buf[*start];
    uint32_t off = wordOffset(p);
    const char *a = &p[-(ptrdiff_t)off];
    uint32_t keep = lanesFrom_(off); /* lanes at or after p */
    uint32_t prev = loadWordIn(buf, &a[-4], max);

    for (;;)
    {
        uint32_t w = loadWordIn(buf, a, max);
#if INSN_TCOR
        uint32_t stop = tcor(w, UTF8_RUN_STOP_PAT) & keep;
        uint32_t bad = (utf8seq(w, prev) | tcor(w, UTF8_BAD_PAT)) & keep;
#else
        /* Lanes before p as 0xFF: neither mask borrows out of them. */
        uint32_t x = w | ~keep;
        uint32_t stop = utf8RunStopMask(x);
        uint32_t bad = (utf8SeqLanes(utf8seq(w, prev)) | utf8BadMask(x)) & keep;
#endif

        if (stop != 0U)
        {
            /* lanes up to and including the first stop */
            uint32_t upTo = ((stop & (0U - stop)) << 1) - 1U;

            if ((bad & upTo) == 0U)
            {
                *start = (size_t)(a - buf) + firstByte(stop);
                ret = true;
            }

            break;
        }

        if (bad != 0U)
        {
            break;
        }

        prev = w;
        a = &a[4];
        keep = LANES_ALL;
    }

    return ret;
}
#else
/**
 * @brief Advance buffer index beyond a UTF-8 code point.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 *
 * @return true if a valid code point was present;
 * false otherwise.
 *
 * 00-7F    Single-byte character
 * 80-BF    Trailing byte
 * C0-DF    Leading byte of two-byte character
 * E0-EF    Leading byte of three-byte character
 * F0-F7    Leading byte of four-byte character
 * F8-FB    Illegal (formerly leading byte of five-byte character)
 * FC-FD    Illegal (formerly leading byte of six-byte character)
 * FE-FF    Illegal
 *
 * The octet values C0, C1, and F5 to FF are illegal, since C0 and C1
 * would introduce a non-shortest sequence, and F5 or above would
 * introduce a value greater than the last code point, 0x10FFFF.
 */
static bool skipUTF8MultiByte(const char *buf,
                              size_t *start,
                              size_t max)
{
    bool ret = false;
    size_t i = 0U;
    uint32_t w = 0U, lead = 0U, second = 0U;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U));

    i = *start;
    coreJSON_ASSERT(i < max);
    coreJSON_ASSERT(!isascii_(buf[i]));

    /* The whole sequence is checked from one word: lane 0 is the leading
     * byte, lanes 1-3 the trailing bytes. */
    w = loadWordAt(buf, i, max);
    lead = w & 0xFFU;
    second = (w >> 8) & 0xFFU;

    if ((lead > 0xC1U) && (lead < 0xF5U))
    {
        size_t length = 0U;
        uint32_t trail = 0U;              /* top two bits of each trailing byte */
        uint32_t lo = 0x80U, hi = 0xBFU; /* range of the second byte */

        if (lead < 0xE0U)
        {
            length = 2U;
            trail = 0x0000C000U;
        }
        else if (lead < 0xF0U)
        {
            length = 3U;
            trail = 0x00C0C000U;

            if (lead == 0xE0U)
            {
                lo = 0xA0U; /* below U+0800: not the shortest form */
            }
            else if (lead == 0xEDU)
            {
                hi = 0x9FU; /* U+D800 to U+DFFF: surrogates */
            }
            else
            {
                /* MISRA 15.7 */
            }
        }
        else
        {
            length = 4U;
            trail = 0xC0C0C000U;

            if (lead == 0xF0U)
            {
                lo = 0x90U; /* below U+10000: not the shortest form */
            }
            else if (lead == 0xF4U)
            {
                hi = 0x8FU; /* above U+10FFFF */
            }
            else
            {
                /* MISRA 15.7 */
            }
        }

        /* Trailing bytes must match 10xxxxxx and lie inside the buffer. */
        if (((w & trail) == (trail & W_HIGHS)) &&
            ((second - lo) <= (hi - lo)) &&
            (length <= (max - i)))
        {
            *start = i + length;
            ret = true;
        }
    }

    return ret;
}

/**
 * @brief Advance buffer index beyond an ASCII or UTF-8 code point.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 *
 * @return true if a valid code point was present;
 * false otherwise.
 */
static bool skipUTF8(const char *buf,
                     size_t *start,
                     size_t max)
{
    bool ret = false;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U));

    if (*start < max)
    {
        if (isascii_(buf[*start]))
        {
            *start += 1U;
            ret = true;
        }
        else
        {
            ret = skipUTF8MultiByte(buf, start, max);
        }
    }

    return ret;
}
#endif

/* Scalar form of stringStopMask() for one char. */
#define isStringStop_(c) \
    ((((uint8_t)(c) - 0x20U) >= 0x60U) || ((c) == '"') || ((c) == '\\'))

/**
 * @brief Finish a string that holds escapes, control or non-ASCII chars.
 *
 * Same per-char handling as the original skipString() loop, but the plain
 * runs between such chars are skipped 4 bytes at a time.  Kept out of
 * skipString() so that plain strings never pay for its stack frame.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  On success, the index after the closing quote.
 * @param[in] i  The index of the first stop char that is not '"'.
 * @param[in] max  The size of the buffer.
 *
 * @return true if the rest of the string was valid; false otherwise.
 */
__attribute__((noinline)) static bool skipStringRest(const char *buf,
                                                     size_t *start,
                                                     size_t i,
                                                     size_t max)
{
    int8_t status = 0;

    while (status == 0)
    {
        /* Bytewise from the stop char until STRING_PLAIN_RUN plain chars in
         * a row: text such as Korean is mostly multibyte chars with short
         * ASCII gaps, which are not worth a word scan. */
        size_t plain = 0U;

        while ((i < max) && (plain < STRING_PLAIN_RUN))
        {
            size_t j = i;

            if (!isStringStop_(buf[i]))
            {
                plain++;
                i++;
                continue;
            }

            plain = 0U;

            if (buf[i] == '"')
            {
                status = 1;
                i++;
                break;
            }

            if (buf[i] == '\\')
            {
                if (skipEscape(buf, &j, max) != true)
                {
                    status = -1;
                    break;
                }
            }
            /* An unescaped control character is not allowed. */
            else if (iscntrl_(buf[i]))
            {
                status = -1;
                break;
            }
#if INSN_UTF8
            /* Non-ASCII: check the text from here to the next control
             * char, '"' or '\\' as UTF-8, a word at a time. */
            else if (skipUTF8Run(buf, &j, max) != true)
#else
            else if (skipUTF8(buf, &j, max) != true)
#endif
            {
                status = -1;
                break;
            }
            else
            {
                /* MISRA 15.7 */
            }

            i = j;
        }

        if (status == 0)
        {
            /* Plain content up to the next stop char, 4 bytes at a time. */
            i = (i < max) ? findStringStop(buf, i, max) : max;

            if (i == max)
            {
                status = -1;
            }
        }
    }

    if (status > 0)
    {
        *start = i;
    }

    return (status > 0) ? true : false;
}

/**
 * @brief Advance buffer index beyond a double-quoted string.
 *
 * The first chars are checked bytewise, then plain content is skipped
 * 4 bytes at a time.  If the first stop char is the closing quote (a plain
 * string), that is all; anything else continues in skipStringRest().
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 *
 * @return true if a valid string was present;
 * false otherwise.
 */
__attribute__((always_inline)) static inline bool skipString(const char *buf,
                       size_t *start,
                       size_t max)
{
    bool ret = false;
    size_t i = 0;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U));

    i = *start;

    if ((i < max) && (buf[i] == '"'))
    {
        i++;

        if (i < max)
        {
            i = findStringStop(buf, i, max);
        }

        if (i < max)
        {
            if (buf[i] == '"')
            {
                *start = i + 1U;
                ret = true;
            }
            else
            {
                ret = skipStringRest(buf, start, i, max);
            }
        }
    }

    return ret;
}

/**
 * @brief Compare the leading n bytes of two character sequences.
 *
 * @param[in] a  first character sequence
 * @param[in] b  second character sequence
 * @param[in] n  number of bytes
 *
 * @return true if the sequences are the same;
 * false otherwise
 */
static bool strnEq(const char *a,
                   const char *b,
                   size_t n)
{
    size_t i = 0U;

    coreJSON_ASSERT((a != NULL) && (b != NULL));

    for (i = 0; i < n; i++)
    {
        if (a[i] != b[i])
        {
            break;
        }
    }

    return (i == n) ? true : false;
}

/**
 * @brief Advance buffer index beyond a literal.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 * @param[in] literal  The type of literal.
 * @param[in] length  The length of the literal.
 *
 * @return true if the literal was present;
 * false otherwise.
 */
static bool skipLiteral(const char *buf,
                        size_t *start,
                        size_t max,
                        const char *literal,
                        size_t length)
{
    bool ret = false;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U));
    coreJSON_ASSERT(literal != NULL);

    if ((*start < max) && (length <= (max - *start)))
    {
        if (length >= 4U)
        {
            /* The first 4 chars as one word, the rest bytewise. */
            uint32_t lit;

            __builtin_memcpy(&lit, literal, sizeof(lit));
            ret = (loadWordAt(buf, *start, max) == lit) &&
                  strnEq(&buf[*start + 4U], &literal[4], length - 4U);
        }
        else
        {
            ret = strnEq(&buf[*start], literal, length);
        }
    }

    if (ret == true)
    {
        *start += length;
    }

    return ret;
}

/**
 * @brief Advance buffer index beyond a JSON literal.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 *
 * @return true if a valid literal was present;
 * false otherwise.
 */
static bool skipAnyLiteral(const char *buf,
                           size_t *start,
                           size_t max)
{
    bool ret = false;

#define skipLit_(x) \
    (skipLiteral(buf, start, max, (x), (sizeof(x) - 1UL)) == true)

    /* The first char picks the only literal that can match. */
    if (*start < max)
    {
        switch (buf[*start])
        {
        case 't':
            ret = skipLit_("true");
            break;

        case 'f':
            ret = skipLit_("false");
            break;

        case 'n':
            ret = skipLit_("null");
            break;

        default:
            ret = false;
            break;
        }
    }

    return ret;
}

/**
 * @brief Advance buffer index beyond one or more digits.
 * Optionally, output the integer value of the digits.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 * @param[out] outValue  The integer value of the digits.
 *
 * @note outValue may be NULL.  If not NULL, and the output
 * exceeds ~2 billion, then -1 is output.
 *
 * @return true if a digit was present;
 * false otherwise.
 */
#define MAX_FACTOR (MAX_INDEX_VALUE / 10)
static bool skipDigits(const char *buf,
                       size_t *start,
                       size_t max,
                       int32_t *outValue)
{
    bool ret = false;
    size_t i = 0U, saveStart = 0U;
    int32_t value = 0;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U));

    saveStart = *start;

    if (outValue == NULL)
    {
        /* Validation only: short numbers bytewise, longer digit runs 4 per
         * word. */
        size_t limit = scalarLimit_(saveStart, max, DIGIT_SCALAR_RUN);

        for (i = saveStart; (i < limit) && isdigit_(buf[i]); i++)
        {
        }

        if ((i == limit) && (i < max))
        {
            i = findNotDigit(buf, i, max);
        }
    }
    else
    {
        for (i = *start; i < max; i++)
        {
            if (!isdigit_(buf[i]))
            {
                break;
            }

            if (value > -1)
            {
                if (value <= MAX_FACTOR)
                {
                    /* value * 10 + the digit, the low nibble of the char. */
                    value = (value * 10) + (int32_t)((uint8_t)buf[i] & 0xFU);
                }
                else
                {
                    value = -1;
                }
            }
        }
    }

    if (i > saveStart)
    {
        ret = true;
        *start = i;

        if (outValue != NULL)
        {
            *outValue = value;
        }
    }

    return ret;
}

/**
 * @brief Advance buffer index beyond the decimal portion of a number.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 */
static void skipDecimals(const char *buf,
                         size_t *start,
                         size_t max)
{
    size_t i = 0U;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U));

    i = *start;

    if ((i < max) && (buf[i] == '.'))
    {
        i++;

        if (skipDigits(buf, &i, max, NULL) == true)
        {
            *start = i;
        }
    }
}

/**
 * @brief Advance buffer index beyond the exponent portion of a number.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 */
static void skipExponent(const char *buf,
                         size_t *start,
                         size_t max)
{
    size_t i = 0U;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U));

    i = *start;

    if ((i < max) && ((buf[i] == 'e') || (buf[i] == 'E')))
    {
        i++;

        if ((i < max) && ((buf[i] == '-') || (buf[i] == '+')))
        {
            i++;
        }

        if (skipDigits(buf, &i, max, NULL) == true)
        {
            *start = i;
        }
    }
}

/**
 * @brief Advance buffer index beyond a number.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 *
 * @return true if a valid number was present;
 * false otherwise.
 */
static bool skipNumber(const char *buf,
                       size_t *start,
                       size_t max)
{
    bool ret = false;
    size_t i = 0U;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U));

    i = *start;

    if ((i < max) && (buf[i] == '-'))
    {
        i++;
    }

    if (i < max)
    {
        /* JSON disallows superfluous leading zeroes, so an
         * initial zero must either be alone, or followed by
         * a decimal or exponent.
         *
         * Should there be a digit after the zero, that digit
         * will not be skipped by this function, and later parsing
         * will judge this an illegal document. */
        if (buf[i] == '0')
        {
            ret = true;
            i++;
        }
        else
        {
            ret = skipDigits(buf, &i, max, NULL);
        }
    }

    if (ret == true)
    {
        skipDecimals(buf, &i, max);
        skipExponent(buf, &i, max);
        *start = i;
    }

    return ret;
}

/**
 * @brief Advance buffer index beyond a scalar value.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 *
 * @return true if a scalar value was present;
 * false otherwise.
 */
static bool skipAnyScalar(const char *buf,
                          size_t *start,
                          size_t max)
{
    bool ret = false;

    if (skipString(buf, start, max) == true)
    {
        ret = true;
    }
    else if (skipAnyLiteral(buf, start, max) == true)
    {
        ret = true;
    }
    else if (skipNumber(buf, start, max) == true)
    {
        ret = true;
    }
    else
    {
        ret = false;
    }

    return ret;
}

/**
 * @brief Advance buffer index beyond a comma separator
 * and surrounding whitespace.
 *
 * JSON uses a comma to separate values in an array and key-value
 * pairs in an object.  JSON does not permit a trailing comma.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 *
 * @return true if a non-terminal comma was present;
 * false otherwise.
 */
static bool skipSpaceAndComma(const char *buf,
                              size_t *start,
                              size_t max)
{
    bool ret = false;
    size_t i = 0U;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U));

    skipSpace(buf, start, max);
    i = *start;

    if ((i < max) && (buf[i] == ','))
    {
        i++;
        skipSpace(buf, &i, max);

        if ((i < max) && !isCloseBracket_(buf[i]))
        {
            ret = true;
            *start = i;
        }
    }

    return ret;
}

/**
 * @brief Advance buffer index beyond the scalar values of an array.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 *
 * @note Stops advance if a value is an object or array.
 */
static bool skipArrayScalars(const char *buf,
                             size_t *start,
                             size_t max)
{
    size_t i = 0U;
    bool ret = true;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U));

    i = *start;

    while (i < max)
    {
        if (skipAnyScalar(buf, &i, max) != true)
        {
            break;
        }

        if (skipSpaceAndComma(buf, &i, max) != true)
        {
            /* After parsing a scalar, we must either have a comma (followed by more content)
             * or be at a closing bracket. If neither, the array is malformed. */
            if ((i >= max) || !isSquareClose_(buf[i]))
            {
                ret = false;
            }

            break;
        }
    }

    *start = i;
    return ret;
}

/**
 * @brief Advance buffer index beyond the scalar key-value pairs
 * of an object.
 *
 * In JSON, objects consist of comma-separated key-value pairs.
 * A key is always a string (a scalar) while a value may be a
 * scalar, an object, or an array.  A colon must appear between
 * each key and value.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 *
 * @return true if a valid scalar key-value pairs were present;
 * false otherwise.
 *
 * @note Stops advance if a value is an object or array.
 */
static bool skipObjectScalars(const char *buf,
                              size_t *start,
                              size_t max)
{
    size_t i = 0U;
    bool comma = false;
    bool ret = true;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U));

    i = *start;

    while (i < max)
    {
        if (skipString(buf, &i, max) != true)
        {
            ret = false;
            break;
        }

        skipSpace(buf, &i, max);

        if ((i < max) && (buf[i] != ':'))
        {
            ret = false;
            break;
        }

        i++;
        skipSpace(buf, &i, max);

        if ((i < max) && isOpenBracket_(buf[i]))
        {
            *start = i;
            break;
        }

        if (skipAnyScalar(buf, &i, max) != true)
        {
            ret = false;
            break;
        }

        comma = skipSpaceAndComma(buf, &i, max);
        *start = i;

        if (comma != true)
        {
            break;
        }
    }

    return ret;
}

/**
 * @brief Advance buffer index beyond one or more scalars.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 * @param[in] mode  The first character of an array '[' or object '{'.
 *
 * @return true if a valid scalers were present;
 * false otherwise.
 */
static bool skipScalars(const char *buf,
                        size_t *start,
                        size_t max,
                        char mode)
{
    size_t i = 0U;
    bool modeIsOpenBracket = (bool)isOpenBracket_(mode);
    bool ret = true;

    /* assert function may be implemented in macro using a # or ## operator.
     * Using a local variable here to prevent macro replacement is subjected
     * to macro itself. */
    coreJSON_ASSERT(modeIsOpenBracket != false);

    /* Adding this line to avoid unused variable warning in release mode. */
    (void)modeIsOpenBracket;

    skipSpace(buf, start, max);

    i = *start;

    if (i < max)
    {
        if (mode == '[')
        {
            if (!isSquareClose_(buf[i]))
            {
                ret = skipArrayScalars(buf, start, max);
            }
        }
        else
        {
            if (!isCurlyClose_(buf[i]))
            {
                ret = skipObjectScalars(buf, start, max);
            }
        }
    }

    return ret;
}

/**
 * @brief Advance buffer index beyond a collection and handle nesting.
 *
 * A stack is used to continue parsing the prior collection type
 * when a nested collection is finished.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 *
 * @return #JSONSuccess if the buffer contents are a valid JSON collection;
 * #JSONIllegalDocument if the buffer contents are NOT valid JSON;
 * #JSONMaxDepthExceeded if object and array nesting exceeds a threshold;
 * #JSONPartial if the buffer contents are potentially valid but incomplete.
 */
#ifndef JSON_MAX_DEPTH
#define JSON_MAX_DEPTH 32
#endif
static JSONStatus_t skipCollection(const char *buf,
                                   size_t *start,
                                   size_t max)
{
    JSONStatus_t ret = JSONPartial;
    char c, stack[JSON_MAX_DEPTH];
    int16_t depth = -1;
    size_t i = 0U;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U));

    i = *start;

    while (i < max)
    {
        c = buf[i];
        i++;

        switch (c)
        {
        case '{':
        case '[':
            depth++;

            if (depth >= JSON_MAX_DEPTH)
            {
                ret = JSONMaxDepthExceeded;
                break;
            }

            stack[depth] = c;

            if (skipScalars(buf, &i, max, stack[depth]) != true)
            {
                ret = JSONIllegalDocument;
            }

            break;

        case '}':
        case ']':

            if ((depth > 0) && (depth < JSON_MAX_DEPTH) &&
                isMatchingBracket_(stack[depth], c))
            {
                depth--;

                if (skipSpaceAndComma(buf, &i, max) == true)
                {
                    if (skipScalars(buf, &i, max, stack[depth]) != true)
                    {
                        ret = JSONIllegalDocument;
                    }
                }
                else
                {
                    /* After closing a nested collection, if there is no comma found when calling
                     * skipSpaceAndComma, then we must be at the end of the parent collection. */
                    if ((i < max) && !isMatchingBracket_(stack[depth], buf[i]))
                    {
                        ret = JSONIllegalDocument;
                    }
                }

                break;
            }

            ret = ((depth == 0) && isMatchingBracket_(stack[depth], c)) ? JSONSuccess : JSONIllegalDocument;
            break;

        default:
            ret = JSONIllegalDocument;
            break;
        }

        if (ret != JSONPartial)
        {
            break;
        }
    }

    if (ret == JSONSuccess)
    {
        *start = i;
    }

    return ret;
}

/** @endcond */

/**
 * See core_json.h for docs.
 *
 * Verify that the entire buffer contains exactly one scalar
 * or collection within optional whitespace.
 */
JSONStatus_t JSON_Validate(const char *buf,
                           size_t max)
{
    JSONStatus_t ret;
    size_t i = 0U;

    if (buf == NULL)
    {
        ret = JSONNullParameter;
    }
    else if (max == 0U)
    {
        ret = JSONBadParameter;
    }
    else
    {
        skipSpace(buf, &i, max);

/** @cond DO_NOT_DOCUMENT */
#ifndef JSON_VALIDATE_COLLECTIONS_ONLY
        if (skipAnyScalar(buf, &i, max) == true)
        {
            ret = JSONSuccess;
        }
        else
#endif
        /** @endcond */
        {
            ret = skipCollection(buf, &i, max);
        }
    }

    if ((ret == JSONSuccess) && (i < max))
    {
        skipSpace(buf, &i, max);

        if (i != max)
        {
            ret = JSONIllegalDocument;
        }
    }

    return ret;
}

/** @cond DO_NOT_DOCUMENT */

/**
 * @brief Output index and length for the next value.
 *
 * Also advances the buffer index beyond the value.
 * The value may be a scalar or a collection.
 * The start index should point to the beginning of the value.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 * @param[out] value  A pointer to receive the index of the value.
 * @param[out] valueLength  A pointer to receive the length of the value.
 *
 * @return true if a value was present;
 * false otherwise.
 */
static bool nextValue(const char *buf,
                      size_t *start,
                      size_t max,
                      size_t *value,
                      size_t *valueLength)
{
    bool ret = true;
    size_t i = 0U, valueStart = 0U;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U));
    coreJSON_ASSERT((value != NULL) && (valueLength != NULL));

    i = *start;
    valueStart = i;

    if (skipAnyScalar(buf, &i, max) == true)
    {
        *value = valueStart;
        *valueLength = i - valueStart;
    }
    else if (skipCollection(buf, &i, max) == JSONSuccess)
    {
        *value = valueStart;
        *valueLength = i - valueStart;
    }
    else
    {
        ret = false;
    }

    if (ret == true)
    {
        *start = i;
    }

    return ret;
}

/**
 * @brief Output indexes for the next key-value pair of an object.
 *
 * Also advances the buffer index beyond the key-value pair.
 * The value may be a scalar or a collection.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 * @param[out] key  A pointer to receive the index of the key.
 * @param[out] keyLength  A pointer to receive the length of the key.
 * @param[out] value  A pointer to receive the index of the value.
 * @param[out] valueLength  A pointer to receive the length of the value.
 *
 * @return true if a key-value pair was present;
 * false otherwise.
 */
static bool nextKeyValuePair(const char *buf,
                             size_t *start,
                             size_t max,
                             size_t *key,
                             size_t *keyLength,
                             size_t *value,
                             size_t *valueLength)
{
    bool ret = true;
    size_t i = 0U, keyStart = 0U;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (max > 0U));
    coreJSON_ASSERT((key != NULL) && (keyLength != NULL));
    coreJSON_ASSERT((value != NULL) && (valueLength != NULL));

    i = *start;
    keyStart = i;

    if (skipString(buf, &i, max) == true)
    {
        *key = keyStart + 1U;
        *keyLength = i - keyStart - 2U;
    }
    else
    {
        ret = false;
    }

    if (ret == true)
    {
        skipSpace(buf, &i, max);

        if ((i < max) && (buf[i] == ':'))
        {
            i++;
            skipSpace(buf, &i, max);
        }
        else
        {
            ret = false;
        }
    }

    if (ret == true)
    {
        ret = nextValue(buf, &i, max, value, valueLength);
    }

    if (ret == true)
    {
        *start = i;
    }

    return ret;
}

/**
 * @brief Find a key in a JSON object and output a pointer to its value.
 *
 * @param[in] buf  The buffer to search.
 * @param[in] max  size of the buffer.
 * @param[in] query  The object keys and array indexes to search for.
 * @param[in] queryLength  Length of the key.
 * @param[out] outValue  A pointer to receive the index of the value found.
 * @param[out] outValueLength  A pointer to receive the length of the value found.
 *
 * Iterate over the key-value pairs of an object, looking for a matching key.
 *
 * @return true if the query is matched and the value output;
 * false otherwise.
 *
 * @note Parsing stops upon finding a match.
 */
static bool objectSearch(const char *buf,
                         size_t max,
                         const char *query,
                         size_t queryLength,
                         size_t *outValue,
                         size_t *outValueLength)
{
    bool ret = false;

    size_t i = 0U, key = 0U, keyLength = 0U, value = 0U, valueLength = 0U;

    coreJSON_ASSERT((buf != NULL) && (query != NULL));
    coreJSON_ASSERT((outValue != NULL) && (outValueLength != NULL));

    skipSpace(buf, &i, max);

    if ((i < max) && (buf[i] == '{'))
    {
        i++;
        skipSpace(buf, &i, max);

        while (i < max)
        {
            if (nextKeyValuePair(buf, &i, max, &key, &keyLength,
                                 &value, &valueLength) != true)
            {
                break;
            }

            if ((queryLength == keyLength) &&
                (strnEq(query, &buf[key], keyLength) == true))
            {
                ret = true;
                break;
            }

            if (skipSpaceAndComma(buf, &i, max) != true)
            {
                break;
            }
        }
    }

    if (ret == true)
    {
        *outValue = value;
        *outValueLength = valueLength;
    }

    return ret;
}

/**
 * @brief Find an index in a JSON array and output a pointer to its value.
 *
 * @param[in] buf  The buffer to search.
 * @param[in] max  size of the buffer.
 * @param[in] queryIndex  The index to search for.
 * @param[out] outValue  A pointer to receive the index of the value found.
 * @param[out] outValueLength  A pointer to receive the length of the value found.
 *
 * Iterate over the values of an array, looking for a matching index.
 *
 * @return true if the queryIndex is found and the value output;
 * false otherwise.
 *
 * @note Parsing stops upon finding a match.
 */
static bool arraySearch(const char *buf,
                        size_t max,
                        uint32_t queryIndex,
                        size_t *outValue,
                        size_t *outValueLength)
{
    bool ret = false;
    size_t i = 0U, value = 0U, valueLength = 0U;
    uint32_t currentIndex = 0U;

    coreJSON_ASSERT(buf != NULL);
    coreJSON_ASSERT((outValue != NULL) && (outValueLength != NULL));

    skipSpace(buf, &i, max);

    if ((i < max) && (buf[i] == '['))
    {
        i++;
        skipSpace(buf, &i, max);

        while (i < max)
        {
            if (nextValue(buf, &i, max, &value, &valueLength) != true)
            {
                break;
            }

            if (currentIndex == queryIndex)
            {
                ret = true;
                break;
            }

            if ((skipSpaceAndComma(buf, &i, max) != true) ||
                (currentIndex == UINT32_MAX))
            {
                break;
            }

            currentIndex++;
        }
    }

    if (ret == true)
    {
        *outValue = value;
        *outValueLength = valueLength;
    }

    return ret;
}

/**
 * @brief Advance buffer index beyond a query part.
 *
 * The part is the portion of the query which is not
 * a separator or array index.
 *
 * @param[in] buf  The buffer to parse.
 * @param[in,out] start  The index at which to begin.
 * @param[in] max  The size of the buffer.
 * @param[out] outLength  The length of the query part.
 *
 * @return true if a valid string was present;
 * false otherwise.
 */
#ifndef JSON_QUERY_KEY_SEPARATOR
#define JSON_QUERY_KEY_SEPARATOR '.'
#endif
#define isSeparator_(x) ((x) == JSON_QUERY_KEY_SEPARATOR)
static bool skipQueryPart(const char *buf,
                          size_t *start,
                          size_t max,
                          size_t *outLength)
{
    bool ret = false;
    size_t i = 0U;

    coreJSON_ASSERT((buf != NULL) && (start != NULL) && (outLength != NULL));
    coreJSON_ASSERT(max > 0U);

    i = *start;

    while ((i < max) &&
           !isSeparator_(buf[i]) &&
           !isSquareOpen_(buf[i]))
    {
        i++;
    }

    if (i > *start)
    {
        ret = true;
        *outLength = i - *start;
        *start = i;
    }

    return ret;
}

/**
 * @brief Handle a nested search by iterating over the parts of the query.
 *
 * @param[in] buf  The buffer to search.
 * @param[in] max  size of the buffer.
 * @param[in] query  The object keys and array indexes to search for.
 * @param[in] queryLength  Length of the key.
 * @param[out] outValue  A pointer to receive the index of the value found.
 * @param[out] outValueLength  A pointer to receive the length of the value found.
 *
 * @return #JSONSuccess if the query is matched and the value output;
 * #JSONBadParameter if the query is empty, or any part is empty,
 * or an index is too large to convert;
 * #JSONNotFound if the query is NOT found.
 *
 * @note Parsing stops upon finding a match.
 */
static JSONStatus_t multiSearch(const char *buf,
                                size_t max,
                                const char *query,
                                size_t queryLength,
                                size_t *outValue,
                                size_t *outValueLength)
{
    JSONStatus_t ret = JSONSuccess;
    size_t i = 0U, start = 0U, queryStart = 0U, value = 0U, length = max;

    coreJSON_ASSERT((buf != NULL) && (query != NULL));
    coreJSON_ASSERT((outValue != NULL) && (outValueLength != NULL));
    coreJSON_ASSERT((max > 0U) && (queryLength > 0U));

    while (i < queryLength)
    {
        bool found = false;

        if (isSquareOpen_(query[i]))
        {
            int32_t queryIndex = -1;
            i++;

            (void)skipDigits(query, &i, queryLength, &queryIndex);

            if ((queryIndex < 0) ||
                (i >= queryLength) || !isSquareClose_(query[i]))
            {
                ret = JSONBadParameter;
                break;
            }

            i++;

            found = arraySearch(&buf[start], length, (uint32_t)queryIndex, &value, &length);
        }
        else
        {
            size_t keyLength = 0;

            queryStart = i;

            if ((skipQueryPart(query, &i, queryLength, &keyLength) != true) ||
                /* catch an empty key part or a trailing separator */
                (i == (queryLength - 1U)))
            {
                ret = JSONBadParameter;
                break;
            }

            found = objectSearch(&buf[start], length, &query[queryStart], keyLength, &value, &length);
        }

        if (found == false)
        {
            ret = JSONNotFound;
            break;
        }

        start += value;

        if ((i < queryLength) && isSeparator_(query[i]))
        {
            i++;
        }
    }

    if (ret == JSONSuccess)
    {
        *outValue = start;
        *outValueLength = length;
    }

    return ret;
}

/**
 * @brief Return a JSON type based on a separator character or
 * the first character of a value.
 *
 * @param[in] c  The character to classify.
 *
 * @return an enum of JSONTypes_t
 */
static JSONTypes_t getType(char c)
{
    JSONTypes_t t;

    switch (c)
    {
    case '"':
        t = JSONString;
        break;

    case '{':
        t = JSONObject;
        break;

    case '[':
        t = JSONArray;
        break;

    case 't':
        t = JSONTrue;
        break;

    case 'f':
        t = JSONFalse;
        break;

    case 'n':
        t = JSONNull;
        break;

    default:
        t = JSONNumber;
        break;
    }

    return t;
}

/** @endcond */

/**
 * See core_json.h for docs.
 */
JSONStatus_t JSON_SearchConst(const char *buf,
                              size_t max,
                              const char *query,
                              size_t queryLength,
                              const char **outValue,
                              size_t *outValueLength,
                              JSONTypes_t *outType)
{
    JSONStatus_t ret;
    size_t value = 0U;

    if ((buf == NULL) || (query == NULL) ||
        (outValue == NULL) || (outValueLength == NULL))
    {
        ret = JSONNullParameter;
    }
    else if ((max == 0U) || (queryLength == 0U))
    {
        ret = JSONBadParameter;
    }
    else
    {
        ret = multiSearch(buf, max, query, queryLength, &value, outValueLength);
    }

    if (ret == JSONSuccess)
    {
        JSONTypes_t t = getType(buf[value]);

        if (t == JSONString)
        {
            /* strip the surrounding quotes */
            value++;
            *outValueLength -= 2U;
        }

        *outValue = &buf[value];

        if (outType != NULL)
        {
            *outType = t;
        }
    }

    return ret;
}

/**
 * See core_json.h for docs.
 */
JSONStatus_t JSON_SearchT(char *buf,
                          size_t max,
                          const char *query,
                          size_t queryLength,
                          char **outValue,
                          size_t *outValueLength,
                          JSONTypes_t *outType)
{
    /* MISRA Ref 11.3.1 [Pointer conversion] */
    /* More details at: https://github.com/FreeRTOS/coreJSON/blob/main/MISRA.md#rule-113 */
    /* coverity[misra_c_2012_rule_11_3_violation] */
    return JSON_SearchConst((const char *)buf, max, query, queryLength, (const char **)outValue, outValueLength, outType);
}

/** @cond DO_NOT_DOCUMENT */

/**
 * @brief Output the next key-value pair or value from a collection.
 *
 * @param[in] buf  The buffer to search.
 * @param[in] max  size of the buffer.
 * @param[in] start  The index at which the collection begins.
 * @param[in,out] next  The index at which to seek the next value.
 * @param[out] outKey  A pointer to receive the index of the value found.
 * @param[out] outKeyLength  A pointer to receive the length of the value found.
 * @param[out] outValue  A pointer to receive the index of the value found.
 * @param[out] outValueLength  A pointer to receive the length of the value found.
 *
 * @return #JSONSuccess if a value is output;
 * #JSONIllegalDocument if the buffer does not begin with '[' or '{';
 * #JSONNotFound if there are no further values in the collection.
 */
static JSONStatus_t iterate(const char *buf,
                            size_t max,
                            size_t *start,
                            size_t *next,
                            size_t *outKey,
                            size_t *outKeyLength,
                            size_t *outValue,
                            size_t *outValueLength)
{
    JSONStatus_t ret = JSONNotFound;
    bool found = false;

    coreJSON_ASSERT((buf != NULL) && (max > 0U));
    coreJSON_ASSERT((start != NULL) && (next != NULL));
    coreJSON_ASSERT((outKey != NULL) && (outKeyLength != NULL));
    coreJSON_ASSERT((outValue != NULL) && (outValueLength != NULL));

    if (*start < max)
    {
        switch (buf[*start])
        {
        case '[':
            found = nextValue(buf, next, max, outValue, outValueLength);

            if (found == true)
            {
                *outKey = 0;
                *outKeyLength = 0;
            }

            break;

        case '{':
            found = nextKeyValuePair(buf, next, max, outKey, outKeyLength,
                                     outValue, outValueLength);
            break;

        default:
            ret = JSONIllegalDocument;
            break;
        }
    }

    if (found == true)
    {
        ret = JSONSuccess;
        (void)skipSpaceAndComma(buf, next, max);
    }

    return ret;
}

/** @endcond */

/**
 * See core_json.h for docs.
 */
JSONStatus_t JSON_Iterate(const char *buf,
                          size_t max,
                          size_t *start,
                          size_t *next,
                          JSONPair_t *outPair)
{
    JSONStatus_t ret;
    size_t key = 0U, keyLength = 0U, value = 0U, valueLength = 0U;

    if ((buf == NULL) || (start == NULL) || (next == NULL) ||
        (outPair == NULL))
    {
        ret = JSONNullParameter;
    }
    else if ((max == 0U) || (*start >= max) || (*next > max))
    {
        ret = JSONBadParameter;
    }
    else
    {
        skipSpace(buf, start, max);

        if (*next <= *start)
        {
            *next = *start + 1U;
            skipSpace(buf, next, max);
        }

        ret = iterate(buf, max, start, next, &key, &keyLength,
                      &value, &valueLength);
    }

    if (ret == JSONSuccess)
    {
        JSONTypes_t t = getType(buf[value]);

        if (t == JSONString)
        {
            /* strip the surrounding quotes */
            value++;
            valueLength -= 2U;
        }

        outPair->key = (key == 0U) ? NULL : &buf[key];
        outPair->keyLength = keyLength;
        outPair->value = &buf[value];
        outPair->valueLength = valueLength;
        outPair->jsonType = t;
    }

    return ret;
}
