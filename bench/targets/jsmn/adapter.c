#include "bench.h"
#define JSMN_HEADER
#include "jsmn.h"

static jsmntok_t toks[512];

int bench_run(const char *buf, size_t len){
    jsmn_parser p; jsmn_init(&p);
    return jsmn_parse(&p, buf, len, toks, 512) > 0;
}
