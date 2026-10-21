/* Shared benchmark harness: runs the target's bench_run() ITERS times between the
 * bench_begin/bench_end markers that tools/cycles.py counts between. */
#include <stdint.h>
#include <stddef.h>
#define PAYLOAD_DEFINE
#include "bench.h"
#ifndef ITERS
#define ITERS 5
#endif

__attribute__((noinline,used)) void bench_begin(void){ __asm__ volatile("nop"); }
__attribute__((noinline,used)) void bench_end(void)  { __asm__ volatile("nop"); }

__attribute__((weak)) int bench_check(void){ return 1; }

int main(void){
    int bad = 0;
    bench_begin();
    for (int i = 0; i < ITERS; i++) bad += !bench_run(payload, PAYLOAD_LEN);
    bench_end();
    bad += !bench_check();
    return bad ? 1 : 0;
}
