#include "bench.h"
#include "core_json.h"

int bench_run(const char *buf, size_t len){ return JSON_Validate(buf, len) == JSONSuccess; }
