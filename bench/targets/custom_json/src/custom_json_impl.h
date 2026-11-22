/* custom_json engine, shared by the variants.  Each custom_json_<variant>.c
 * defines these, then includes this file:
 *
 *   CJ_CLASSIFY(x, s, q, sp)  for one 32-bit word x (lane 0 = lowest
 *       address), 4-bit lane masks (bit i = lane i):
 *       s   structural candidates: '{' '}' '[' ']' ':' ','; may also flag
 *           other bytes that are invalid outside strings ('|', '\\', 0x0C,
 *           0x1A), which stage 2 rejects when it reads them
 *       q   '"'
 *       sp  control chars (< 0x20) and '\\': whatever needs a second look
 *           inside a string
 *   CJ_BACKSLASH(x)  4-bit lane mask of '\\'
 *   CJ_FIRST(m)      index of the lowest set bit of m (m != 0)
 *   CJ_HAVE_CTZ      defined if CJ_FIRST is one instruction (Zbb ctz)
 *   CJ_UTF8CHK(cur, prev)  optional: 4-bit mask of the bytes of cur that
 *       are invalid UTF-8 given the 3 bytes before them (the top of prev).
 *       With it, stage 1 checks a block's UTF-8 a few instructions per word
 *       instead of calling the byte checker cj_utf8().
 *
 * Stage 1 (cj_parse_ "refill"): the input is split into 32-byte blocks
 * starting at the aligned word holding buf[0].  For each block, 8 words are
 * classified and packed into 32-bit bitmaps S, Q, SP (bit b = byte b of the
 * block).  The string interior is the inclusive prefix XOR of Q, carried
 * across blocks; T = (S outside strings) | Q is the bitmap stage 2 walks.
 * A block whose string interior holds a control char or a backslash (or
 * that starts escaped) takes the slow path, which finds the escaped chars,
 * drops escaped quotes from Q, checks every escape and rejects raw control
 * chars in strings.  A block with any byte >= 0x80 is checked as UTF-8.
 *
 * Stage 2 walks T in order.  Everything outside strings is either a T bit
 * or lies in the gap between two T bits; gaps must be whitespace, except
 * where a value is expected, where a gap holds the number or literal (plus
 * whitespace).  String contents need no second look: stage 1 checked them.
 *
 * Safety: words are only loaded from 4-byte-aligned addresses, and a word
 * that straddles either end of the buffer is built from its in-buffer bytes
 * only; all other reads are bounds-checked.  No recursion: the nesting
 * kinds are a bit stack in one register, token parents an array of
 * CJ_MAX_DEPTH entries.
 */
#include <stdint.h>
#include <stddef.h>
#include "custom_json.h"

#ifndef CJ_MAX_DEPTH
#define CJ_MAX_DEPTH 32
#endif
/* Blocks of 32 bytes classified per stage 1 run. */
#ifndef CJ_WINDOW
#define CJ_WINDOW 8
#endif
#if (CJ_MAX_DEPTH < 1) || (CJ_MAX_DEPTH > 32)
#error "CJ_MAX_DEPTH must be 1..32: the nesting kinds are one bit per level in a uint32_t"
#endif

#define CJ_LIKELY(x) __builtin_expect(!!(x), 1)
#define CJ_UNLIKELY(x) __builtin_expect(!!(x), 0)

/* TCOR-style pattern: lanes in [lo, hi] (wrapping past 0xFF when lo > hi),
 * or equal to c0 or c1. */
#define CJ_PAT(lo, hi, c0, c1)                                          \
    ((uint32_t)(uint8_t)(lo) | ((uint32_t)(uint8_t)(hi) << 8) |        \
     ((uint32_t)(uint8_t)(c0) << 16) | ((uint32_t)(uint8_t)(c1) << 24))

/* a must be word aligned and a[0..3] inside the buffer. */
static inline uint32_t cj_load(uintptr_t a)
{
    uint32_t w;

    __builtin_memcpy(&w, __builtin_assume_aligned((const void *)a, 4), 4);
    return w;
}

/* The word at aligned address a, reading only its bytes inside [lo, hi);
 * the others are 0. */
