/*
 * MIT License
 *
 * Copyright (c) 2010 Serge Zaitsev
 *
 * Permission is hereby granted, free of charge, to any person obtaining a copy
 * of this software and associated documentation files (the "Software"), to deal
 * in the Software without restriction, including without limitation the rights
 * to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
 * copies of the Software, and to permit persons to whom the Software is
 * furnished to do so, subject to the following conditions:
 *
 * The above copyright notice and this permission notice shall be included in
 * all copies or substantial portions of the Software.
 *
 * THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 * IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
 * FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
 * AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
 * LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
 * OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
 * SOFTWARE.
 */
#ifndef JSMN_H
#define JSMN_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

#ifdef JSMN_STATIC
#define JSMN_API static
#else
#define JSMN_API extern
#endif

/**
 * JSON type identifier. Basic types are:
 * 	o Object
 * 	o Array
 * 	o String
 * 	o Other primitive: number, boolean (true/false) or null
 */
typedef enum {
  JSMN_UNDEFINED = 0,
  JSMN_OBJECT = 1 << 0,
  JSMN_ARRAY = 1 << 1,
  JSMN_STRING = 1 << 2,
  JSMN_PRIMITIVE = 1 << 3
} jsmntype_t;

enum jsmnerr {
  /* Not enough tokens were provided */
  JSMN_ERROR_NOMEM = -1,
  /* Invalid character inside JSON string */
  JSMN_ERROR_INVAL = -2,
  /* The string is not a full JSON packet, more bytes expected */
  JSMN_ERROR_PART = -3
};

/**
 * JSON token description.
 * type		type (object, array, string etc.)
 * start	start position in JSON data string
 * end		end position in JSON data string
 */
typedef struct jsmntok {
  jsmntype_t type;
  int start;
  int end;
  int size;
#ifdef JSMN_PARENT_LINKS
  int parent;
#endif
} jsmntok_t;

/**
 * JSON parser. Contains an array of token blocks available. Also stores
 * the string being parsed now and current position in that string.
 */
typedef struct jsmn_parser {
  unsigned int pos;     /* offset in the JSON string */
  unsigned int toknext; /* next token to allocate */
  int toksuper;         /* superior token node, e.g. parent object or array */
} jsmn_parser;

/**
 * Create JSON parser over an array of tokens
 */
JSMN_API void jsmn_init(jsmn_parser *parser);

/**
 * Run JSON parser. It parses a JSON data string into and array of tokens, each
 * describing
 * a single JSON object.
 */
JSMN_API int jsmn_parse(jsmn_parser *parser, const char *js, const size_t len,
                        jsmntok_t *tokens, const unsigned int num_tokens);

#ifndef JSMN_HEADER
#include <stdint.h>

/*
 * SWAR ("SIMD within a register") helpers: classify 4 chars per 32-bit word
 * with RV32IM + Zbb ALU ops.  Lanes are little-endian (RISC-V): lane 0 is the
 * lowest address.  A mask has 0x80 set in each lane where its condition holds.
 *
 * "First-exact" masks may also flag lanes ABOVE the first real hit (a borrow
 * or carry out of a hit lane leaks into the next one), but never a lane below
 * it, so the lowest flagged lane is always the first real hit.
 *
 * Words are only loaded from 4-byte-aligned addresses.  The aligned word that
 * holds js[pos] can reach up to 3 bytes before js[0] or past js[len - 1];
 * those lanes are ignored.  An aligned word never crosses a page or PMP
 * boundary, so these reads cannot fault.
 */
#define JSMN_ONES 0x01010101U
#define JSMN_HIGHS 0x80808080U
#define JSMN_SPLAT(c) (JSMN_ONES * (uint32_t)(unsigned char)(c))

/* p must be word aligned; saying so lets gcc emit one lw. */
static inline uint32_t jsmn_load_word(const char *p) {
  uint32_t w;
  __builtin_memcpy(&w, __builtin_assume_aligned(p, 4), 4);
  return w;
}

/* Index of the lowest non-zero lane; m must be non-zero.  Zbb: ctz. */
static inline unsigned int jsmn_first_byte(uint32_t m) {
  return (unsigned int)__builtin_ctz(m) >> 3;
}

