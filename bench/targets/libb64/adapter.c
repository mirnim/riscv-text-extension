#include <string.h>
#include "bench.h"
#include <b64/cdecode.h>

static char dec[PAYLOAD_RAW_LEN + 3];
static size_t dec_len;

/* decode the embedded base64 text (payload_raw's encoding, built by gen_payload.py) */
int bench_run(const char *buf, size_t len){
    base64_decodestate ds;
    base64_init_decodestate(&ds);
    dec_len = base64_decode_block(buf, len, dec, &ds);
    return dec_len == PAYLOAD_RAW_LEN;
}

int bench_check(void){ return dec_len == PAYLOAD_RAW_LEN && memcmp(dec, payload_raw, PAYLOAD_RAW_LEN) == 0; }