static uint32_t cj_load_safe(uintptr_t a, uintptr_t lo, uintptr_t hi)
{
    uint32_t w = 0U;
    unsigned k;

    if ((a >= lo) && (a + 4U <= hi))
    {
        return cj_load(a);
    }

    if ((a >= hi) || (a + 4U <= lo))
    {
        return 0U;
    }

    for (k = 0U; k < 4U; k++)
    {
        if ((a + k >= lo) && (a + k < hi))
        {
            w |= (uint32_t)*(const uint8_t *)(a + k) << (8U * k);
        }
    }

    return w;
}

/* Inclusive prefix XOR: bit b = XOR of bits 0..b. */
static inline uint32_t cj_prefix_xor(uint32_t x)
{
    x ^= x << 1;
    x ^= x << 2;
    x ^= x << 4;
    x ^= x << 8;
    x ^= x << 16;
    return x;
}

static inline int cj_is_ws(uint32_t c)
{
    return (c == 0x20U) || (((c - 0x09U) < 5U) && (((0x13U >> (c - 0x09U)) & 1U) != 0U));
}

/* True if buf[i..e) is all whitespace.  (A word-at-a-time version with a
 * whitespace TCOR was slower: its code made stage 2 spill registers on
 * every path, also for the empty gaps of compact JSON.) */
static inline int cj_ws_only(const char *buf, int32_t i, int32_t e)
{
    for (; i < e; i++)
    {
        if (!cj_is_ws((uint8_t)buf[i]))
        {
            return 0;
        }
    }

    return 1;
}

/* Index of the first non-whitespace char in buf[i..e), or e. */
static inline int32_t cj_skip_ws(const char *buf, int32_t i, int32_t e)
{
    while ((i < e) && cj_is_ws((uint8_t)buf[i]))
    {
        i++;
    }

    return i;
}

/* The number or literal starting at buf[i]; returns its end, or -1.  It must
 * end at or before e, the next T bit.  Inlined: as a call it spilled stage
 * 2's registers for every number. */
#define CJ_DIGIT(c) (((uint32_t)(uint8_t)(c) - (uint32_t)'0') < 10U)
#define CJ_IN(i) ((i) < e)

__attribute__((always_inline)) static inline int32_t cj_scalar(const char *buf, int32_t i, int32_t e)
{
    uint32_t c = (uint8_t)buf[i];

    if (c == 't')
    {
        return ((e - i >= 4) && (buf[i + 1] == 'r') && (buf[i + 2] == 'u') && (buf[i + 3] == 'e')) ? (i + 4) : -1;
    }

    if (c == 'f')
    {
        return ((e - i >= 5) && (buf[i + 1] == 'a') && (buf[i + 2] == 'l') && (buf[i + 3] == 's') &&
                (buf[i + 4] == 'e')) ? (i + 5) : -1;
    }

    if (c == 'n')
    {
        return ((e - i >= 4) && (buf[i + 1] == 'u') && (buf[i + 2] == 'l') && (buf[i + 3] == 'l')) ? (i + 4) : -1;
    }

    /* -?(0|[1-9][0-9]*)(\.[0-9]+)?([eE][+-]?[0-9]+)? */
    if (c == '-')
    {
        if (++i >= e)
        {
            return -1;
        }

        c = (uint8_t)buf[i];
    }

    if (c == '0')
    {
        i++;
    }
    else if ((c - '1') < 9U)
    {
        do
        {
            i++;
        } while (CJ_IN(i) && CJ_DIGIT(buf[i]));
    }
    else
    {
        return -1;
    }

    if (CJ_IN(i) && (buf[i] == '.'))
    {
        i++;

        if (!CJ_IN(i) || !CJ_DIGIT(buf[i]))
        {
            return -1;
        }

        do
        {
            i++;
        } while (CJ_IN(i) && CJ_DIGIT(buf[i]));
    }

    if (CJ_IN(i) && (((uint8_t)buf[i] | 0x20U) == 'e'))
    {
        i++;

        if (CJ_IN(i) && ((buf[i] == '+') || (buf[i] == '-')))
        {
            i++;
        }

        if (!CJ_IN(i) || !CJ_DIGIT(buf[i]))
        {
            return -1;
        }

        do
        {
            i++;
        } while (CJ_IN(i) && CJ_DIGIT(buf[i]));
    }

    return i;
}

#undef CJ_IN