/* Zbb orc.b: 0xFF in each non-zero lane, 0x00 in each zero lane.  GCC 13 has
 * no builtin for it; the C fallback lets the file build for other hosts. */
static inline uint32_t jsmn_orc_b(uint32_t x) {
#if defined(__riscv_zbb)
  uint32_t r;
  __asm__("orc.b %0, %1" : "=r"(r) : "r"(x));
  return r;
#else
  uint32_t t = (x & 0x7F7F7F7FU) + 0x7F7F7F7FU;
  t = (t | x) & JSMN_HIGHS; /* 0x80 in each non-zero lane */
  return (t << 1) - (t >> 7);
#endif
}

/* Exact: 0xFF in each lane that is '"', '\\' or '\0'. */
static inline uint32_t jsmn_string_stop_mask(uint32_t x) {
  return ~(jsmn_orc_b(x ^ JSMN_SPLAT('"')) & jsmn_orc_b(x ^ JSMN_SPLAT('\\')) &
           jsmn_orc_b(x));
}

/* Index of the first '"', '\\' or '\0' in js[pos..len), or len.  The first
 * word is the aligned one holding js[pos], shifted down so that lane 0 is
 * js[pos]; the zero lanes shifted in on top are cut off before the search. */
static inline unsigned int jsmn_find_string_stop(const char *js,
                                                 unsigned int pos,
                                                 const size_t len) {
  const char *p = &js[pos];
  const char *end = &js[len];
  uint32_t sh = 8 * (uint32_t)((uintptr_t)p & 3);
  const char *a = p - (sh >> 3);
  uint32_t m =
      jsmn_string_stop_mask(jsmn_load_word(a) >> sh) & (0xFFFFFFFFU >> sh);
  if (m == 0) {
    /* Each word is loaded a step ahead of its mask, so the load latency
     * overlaps the loop branch. */
    uint32_t w;
    a += 4;
    if (a >= end) {
      return (unsigned int)len;
    }
    w = jsmn_load_word(a);
    while ((m = jsmn_string_stop_mask(w)) == 0) {
      if (a + 4 >= end) {
        return (unsigned int)len;
      }
      w = jsmn_load_word(a + 4);
      a += 4;
    }
    p = a;
  }
  p += jsmn_first_byte(m);
  return p < end ? (unsigned int)(p - js) : (unsigned int)len;
}

#define jsmn_is_space(c) ((c) == ' ' || (c) == '\t' || (c) == '\n' || (c) == '\r')

/* Index of the first byte other than ' ' in js[pos..len), or len.  Works on
 * x ^ "    ", where a blank is a zero lane: whole words of blanks need only
 * a compare, and the zero lanes shifted in on top already count as blanks. */
static inline unsigned int jsmn_find_not_blank(const char *js,
                                               unsigned int pos,
                                               const size_t len) {
  const char *p = &js[pos];
  const char *end = &js[len];
  uint32_t sh = 8 * (uint32_t)((uintptr_t)p & 3);
  const char *a = p - (sh >> 3);
  uint32_t y = (jsmn_load_word(a) ^ JSMN_SPLAT(' ')) >> sh;
  if (y == 0) {
    /* As in jsmn_find_string_stop(), each word is loaded a step ahead. */
    uint32_t w;
    a += 4;
    if (a >= end) {
      return (unsigned int)len;
    }
    w = jsmn_load_word(a);
    while ((y = w ^ JSMN_SPLAT(' ')) == 0) {
      if (a + 4 >= end) {
        return (unsigned int)len;
      }
      w = jsmn_load_word(a + 4);
      a += 4;
    }
    p = a;
  }
  p += jsmn_first_byte(y);
  return p < end ? (unsigned int)(p - js) : (unsigned int)len;
}

/* Index of the first non-whitespace byte in js[pos..len), or len.  Runs of
 * ' ' (indentation) are skipped 4 at a time, other whitespace bytewise. */
__attribute__((noinline)) static unsigned int
jsmn_skip_space_run(const char *js, unsigned int pos, const size_t len) {
  while (pos < len && jsmn_is_space(js[pos])) {
    if (js[pos] == ' ') {
      pos = jsmn_find_not_blank(js, pos, len);
    } else {
      pos++;
    }
  }
  return pos;
}

