/* Self-test of the riscv_cpu core's custom instructions (TCOR, TCORL, UTF8SEQ) and Zbb
 * ctz on real hardware: each result is compared with a C model of alu.sv on random and edge-case
 * operands, alone and when the next instruction (or the one after) uses it, which goes through
 * the core's forwarding paths. Mismatches are printed over the UART as
 *     MISMATCH <op> x=<hex> y=<hex> hw=<hex> model=<hex>
 * (the first 8 per op), then one line
 *     RESULT selftest insn all pass=<0|1> cycles=<mismatches> iters=<cases per op>
 * Build: tools/build_selftest.sh   Run: python3 tools/fpga_load.py --port COM6 load build/core/insn_selftest.bin
 */
#include <stdint.h>

#ifndef N
#define N 20000
#endif

#define IO_UART_DATA   (*(volatile uint32_t *)0x10000000u)
#define IO_UART_STATUS (*(volatile uint32_t *)0x10000004u)

static void put_char(char c) { while (IO_UART_STATUS & 1u) {} IO_UART_DATA = (uint8_t)c; }
static void put_string(const char *s) { while (*s) put_char(*s++); }
static void put_hex(uint32_t v) { for (int i = 28; i >= 0; i -= 4) put_char("0123456789abcdef"[(v >> i) & 15]); }
static void put_uint(uint32_t v) {
    char d[10]; int n = 0;
    do { d[n++] = (char)('0' + v % 10u); v /= 10u; } while (v);
    while (n) put_char(d[--n]);
}

/* ---- the instructions ---- */
#define OP(name, f3) \
    static inline uint32_t hw_##name(uint32_t x, uint32_t y) { \
        uint32_t r; __asm__ volatile(".insn r 0x0B, " #f3 ", 0, %0, %1, %2" : "=r"(r) : "r"(x), "r"(y)); return r; }
OP(tcor, 0)
OP(tcorl, 1)
OP(utf8seq, 2)
static inline uint32_t hw_ctz(uint32_t x, uint32_t y) {
    uint32_t r; (void)y;
    __asm__ volatile(".option push\n.option arch, +zbb\nctz %0, %1\n.option pop" : "=r"(r) : "r"(x));
    return r;
}
/* result used by the very next instruction (EX->EX forwarding), then one later (MEM->EX) */
#define FWD(name, f3) \
    static inline uint32_t fwd_##name(uint32_t x, uint32_t y) { \
        uint32_t r, a, b; \
        __asm__ volatile(".insn r 0x0B, " #f3 ", 0, %0, %3, %4\n" \
                         "xor %1, %0, %3\n" \
                         "add %2, %0, %4\n" \
                         "xor %1, %1, %2\n" \
                         : "=&r"(r), "=&r"(a), "=&r"(b) : "r"(x), "r"(y)); \
        return a; }
FWD(tcor, 0)
FWD(tcorl, 1)
FWD(utf8seq, 2)

/* ---- C models of alu.sv ---- */
static uint32_t m_tcor(uint32_t x, uint32_t p) {
    uint32_t r = 0, lo = p & 255, hi = (p >> 8) & 255, c0 = (p >> 16) & 255, c1 = p >> 24;
    for (int i = 0; i < 4; i++) {
        uint32_t c = (x >> (8 * i)) & 255;
        int in = lo > hi ? (c >= lo || c <= hi) : (c >= lo && c <= hi);
        if (in || c == c0 || c == c1) r |= 1u << i;
    }
    return r;
}
static uint32_t m_tcorl(uint32_t x, uint32_t p) {
    uint32_t m = m_tcor(x, p), r = 0;
    for (int i = 0; i < 4; i++) if (m & (1u << i)) r |= 255u << (8 * i);
    return r;
}
static uint32_t m_utf8seq(uint32_t cur, uint32_t prev) {
    uint8_t b[7]; uint32_t r = 0;
    for (int k = 0; k < 3; k++) b[k] = (uint8_t)(prev >> (8 * (k + 1)));
    for (int k = 0; k < 4; k++) b[k + 3] = (uint8_t)(cur >> (8 * k));
    for (int k = 3; k < 7; k++) {
        int cont = (b[k] >> 6) == 2;
        int exp = (b[k - 1] >> 6) == 3 || (b[k - 2] >> 5) == 7 || (b[k - 3] >> 4) == 15;
        if ((cont != exp) || (b[k - 1] == 0xE0 && (b[k] >> 5) != 5) || (b[k - 1] == 0xED && (b[k] >> 5) != 4) ||
            (b[k - 1] == 0xF0 && (b[k] >> 4) == 8) || (b[k - 1] == 0xF4 && (b[k] >> 4) != 8))
            r |= 1u << (k - 3);
    }
    return r;
}
static uint32_t m_ctz(uint32_t x, uint32_t y) {
    (void)y;
    if (!x) return 32;
    uint32_t n = 0;
    while (!(x & 1)) { x >>= 1; n++; }
    return n;
}
static uint32_t m_fwd(uint32_t r, uint32_t x, uint32_t y) { return (r ^ x) ^ (r + y); }

