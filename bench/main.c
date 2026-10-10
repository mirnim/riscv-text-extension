#include <stdint.h>
#include <stddef.h>
#include "payload.h"
#ifndef ITERS
#define ITERS 5
#endif

__attribute__((noinline,used)) void bench_begin(void){ __asm__ volatile("nop"); }
__attribute__((noinline,used)) void bench_end(void)  { __asm__ volatile("nop"); }

#if defined(USE_JSMN)
  #define JSMN_STATIC
  #include "jsmn.h"
  static jsmntok_t toks[512];
  __attribute__((noinline)) __attribute__((noinline)) static int parse_once(void){
      jsmn_parser p; jsmn_init(&p);
      return jsmn_parse(&p, json, JSON_LEN, toks, 512) > 0;
  }
#elif defined(USE_COREJSON)
  #include "core_json.h"
  __attribute__((noinline)) __attribute__((noinline)) static int parse_once(void){ return JSON_Validate(json, JSON_LEN) == JSONSuccess; }
#elif defined(USE_CJSON)
  #include "cJSON.h"
  static char heap[256*1024]; static size_t off;
  static void *bump(size_t n){ void *p = &heap[off]; off += (n+7)&~7u; return p; }
  static void nofree(void *p){ (void)p; }
  __attribute__((noinline)) __attribute__((noinline)) static int parse_once(void){
      off = 0;
      cJSON *r = cJSON_ParseWithLength(json, JSON_LEN);
      int ok = r != NULL;
      cJSON_Delete(r);
      return ok;
  }
#endif

int main(void){
#ifdef USE_CJSON
    cJSON_Hooks h = { bump, nofree };
    cJSON_InitHooks(&h);
#endif
    int bad = 0;
    bench_begin();
    for (int i = 0; i < ITERS; i++) bad += !parse_once();
    bench_end();
    return bad ? 1 : 0;
}