/* The 4 hex digits at buf[i..i+3] (inside the buffer), or -1. */
static int32_t cj_hex4(const char *buf, int32_t i)
{
    int32_t v = 0;
    int32_t k;

    for (k = 0; k < 4; k++)
    {
        uint32_t c = (uint8_t)buf[i + k];
        uint32_t d;

        if ((c - '0') < 10U)
        {
            d = c - '0';
        }
        else if (((c | 0x20U) - 'a') < 6U)
        {
            d = (c | 0x20U) - 'a' + 10U;
        }
        else
        {
            return -1;
        }

        v = (v << 4) | (int32_t)d;
    }

    return v;
}

/* UTF-8 state between blocks: bits 0-1 continuation bytes still due, bits
 * 8-15 and 16-23 the range of the next one. */
#define CJ_UTF8_IDLE (0x80U << 8 | 0xBFU << 16)
#define CJ_UTF8_BAD 0xFFFFFFFFU

#ifndef CJ_UTF8CHK
/* Check bytes p[0..e) as UTF-8, continuing from state st; returns the new
 * state or CJ_UTF8_BAD. */
__attribute__((noinline)) static uint32_t cj_utf8(const uint8_t *p, const uint8_t *e, uint32_t st)
{
    uint32_t need = st & 3U, lo = (st >> 8) & 0xFFU, hi = (st >> 16) & 0xFFU;

    for (; p < e; p++)
    {
        uint32_t c = *p;

        if (need != 0U)
        {
            if ((c < lo) || (c > hi))
            {
                return CJ_UTF8_BAD;
            }

            need--;
            lo = 0x80U;
            hi = 0xBFU;
        }
        else if (c >= 0x80U)
        {
            if ((c < 0xC2U) || (c > 0xF4U))
            {
                return CJ_UTF8_BAD;
            }

            if (c < 0xE0U)
            {
                need = 1U;
            }
            else if (c < 0xF0U)
            {
                need = 2U;
                lo = (c == 0xE0U) ? 0xA0U : 0x80U; /* below U+0800: not the shortest form */
                hi = (c == 0xEDU) ? 0x9FU : 0xBFU; /* U+D800 to U+DFFF: surrogates */
            }
            else
            {
                need = 3U;
                lo = (c == 0xF0U) ? 0x90U : 0x80U; /* below U+10000: not the shortest form */
                hi = (c == 0xF4U) ? 0x8FU : 0xBFU; /* above U+10FFFF */
            }
        }
        else
        {
            /* ASCII */
        }
    }

    return need | (lo << 8) | (hi << 16);
}
#endif

/* The initial value of cj_s1.utf: the byte checker's idle state, or the
 * previous word (none yet) with CJ_UTF8CHK. */
#ifdef CJ_UTF8CHK
#define CJ_UTF8_INIT 0U
#else
#define CJ_UTF8_INIT CJ_UTF8_IDLE
#endif

#ifdef CJ_UTF8CHK
/* The 8 words of the block at blk checked as UTF-8 after prev, the word
 * before the block; returns the block's last word, or CJ_UTF8_BAD (a word
 * of 0xFF bytes is invalid anyway).  Out of line, reloading the words, so
 * that the usual ASCII block does not keep all 8 live. */
__attribute__((noinline)) static uint32_t cj_utf8_block(uintptr_t blk, uint32_t prev)
{
    uint32_t e = 0U;
    unsigned k;

    for (k = 0U; k < 8U; k++)
    {
        uint32_t x = cj_load(blk + 4U * k);

        e |= CJ_UTF8CHK(x, prev);
        prev = x;
    }

    return (e != 0U) ? CJ_UTF8_BAD : prev;
}

/* The same for a block that straddles an end of the buffer. */
__attribute__((noinline)) static uint32_t cj_utf8_block_safe(uintptr_t blk, uintptr_t lo, uintptr_t hi, uint32_t prev)
{
    uint32_t e = 0U;
    unsigned k;

    for (k = 0U; k < 8U; k++)
    {
        uint32_t x = cj_load_safe(blk + 4U * k, lo, hi);

        e |= CJ_UTF8CHK(x, prev);
        prev = x;
    }

    return (e != 0U) ? CJ_UTF8_BAD : prev;
}
#endif

/* Slow-path result: the block's quote bitmap without escaped quotes, its
 * string interior, whether the next block starts escaped, and the position
 * of a \u escape that must be a low surrogate. */
