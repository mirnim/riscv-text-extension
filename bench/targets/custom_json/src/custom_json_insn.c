/* custom_json with the riscv_cpu core's custom instructions (custom-0
 * opcode 0x0B, funct7 0, see bench/README.md): each word is classified with
 * three TCORs, whose 4-bit lane masks pack straight into the block bitmaps,
 * and blocks with bytes >= 0x80 are checked with UTF8SEQ plus a TCOR.
 * Zbb ctz finds the next set bit (standard encoding, via inline asm since
 * -march stays rv32im); build with -DINSN_NO_ZBB for a core without it, or
 * -DCJ_NO_UTF8SEQ to use the byte-at-a-time UTF-8 checker instead. */
#include <stdint.h>

/* TCOR (funct3 0): bit i set if lane i of x is in the range pat[7:0] (lo)
 * .. pat[15:8] (hi), which wraps past 0xFF when lo > hi, or equals pat[23:16]
 * or pat[31:24]. */
static inline uint32_t cj_tcor(uint32_t x, uint32_t pat)
{
    uint32_t r;

    __asm__ (".insn r 0x0B, 0, 0, %0, %1, %2" : "=r" (r) : "r" (x), "r" (pat));
    return r;
}

/* Structural chars: with bit 5 set, '[' and ']' become '{' and '}'; the
 * range 0x7B-0x7D also takes '|' and '\\', and ':' and ',' also match 0x1A
 * and 0x0C, all of which stage 2 rejects outside strings.  Control chars
 * and '\\' need a second look inside strings. */
#define CJ_CLASSIFY(x, s, q, sp)                                                \
    do                                                                          \
    {                                                                           \
        (s) = cj_tcor((x) | 0x20202020U, CJ_PAT(0x7B, 0x7D, ':', ','));         \
        (q) = cj_tcor((x), CJ_PAT('"', '"', '"', '"'));                         \
        (sp) = cj_tcor((x), CJ_PAT(0x00, 0x1F, '\\', '\\'));                    \
    } while (0)

#define CJ_BACKSLASH(x) cj_tcor((x), CJ_PAT('\\', '\\', '\\', '\\'))

#ifndef CJ_NO_UTF8SEQ
/* UTF8SEQ (funct3 3): bit i set if byte i of cur breaks a UTF-8 multi-byte
 * sequence given the 3 bytes before it, which come from the top of prev:
 * a continuation byte where none is expected or the reverse, or the byte
 * after E0 / ED / F0 / F4 out of its range.  It does not check single bytes
 * that are never valid (C0, C1, F5-FF); the TCOR in CJ_UTF8CHK does. */
static inline uint32_t cj_utf8seq(uint32_t cur, uint32_t prev)
{
    uint32_t r;

    __asm__ (".insn r 0x0B, 3, 0, %0, %1, %2" : "=r" (r) : "r" (cur), "r" (prev));
    return r;
}

#define CJ_UTF8CHK(cur, prev) \
    (cj_utf8seq((cur), (prev)) | cj_tcor((cur), CJ_PAT(0xF5, 0xFF, 0xC0, 0xC1)))
#endif

static inline uint32_t cj_first(uint32_t m)
{
#ifndef INSN_NO_ZBB
    uint32_t r;

    __asm__ (".option push\n.option arch, +zbb\nctz %0, %1\n.option pop" : "=r" (r) : "r" (m));
    return r;
#else
    /* No ctz: the low nibble first (the bitmap is shifted past each taken
     * bit, see CJ_TAKE), else narrow down to the nibble; two bits per
     * nibble value in one constant. */
    uint32_t d = 0U;

    if ((m & 0xFU) != 0U)
    {
        return (0x12131210U >> ((m & 0xFU) << 1)) & 3U;
    }

    if ((m & 0xFFFFU) == 0U)
    {
        m >>= 16;
        d = 16U;
    }

    if ((m & 0xFFU) == 0U)
    {
        m >>= 8;
        d += 8U;
    }

    if ((m & 0xFU) == 0U)
    {
        m >>= 4;
        d += 4U;
    }

    return d + ((0x12131210U >> ((m & 0xFU) << 1)) & 3U);
#endif
}

#define CJ_FIRST(m) cj_first(m)
#ifndef INSN_NO_ZBB
#define CJ_HAVE_CTZ
#endif

#include "custom_json_impl.h"
