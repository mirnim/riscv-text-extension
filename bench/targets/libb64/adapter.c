#include <string.h>
#include "bench.h"
#include <b64/cencode.h>
#include <b64/cdecode.h>

static char enc[(PAYLOAD_LEN + 2) / 3 * 4 + 1];
static char dec[PAYLOAD_LEN + 3];
static size_t dec_len;

/* encode + decode round trip; cycles.py's per-function breakdown splits the two */
int bench_run(const char *buf, size_t len){
    base64_encodestate es;
    base64_decodestate ds;
    base64_init_encodestate(&es);
    size_t enc_len = base64_encode_block(buf, len, enc, &es);
    enc_len += base64_encode_blockend(enc + enc_len, &es);
    base64_init_decodestate(&ds);
    dec_len = base64_decode_block(enc, enc_len, dec, &ds);
    return dec_len == len;
}

int bench_check(void){ return dec_len == PAYLOAD_LEN && memcmp(dec, payload, PAYLOAD_LEN) == 0; }