/* True if js[pos..pos+3] are all hex digits; they must lie inside js. */
static int jsmn_is_hex4(const char *js, unsigned int pos) {
  const char *p = &js[pos];
  uint32_t sh = 8 * (uint32_t)((uintptr_t)p & 3);
  const char *a = p - (sh >> 3);
  uint32_t x = jsmn_load_word(a) >> sh;
  uint32_t lower, digit, alpha;
  if (sh != 0) {
    x |= jsmn_load_word(a + 4) << (32 - sh);
  }
  /* With no lane >= 0x80, adding a constant <= 0x80 cannot carry out of a
   * lane, so the range tests are exact. */
  if ((x & JSMN_HIGHS) != 0) {
    return 0;
  }
  lower = x | JSMN_SPLAT(0x20); /* 'A'-'F' -> 'a'-'f' */
  digit = (x + JSMN_SPLAT(0x80 - '0')) & ~(x + JSMN_SPLAT(0x80 - ('9' + 1)));
  alpha = (lower + JSMN_SPLAT(0x80 - 'a')) &
          ~(lower + JSMN_SPLAT(0x80 - ('f' + 1)));
  return ((digit | alpha) & JSMN_HIGHS) == JSMN_HIGHS;
}

/**
 * Allocates a fresh unused token from the token pool.
 */
static jsmntok_t *jsmn_alloc_token(jsmn_parser *parser, jsmntok_t *tokens,
                                   const size_t num_tokens) {
  jsmntok_t *tok;
  if (parser->toknext >= num_tokens) {
    return NULL;
  }
  tok = &tokens[parser->toknext++];
  tok->start = tok->end = -1;
  tok->size = 0;
#ifdef JSMN_PARENT_LINKS
  tok->parent = -1;
#endif
  return tok;
}

/**
 * Fills token type and boundaries.
 */
static void jsmn_fill_token(jsmntok_t *token, const jsmntype_t type,
                            const int start, const int end) {
  token->type = type;
  token->start = start;
  token->end = end;
  token->size = 0;
}

/**
 * Fills next available token with JSON primitive.
 */
static int jsmn_parse_primitive(jsmn_parser *parser, const char *js,
                                const size_t len, jsmntok_t *tokens,
                                const size_t num_tokens) {
  jsmntok_t *token;
  int start;

  start = parser->pos;

  /* Stays bytewise: primitives (numbers, true/false/null) average ~5 chars,
   * and their stop set (delimiters, controls, DEL, non-ASCII) needs 7 mask
   * constants, so a word scan measured slower on both payloads. */
  for (; parser->pos < len && js[parser->pos] != '\0'; parser->pos++) {
    switch (js[parser->pos]) {
#ifndef JSMN_STRICT
    /* In strict mode primitive must be followed by "," or "}" or "]" */
    case ':':
#endif
    case '\t':
    case '\r':
    case '\n':
    case ' ':
    case ',':
    case ']':
    case '}':
      goto found;
    default:
                   /* to quiet a warning from gcc*/
      break;
    }
    if (js[parser->pos] < 32 || js[parser->pos] >= 127) {
      parser->pos = start;
      return JSMN_ERROR_INVAL;
    }
  }
#ifdef JSMN_STRICT
  /* In strict mode primitive must be followed by a comma/object/array */
  parser->pos = start;
  return JSMN_ERROR_PART;
#endif

found:
  if (tokens == NULL) {
    parser->pos--;
    return 0;
  }
  token = jsmn_alloc_token(parser, tokens, num_tokens);
  if (token == NULL) {
    parser->pos = start;
    return JSMN_ERROR_NOMEM;
  }
  jsmn_fill_token(token, JSMN_PRIMITIVE, start, parser->pos);
#ifdef JSMN_PARENT_LINKS
  token->parent = parser->toksuper;
#endif
  parser->pos--;
  return 0;
}

/**
 * Fills next token with JSON string.
 */
