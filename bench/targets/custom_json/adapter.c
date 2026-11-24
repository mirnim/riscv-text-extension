#include "bench.h"
#include "custom_json.h"

/* -DCJ_BENCH_VALIDATE: validate and count only, like coreJSON's
 * JSON_Validate; otherwise also write the tokens, like jsmn (same 512-token
 * array; CJ_BENCH_TOKENS=176 fits the riscv_cpu core's 16 KB data memory
 * and every payload here). */
#ifndef CJ_BENCH_TOKENS
#define CJ_BENCH_TOKENS 512
#endif

#ifdef CJ_BENCH_VALIDATE
int bench_run(const char *buf, size_t len){ return cj_validate(buf, len) > 0; }
#else
static cj_token toks[CJ_BENCH_TOKENS];

int bench_run(const char *buf, size_t len){ return cj_parse(buf, len, toks, CJ_BENCH_TOKENS) > 0; }
#endif
