/* custom_json on plain RV32IM, byte at a time: the same engine as the other
 * variants, with each byte of a word classified through a lookup table, as
 * straightforward scalar code would.  The baseline for custom_json_simd.c's
 * SWAR, custom_json_b.c's Zbb and custom_json_insn.c's custom instructions.
 * The next set bit is found without ctz. */
#include <stdint.h>

/* Per byte: bit 0 structural candidate, bit 4 '"', bit 8 control char or
 * '\\' (the CJ_CLASSIFY classes, see custom_json_impl.h).  Structural
 * candidates are the bytes that become '{' '|' '}' with bit 5 set ('[' '\\'
 * ']' '{' '|' '}'), ':' and ',', as in custom_json_simd.c. */
#define CJ_S 0x001U
#define CJ_Q 0x010U
#define CJ_SP 0x100U

static const uint16_t cj_class[256] = {
    [0x00 ... 0x1F] = CJ_SP,
    ['"'] = CJ_Q,
    [','] = CJ_S,
    [':'] = CJ_S,
    ['['] = CJ_S,
    ['\\'] = CJ_S | CJ_SP,
    [']'] = CJ_S,
    ['{'] = CJ_S,
    ['|'] = CJ_S,
    ['}'] = CJ_S,
};

/* The 4 lanes' classes side by side: bit i of each nibble is lane i. */
static inline uint32_t cj_classes(uint32_t x)
{
    return (uint32_t)cj_class[x & 0xFFU] | ((uint32_t)cj_class[(x >> 8) & 0xFFU] << 1) |
           ((uint32_t)cj_class[(x >> 16) & 0xFFU] << 2) | ((uint32_t)cj_class[x >> 24] << 3);
}

#define CJ_CLASSIFY(x, s, q, sp)              \
    do                                        \
    {                                         \
        uint32_t c_ = cj_classes(x);          \
        (s) = c_ & 0xFU;                      \
        (q) = (c_ >> 4) & 0xFU;               \
        (sp) = (c_ >> 8) & 0xFU;              \
    } while (0)

/* Lanes of x that are '\\'. */
static inline uint32_t cj_backslash(uint32_t x)
{
    uint32_t m = 0U;
    unsigned i;

    for (i = 0U; i < 4U; i++)
    {
        if (((x >> (8U * i)) & 0xFFU) == (uint32_t)'\\')
        {
            m |= 1U << i;
        }
    }

    return m;
}

#define CJ_BACKSLASH(x) cj_backslash(x)

/* Index of the lowest set bit, m != 0, one bit at a time. */
static inline uint32_t cj_first(uint32_t m)
{
    uint32_t d = 0U;

    while ((m & 1U) == 0U)
    {
        m >>= 1;
        d++;
    }

    return d;
}

#define CJ_FIRST(m) cj_first(m)

#include "custom_json_impl.h"
