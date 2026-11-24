/* Shared benchmark harness: runs the target's bench_run() ITERS times between the
 * bench_begin/bench_end markers that tools/cycles.py counts between.
 *
 * With -DBENCH_CORE (build.sh RUNNER=core) it also uses the core's I/O registers:
 * the measure pin is high while the ITERS loop runs (the ESP32 averages power over
 * that window), the cycle counter times the loop, and afterwards one line goes out
 * over the UART:
 *     RESULT <target> <variant> <payload> pass=<0|1> cycles=<n> iters=<n>
 * The pin write and counter reads sit outside bench_begin/bench_end, so the cycle
 * counts measured between the markers are unchanged. */
#include <stdint.h>
#include <stddef.h>
#define PAYLOAD_DEFINE
#include "bench.h"
#ifndef ITERS
#define ITERS 5
#endif
#ifndef BENCH_NAME
#define BENCH_NAME "unnamed"
#endif

__attribute__((noinline,used)) void bench_begin(void){ __asm__ volatile("nop"); }
__attribute__((noinline,used)) void bench_end(void)  { __asm__ volatile("nop"); }

__attribute__((weak)) int bench_check(void){ return 1; }

#ifdef BENCH_CORE
#define IO_UART_DATA   (*(volatile uint32_t *)0x10000000u)
#define IO_UART_STATUS (*(volatile uint32_t *)0x10000004u)   /* bit 0: transmitter busy */
#define IO_CYCLES      (*(volatile uint32_t *)0x10000008u)
#define IO_MEASURE     (*(volatile uint32_t *)0x1000000Cu)

static void put_char(char c){
    while (IO_UART_STATUS & 1u) {}
    IO_UART_DATA = (uint8_t)c;
}

static void put_string(const char *s){ while (*s) put_char(*s++); }

static void put_uint(uint32_t v){
    char digits[10];
    int n = 0;
    do { digits[n++] = (char)('0' + v % 10u); v /= 10u; } while (v);
    while (n) put_char(digits[--n]);
}
#endif

int main(void){
    int bad = 0;
#ifdef BENCH_CORE
    IO_MEASURE = 1;
    uint32_t start = IO_CYCLES;
#endif
    bench_begin();
    for (int i = 0; i < ITERS; i++) bad += !bench_run(payload, PAYLOAD_LEN);
    bench_end();
#ifdef BENCH_CORE
    uint32_t cycles = IO_CYCLES - start;
    IO_MEASURE = 0;
#endif
    bad += !bench_check();
#ifdef BENCH_CORE
    put_string("RESULT " BENCH_NAME " pass=");
    put_char(bad ? '0' : '1');
    put_string(" cycles=");
    put_uint(cycles);
    put_string(" iters=");
    put_uint(ITERS);
    put_char('\n');
#endif
    return bad ? 1 : 0;
}
