/* custom_json: a two-stage JSON validator and tokenizer for small RV32 cores.
 *
 * Stage 1 classifies the input 32 bytes at a time into bitmaps (structural
 * chars outside strings, and quotes), checks string contents (control chars,
 * escapes, UTF-8) a block at a time, and stage 2 walks the set bits with a
 * small state machine.  See src/custom_json_impl.h.
 *
 * Validation follows RFC 8259 with coreJSON's choices: any value may be the
 * whole document, nesting is limited to CJ_MAX_DEPTH (default 32) levels,
 * \u escapes must pair surrogates, strings must be valid UTF-8 (shortest
 * form, no surrogates, at most U+10FFFF).  Nothing outside [buf, buf + len)
 * is read.
 *
 * Tokens have jsmn's layout and meaning (jsmntok_t without parent links):
 * objects and arrays span their brackets, strings their contents without
 * the quotes, primitives (numbers, true, false, null) their chars; an
 * object's size is its number of keys, a key's size is 1, an array's size is
 * its number of elements.
 */
#ifndef CUSTOM_JSON_H
#define CUSTOM_JSON_H

#include <stddef.h>

typedef enum {
    CJ_UNDEFINED = 0,
    CJ_OBJECT = 1,
    CJ_ARRAY = 2,
    CJ_STRING = 4,
    CJ_PRIMITIVE = 8
} cj_type;

enum {
    CJ_ERROR_NOMEM = -1, /* more tokens than num_tokens */
    CJ_ERROR_INVAL = -2, /* not valid JSON */
    CJ_ERROR_PART = -3,  /* valid so far, but the input ends too early */
    CJ_ERROR_DEPTH = -4  /* nested deeper than CJ_MAX_DEPTH */
};

typedef struct {
    cj_type type;
    int start;
    int end;
    int size;
} cj_token;

/* Validate buf[0..len) and write its tokens to tokens[0..num_tokens).
 * Returns the number of tokens, or a CJ_ERROR_*.  len must be below
 * 2^31 - 16. */
int cj_parse(const char *buf, size_t len, cj_token *tokens, unsigned int num_tokens);

/* Validate buf[0..len) only (like coreJSON's JSON_Validate); returns the
 * number of tokens cj_parse() would write, or a CJ_ERROR_* other than
 * CJ_ERROR_NOMEM.  A separate function, so that a program using only one
 * of the two links only that one. */
int cj_validate(const char *buf, size_t len);

#endif