typedef struct {
    uint32_t q;
    uint32_t qx;
    uint32_t esc;
    int32_t pair;
} cj_slow_out;

/* The escape starting at buf[i] ('\\'); pair as in cj_slow_out.  Returns
 * 0 or a CJ_ERROR_*. */
static int cj_escape(const char *buf, int32_t len, int32_t i, int32_t *pair)
{
    int32_t v, w;

    if (i + 1 >= len)
    {
        return CJ_ERROR_PART;
    }

    switch (buf[i + 1])
    {
    case '"':
    case '\\':
    case '/':
    case 'b':
    case 'f':
    case 'n':
    case 'r':
    case 't':
        return 0;

    case 'u':
        if (i + 5 >= len)
        {
            return CJ_ERROR_PART;
        }

        v = cj_hex4(buf, i + 2);

        if (v < 0)
        {
            return CJ_ERROR_INVAL;
        }

        if ((v >= 0xD800) && (v <= 0xDBFF))
        {
            /* A high surrogate: a low one must follow at once. */
            if (i + 11 >= len)
            {
                return CJ_ERROR_PART;
            }

            if ((buf[i + 6] != '\\') || (buf[i + 7] != 'u'))
            {
                return CJ_ERROR_INVAL;
            }

            w = cj_hex4(buf, i + 8);

            if ((w < 0xDC00) || (w > 0xDFFF))
            {
                return CJ_ERROR_INVAL;
            }

            *pair = i + 6;
        }
        else if ((v >= 0xDC00) && (v <= 0xDFFF) && (i != *pair))
        {
            return CJ_ERROR_INVAL; /* a low surrogate on its own */
        }
        else
        {
            /* MISRA 15.7 */
        }

        return 0;

    default:
        return CJ_ERROR_INVAL;
    }
}

/* The slow path of one block (see the top of the file): base is the index
 * of bit 0, instr 0 or ~0 for "starts inside a string", esc 1 if bit 0 is
 * escaped. */
__attribute__((noinline)) static int cj_slow(uintptr_t blk, uintptr_t lo, uintptr_t hi, int32_t base,
                                             uint32_t q, uint32_t sp, uint32_t instr, uint32_t esc,
                                             int32_t pair, const char *buf, int32_t len, cj_slow_out *o)
{
    uint32_t bs = 0U, escaped, escapers = 0U, rest, qx;
    unsigned k;
    int err;

    for (k = 0U; k < 8U; k++)
    {
        bs |= CJ_BACKSLASH(cj_load_safe(blk + 4U * k, lo, hi)) << (4U * k);
    }

    /* Each backslash that is not itself escaped escapes the next char. */
    escaped = esc;
    rest = bs & ~escaped;
    o->esc = 0U;

    while (rest != 0U)
    {
        uint32_t b = CJ_FIRST(rest);

        escapers |= 1U << b;

        if (b == 31U)
        {
            o->esc = 1U;
            rest = 0U;
        }
        else
        {
            escaped |= 1U << (b + 1U);
            rest &= ~(3U << b);
        }
    }

    q &= ~escaped;
    qx = cj_prefix_xor(q) ^ instr;

    /* Raw control chars inside strings. */
    if (((sp & ~bs) & qx) != 0U)
    {
        return CJ_ERROR_INVAL;
    }

    /* Escapes outside strings fail in stage 2 (a backslash there is not
     * whitespace, a scalar or a structural char), so check them all. */
    while (escapers != 0U)
    {
        uint32_t b = CJ_FIRST(escapers);

        escapers &= escapers - 1U;
        err = cj_escape(buf, len, base + (int32_t)b, &pair);

        if (err != 0)
        {
            return err;
        }
    }

    o->q = q;
    o->qx = qx;
    o->pair = pair;
    return 0;
}

/* Classify one word into the block bitmaps. */
#define CJ_WORD(x, k)                                                   \
    do                                                                  \
    {                                                                   \
        uint32_t s_, q_, sp_;                                           \
        acc |= (x);                                                     \
        CJ_CLASSIFY((x), s_, q_, sp_);                                  \
        S |= s_ << (4U * (k));                                          \
        Q |= q_ << (4U * (k));                                          \
        SP |= sp_ << (4U * (k));                                        \
    } while (0)