static int jsmn_parse_string(jsmn_parser *parser, const char *js,
                             const size_t len, jsmntok_t *tokens,
                             const size_t num_tokens) {
  jsmntok_t *token;

  int start = parser->pos;
  
  /* Skip starting quote */
  parser->pos++;
  
  for (; parser->pos < len && js[parser->pos] != '\0'; parser->pos++) {
    char c;

    /* Jump to the next '"', '\\' or '\0'; plain chars need no handling. */
    parser->pos = jsmn_find_string_stop(js, parser->pos, len);
    if (parser->pos >= len || js[parser->pos] == '\0') {
      break;
    }
    c = js[parser->pos];

    /* Quote: end of string */
    if (c == '\"') {
      if (tokens == NULL) {
        return 0;
      }
      token = jsmn_alloc_token(parser, tokens, num_tokens);
      if (token == NULL) {
        parser->pos = start;
        return JSMN_ERROR_NOMEM;
      }
      jsmn_fill_token(token, JSMN_STRING, start + 1, parser->pos);
#ifdef JSMN_PARENT_LINKS
      token->parent = parser->toksuper;
#endif
      return 0;
    }

    /* Backslash: Quoted symbol expected */
    if (c == '\\' && parser->pos + 1 < len) {
      int i;
      parser->pos++;
      switch (js[parser->pos]) {
      /* Allowed escaped symbols */
      case '\"':
      case '/':
      case '\\':
      case 'b':
      case 'f':
      case 'r':
      case 'n':
      case 't':
        break;
      /* Allows escaped symbol \uXXXX */
      case 'u':
        parser->pos++;
        /* All four hex digits at once; anything else bytewise as before. */
        if (len - parser->pos >= 4 && jsmn_is_hex4(js, parser->pos)) {
          parser->pos += 3;
          break;
        }
        for (i = 0; i < 4 && parser->pos < len && js[parser->pos] != '\0';
             i++) {
          /* If it isn't a hex character we have an error */
          if (!((js[parser->pos] >= 48 && js[parser->pos] <= 57) ||   /* 0-9 */
                (js[parser->pos] >= 65 && js[parser->pos] <= 70) ||   /* A-F */
                (js[parser->pos] >= 97 && js[parser->pos] <= 102))) { /* a-f */
            parser->pos = start;
            return JSMN_ERROR_INVAL;
          }
          parser->pos++;
        }
        parser->pos--;
        break;
      /* Unexpected symbol */
      default:
        parser->pos = start;
        return JSMN_ERROR_INVAL;
      }
    }
  }
  parser->pos = start;
  return JSMN_ERROR_PART;
}

/**
 * Parse JSON string and fill tokens.
 */
