/* custom_json with Zba/Zbb/Zbs and no custom instructions: custom_json_rv32i.c's
 * SWAR classification (gcc picks andn/orn where they fit), and the next set
 * bit found with ctz, as custom_json_insn.c does.  The baseline for what the
 * core's TCOR adds over the standard B extension. */
#include <stdint.h>

#define CJ_HIGHS 0x80808080U
#define CJ_SPLAT(c) (0x01010101U * (uint32_t)(uint8_t)(c))

/* 0x80 in each lane of y (bytes < 0x80) equal to c, excluding the lanes
 * flagged in h (the bytes >= 0x80).  A lane of y ^ c is 0-0x7F, so adding
 * 0x7F sets bit 7 exactly when it is not 0, and never carries. */
static inline uint32_t cj_eq(uint32_t y, uint32_t h, uint32_t c)
{
    return ~(((y ^ c) + 0x7F7F7F7FU) | h) & CJ_HIGHS;
}

/* 0x80 per lane -> bit per lane. */
static inline uint32_t cj_fold(uint32_t m)
{
    uint32_t t = m >> 7;

    t |= t >> 7;
    t |= t >> 14;
    return t & 0xFU;
}

/* The same classes as custom_json_insn.c's TCORs; ':' and ',' are exact
 * here, the '{' '|' '}' range (after setting bit 5) is the same. */
#define CJ_CLASSIFY(x, s, q, sp)                                                         \
    do                                                                                   \
    {                                                                                    \
        uint32_t h_ = (x) & CJ_HIGHS, y_ = (x) & ~CJ_HIGHS, u_ = y_ | 0x20202020U;       \
        uint32_t br_ = (u_ + CJ_SPLAT(0x80 - 0x7B)) & ~(u_ + CJ_SPLAT(0x80 - 0x7E));     \
        uint32_t s80_ = (br_ & ~h_ & CJ_HIGHS) | cj_eq(y_, h_, CJ_SPLAT(':')) |          \
                        cj_eq(y_, h_, CJ_SPLAT(','));                                    \
        uint32_t ctl_ = ~((y_ + CJ_SPLAT(0x80 - 0x20)) | h_) & CJ_HIGHS;                 \
        (s) = cj_fold(s80_);                                                             \
        (q) = cj_fold(cj_eq(y_, h_, CJ_SPLAT('"')));                                     \
        (sp) = cj_fold(ctl_ | cj_eq(y_, h_, CJ_SPLAT('\\')));                            \
    } while (0)

static inline uint32_t cj_backslash(uint32_t x)
{
    return cj_fold(cj_eq(x & ~CJ_HIGHS, x & CJ_HIGHS, CJ_SPLAT('\\')));
}

#define CJ_BACKSLASH(x) cj_backslash(x)

/* Index of the lowest set bit, m != 0: Zbb ctz. */
#define CJ_FIRST(m) ((uint32_t)__builtin_ctz(m))
#define CJ_HAVE_CTZ 1

#include "custom_json_impl.h"