/* ---- operands: random bytes, biased towards the edges the parsers care about ---- */
static uint32_t rng = 0x12345678u;
static uint32_t rnd(void) { rng ^= rng << 13; rng ^= rng >> 17; rng ^= rng << 5; return rng; }
static const uint8_t edge[] = {0x00, 0x09, 0x0A, 0x0D, 0x1F, 0x20, 0x21, 0x22, 0x2C, 0x2D, 0x30, 0x39, 0x3A,
                               0x41, 0x5A, 0x5B, 0x5C, 0x5D, 0x61, 0x7A, 0x7B, 0x7D, 0x7E, 0x7F, 0x80, 0x8F,
                               0x90, 0x9F, 0xA0, 0xBF, 0xC0, 0xC1, 0xC2, 0xDF, 0xE0, 0xED, 0xEF, 0xF0, 0xF4,
                               0xF5, 0xFF};
static uint32_t operand(void) {
    uint32_t w = 0;
    for (int i = 0; i < 4; i++) {
        uint32_t r = rnd();
        uint32_t b = (r & 3) ? edge[(r >> 8) % sizeof edge] : (r >> 16) & 255;
        w |= b << (8 * i);
    }
    return w;
}

static uint32_t total_bad;
static void report(const char *op, unsigned *count, uint32_t x, uint32_t y, uint32_t hw, uint32_t model) {
    total_bad++;
    if ((*count)++ >= 8) return;
    put_string("MISMATCH "); put_string(op);
    put_string(" x="); put_hex(x); put_string(" y="); put_hex(y);
    put_string(" hw="); put_hex(hw); put_string(" model="); put_hex(model); put_char('\n');
}

#define CHECK(name, xexpr)                                                                         \
    do {                                                                                           \
        unsigned bad = 0;                                                                          \
        for (int i = 0; i < N; i++) {                                                              \
            uint32_t x = (xexpr), y = operand();                                                   \
            uint32_t want = m_##name(x, y), got = hw_##name(x, y);                                 \
            if (got != want) report(#name, &bad, x, y, got, want);                                 \
        }                                                                                          \
    } while (0)
#define CHECKF(name)                                                                               \
    do {                                                                                           \
        unsigned bad = 0;                                                                          \
        for (int i = 0; i < N; i++) {                                                              \
            uint32_t x = operand(), y = operand();                                                 \
            uint32_t want = m_fwd(m_##name(x, y), x, y), got = fwd_##name(x, y);                  \
            if (got != want) report(#name "+fwd", &bad, x, y, got, want);                          \
        }                                                                                          \
    } while (0)

int main(void) {
    CHECK(tcor, operand());
    CHECK(tcorl, operand());
    CHECK(utf8seq, operand());
    CHECK(ctz, (operand() & operand()) << (rnd() & 15));
    CHECKF(tcor);
    CHECKF(tcorl);
    CHECKF(utf8seq);
    put_string("RESULT selftest insn all pass=");
    put_char(total_bad ? '0' : '1');
    put_string(" cycles="); put_uint(total_bad);
    put_string(" iters="); put_uint(N);
    put_char('\n');
    return total_bad ? 1 : 0;
}