JSMN_API int jsmn_parse(jsmn_parser *parser, const char *js, const size_t len,
                        jsmntok_t *tokens, const unsigned int num_tokens) {
  int r;
  int i;
  jsmntok_t *token;
  int count = parser->toknext;

  for (; parser->pos < len && js[parser->pos] != '\0'; parser->pos++) {
    char c;
    jsmntype_t type;

    c = js[parser->pos];
    switch (c) {
    case '{':
    case '[':
      count++;
      if (tokens == NULL) {
        break;
      }
      token = jsmn_alloc_token(parser, tokens, num_tokens);
      if (token == NULL) {
        return JSMN_ERROR_NOMEM;
      }
      if (parser->toksuper != -1) {
        jsmntok_t *t = &tokens[parser->toksuper];
#ifdef JSMN_STRICT
        /* In strict mode an object or array can't become a key */
        if (t->type == JSMN_OBJECT) {
          return JSMN_ERROR_INVAL;
        }
#endif
        t->size++;
#ifdef JSMN_PARENT_LINKS
        token->parent = parser->toksuper;
#endif
      }
      token->type = (c == '{' ? JSMN_OBJECT : JSMN_ARRAY);
      token->start = parser->pos;
      parser->toksuper = parser->toknext - 1;
      break;
    case '}':
    case ']':
      if (tokens == NULL) {
        break;
      }
      type = (c == '}' ? JSMN_OBJECT : JSMN_ARRAY);
#ifdef JSMN_PARENT_LINKS
      if (parser->toknext < 1) {
        return JSMN_ERROR_INVAL;
      }
      token = &tokens[parser->toknext - 1];
      for (;;) {
        if (token->start != -1 && token->end == -1) {
          if (token->type != type) {
            return JSMN_ERROR_INVAL;
          }
          token->end = parser->pos + 1;
          parser->toksuper = token->parent;
          break;
        }
        if (token->parent == -1) {
          if (token->type != type || parser->toksuper == -1) {
            return JSMN_ERROR_INVAL;
          }
          break;
        }
        token = &tokens[token->parent];
      }
#else
      for (i = parser->toknext - 1; i >= 0; i--) {
        token = &tokens[i];
        if (token->start != -1 && token->end == -1) {
          if (token->type != type) {
            return JSMN_ERROR_INVAL;
          }
          parser->toksuper = -1;
          token->end = parser->pos + 1;
          break;
        }
      }
      /* Error if unmatched closing bracket */
      if (i == -1) {
        return JSMN_ERROR_INVAL;
      }
      for (; i >= 0; i--) {
        token = &tokens[i];
        if (token->start != -1 && token->end == -1) {
          parser->toksuper = i;
          break;
        }
      }
#endif
      break;
    case '\"':
      r = jsmn_parse_string(parser, js, len, tokens, num_tokens);
      if (r < 0) {
        return r;
      }
      count++;
      if (parser->toksuper != -1 && tokens != NULL) {
        tokens[parser->toksuper].size++;
      }
      break;
    case '\t':
    case '\r':
    case '\n':
    case ' ':
      /* Skip the rest of the run; the loop's pos++ then moves past it. */
      if (parser->pos + 1 < len && jsmn_is_space(js[parser->pos + 1])) {
        parser->pos = jsmn_skip_space_run(js, parser->pos + 1, len) - 1;
      }
      break;
    case ':':
      parser->toksuper = parser->toknext - 1;
      break;
    case ',':
      if (tokens != NULL && parser->toksuper != -1 &&
          tokens[parser->toksuper].type != JSMN_ARRAY &&
          tokens[parser->toksuper].type != JSMN_OBJECT) {
#ifdef JSMN_PARENT_LINKS
        parser->toksuper = tokens[parser->toksuper].parent;
#else
        for (i = parser->toknext - 1; i >= 0; i--) {
          if (tokens[i].type == JSMN_ARRAY || tokens[i].type == JSMN_OBJECT) {
            if (tokens[i].start != -1 && tokens[i].end == -1) {
              parser->toksuper = i;
              break;
            }
          }
        }
#endif
      }
      break;
#ifdef JSMN_STRICT
    /* In strict mode primitives are: numbers and booleans */
    case '-':
    case '0':
    case '1':
    case '2':
    case '3':
    case '4':
    case '5':
    case '6':
    case '7':
    case '8':
    case '9':
    case 't':
    case 'f':
    case 'n':
      /* And they must not be keys of the object */
      if (tokens != NULL && parser->toksuper != -1) {
        const jsmntok_t *t = &tokens[parser->toksuper];
        if (t->type == JSMN_OBJECT ||
            (t->type == JSMN_STRING && t->size != 0)) {
          return JSMN_ERROR_INVAL;
        }
      }
#else
    /* In non-strict mode every unquoted value is a primitive */
    default:
#endif
      r = jsmn_parse_primitive(parser, js, len, tokens, num_tokens);
      if (r < 0) {
        return r;
      }
      count++;
      if (parser->toksuper != -1 && tokens != NULL) {
        tokens[parser->toksuper].size++;
      }
      break;

#ifdef JSMN_STRICT
    /* Unexpected char in strict mode */
    default:
      return JSMN_ERROR_INVAL;
#endif
    }
  }

  if (tokens != NULL) {
    for (i = parser->toknext - 1; i >= 0; i--) {
      /* Unmatched opened object or array */
      if (tokens[i].start != -1 && tokens[i].end == -1) {
        return JSMN_ERROR_PART;
      }
    }
  }

  return count;
}

/**
 * Creates a new parser based over a given buffer with an array of tokens
 * available.
 */
JSMN_API void jsmn_init(jsmn_parser *parser) {
  parser->pos = 0;
  parser->toknext = 0;
  parser->toksuper = -1;
}

#endif /* JSMN_HEADER */

#ifdef __cplusplus
}
#endif

#endif /* JSMN_H */