/* Stage 1 state, carried from one window to the next. */
typedef struct {
    uintptr_t blk;  /* the next block's aligned address */
    uintptr_t lo;   /* the buffer is [lo, hi) */
    uintptr_t hi;
    uint32_t instr; /* 0 or ~0: blk starts inside a string */
    uint32_t esc;   /* 1: blk's first byte is escaped */
    uint32_t utf;   /* UTF-8 state, see cj_utf8(); with CJ_UTF8CHK the previous word */
    int32_t pair;   /* see cj_slow_out */
} cj_s1;

/* Stage 1: classify up to CJ_WINDOW blocks from st->blk (< st->hi) into the
 * bitmaps win[]; returns how many, or a CJ_ERROR_*.  At the end of the input
 * it also rejects a truncated UTF-8 sequence.  Out of line, so both parse
 * functions share one copy, and stage 2's registers are saved once per
 * window rather than kept away from the classification code. */
__attribute__((noinline)) static int cj_stage1(cj_s1 *st, uint32_t *win)
{
    const uintptr_t lo = st->lo, hi = st->hi;
    const char *const buf = (const char *)lo;
    const int32_t len_i = (int32_t)(hi - lo);
    uintptr_t blk = st->blk;
    uint32_t instr = st->instr, esc = st->esc, utf = st->utf;
    int32_t pair = st->pair;
    int wn = 0, err;

    do
    {
        uint32_t S = 0U, Q = 0U, SP = 0U, acc = 0U, qx;

        if ((blk >= lo) && (blk + 32U <= hi))
        {
            uint32_t x0 = cj_load(blk), x1 = cj_load(blk + 4U), x2 = cj_load(blk + 8U), x3 = cj_load(blk + 12U);
            uint32_t x4 = cj_load(blk + 16U), x5 = cj_load(blk + 20U), x6 = cj_load(blk + 24U), x7 = cj_load(blk + 28U);

            CJ_WORD(x0, 0);
            CJ_WORD(x1, 1);
            CJ_WORD(x2, 2);
            CJ_WORD(x3, 3);
            CJ_WORD(x4, 4);
            CJ_WORD(x5, 5);
            CJ_WORD(x6, 6);
            CJ_WORD(x7, 7);
#ifdef CJ_UTF8CHK
            /* Also when the previous word may have ended in a lead byte.
             * Otherwise utf keeps an ASCII word, which is as good as the
             * real previous word: nothing can be pending after it. */
            if (CJ_UNLIKELY(((acc | utf) & 0x80808080U) != 0U))
            {
                utf = cj_utf8_block(blk, utf);

                if (utf == CJ_UTF8_BAD)
                {
                    return CJ_ERROR_INVAL;
                }
            }
#endif
        }
        else
        {
            /* A block that straddles an end of the buffer. */
            uint32_t first = (lo > blk) ? (uint32_t)(lo - blk) : 0U;
            uint32_t last = (hi - blk >= 32U) ? 32U : (uint32_t)(hi - blk);
            unsigned k;

            for (k = 0U; k < 8U; k++)
            {
                uint32_t x = cj_load_safe(blk + 4U * k, lo, hi);

                CJ_WORD(x, k);
            }

#ifdef CJ_UTF8CHK
            /* The bytes outside the buffer read as 0 (ASCII), so a sequence
             * cut off by the end of the input fails here. */
            if (CJ_UNLIKELY(((acc | utf) & 0x80808080U) != 0U))
            {
                utf = cj_utf8_block_safe(blk, lo, hi, utf);

                if (utf == CJ_UTF8_BAD)
                {
                    return CJ_ERROR_INVAL;
                }
            }
#endif
            SP &= ((last == 32U) ? 0xFFFFFFFFU : ((1U << last) - 1U)) & (0xFFFFFFFFU << first);
        }

#ifndef CJ_UTF8CHK
        if (CJ_UNLIKELY(((acc & 0x80808080U) != 0U) || ((utf & 3U) != 0U)))
        {
            uintptr_t from = (blk > lo) ? blk : lo;
            uintptr_t to = (hi - blk >= 32U) ? (blk + 32U) : hi;

            utf = cj_utf8((const uint8_t *)from, (const uint8_t *)to, utf);

            if (utf == CJ_UTF8_BAD)
            {
                return CJ_ERROR_INVAL;
            }
        }
#endif

        qx = cj_prefix_xor(Q) ^ instr;

        if (CJ_UNLIKELY(((SP & qx) | esc) != 0U))
        {
            cj_slow_out o;

            err = cj_slow(blk, lo, hi, (int32_t)(blk - lo), Q, SP, instr, esc, pair, buf, len_i, &o);

            if (err != 0)
            {
                return err;
            }

            Q = o.q;
            qx = o.qx;
            esc = o.esc;
            pair = o.pair;
        }

        instr = (uint32_t)((int32_t)qx >> 31);
        win[wn] = (S & ~qx) | Q;
        wn++;
        blk += 32U;
    } while ((wn < CJ_WINDOW) && (blk < hi));


#ifdef CJ_UTF8CHK
    /* The input ends on a block boundary inside a UTF-8 sequence: the
     * sequence's missing bytes read as 0. */
    if ((blk >= hi) && ((utf & 0x80808080U) != 0U) && (CJ_UTF8CHK(0U, utf) != 0U))
    {
        return CJ_ERROR_INVAL;
    }
#else
    if ((blk >= hi) && ((utf & 3U) != 0U))
    {
        return CJ_ERROR_INVAL; /* the input ends inside a UTF-8 sequence */
    }
#endif

    st->blk = blk;
    st->instr = instr;
    st->esc = esc;
    st->utf = utf;
    st->pair = pair;
    return wn;
}

