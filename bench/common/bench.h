/* Interface between common/harness.c and a target's adapter.c. */
#ifndef BENCH_H
#define BENCH_H
#include <stddef.h>
#include "payload.h"   /* generated: PAYLOAD_LEN and payload[] */

/* Timed: process buf once, return 1 on success. Called ITERS times. */
int bench_run(const char *buf, size_t len);

/* Optional, untimed: verify the result after the last run, return 1 if correct.
 * The harness provides a weak default that returns 1. */
int bench_check(void);

#endif