/* Next T bit into p (len when the input is used up): when the current
 * block's bits are used up, the next block's bitmap of the window, and a
 * refill (stage 1) only when the window is used up.  The refill path
 * spills stage 2's registers, so it must not run once per block. */
#define CJ_NEXT(p, label)                                               \
    if (CJ_UNLIKELY(bits == 0U))                                        \
    {                                                                   \
        do                                                              \
        {                                                               \
            if (wk == wn)                                               \
            {                                                           \
                resume = &&label;                                       \
                goto refill;                                            \
            }                                                           \
            bits = win[wk];                                             \
            base = wbase + (int32_t)(32U * wk);                         \
            wk++;                                                       \
        } while (bits == 0U);                                           \
    }                                                                   \
label:                                                                  \
    CJ_TAKE(p)

#ifdef CJ_HAVE_CTZ
/* bits keeps the block's positions; base is the block's index. */
#define CJ_TAKE(p)                                                      \
    (p) = base + (int32_t)CJ_FIRST(bits);                               \
    bits &= bits - 1U;
#else
/* Without ctz, bits is shifted past each taken position, so the next one
 * is usually in its low nibble, where CJ_FIRST looks first. */
#define CJ_TAKE(p)                                                      \
    {                                                                   \
        uint32_t d_ = CJ_FIRST(bits);                                   \
        (p) = base + (int32_t)d_;                                       \
        bits = (bits >> d_) >> 1;                                       \
        base = (p) + 1;                                                 \
    }
#endif

/* A token: written at tp when CJ_WANT (set by the includer of
 * custom_json_parse.h), else only counted. */
#define CJ_EMIT(type_, start_, end_, size_)                             \
    do                                                                  \
    {                                                                   \
        if (CJ_WANT)                                                    \
        {                                                               \
            if (CJ_UNLIKELY(tp == tend))                                \
            {                                                           \
                err = CJ_ERROR_NOMEM;                                   \
                goto fail;                                              \
            }                                                           \
            tp->type = (type_);                                         \
            tp->start = (start_);                                       \
            tp->end = (end_);                                           \
            tp->size = (size_);                                         \
            tp++;                                                       \
        }                                                               \
        else                                                            \
        {                                                               \
            ntok++;                                                     \
        }                                                               \
    } while (0)

#define CJ_PARSE_FN cj_parse_tokens
#define CJ_WANT 1
#include "custom_json_parse.h"
#undef CJ_PARSE_FN
#undef CJ_WANT

#define CJ_PARSE_FN cj_parse_count
#define CJ_WANT 0
#include "custom_json_parse.h"
#undef CJ_PARSE_FN
#undef CJ_WANT

int cj_parse(const char *buf, size_t len, cj_token *tokens, unsigned int num_tokens)
{
    if (tokens == NULL)
    {
        return CJ_ERROR_NOMEM;
    }

    return cj_parse_tokens(buf, len, tokens, num_tokens);
}

int cj_validate(const char *buf, size_t len)
{
    return cj_parse_count(buf, len, NULL, 0U);
}
