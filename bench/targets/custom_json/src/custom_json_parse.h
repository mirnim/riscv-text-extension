/* The parse function of custom_json_impl.h, included twice: CJ_PARSE_FN
 * names it, CJ_WANT is 1 to write tokens, 0 to count them only.  (A
 * function with computed gotos cannot be inlined, so the two versions are
 * made here instead of by constant propagation.) */
static int CJ_PARSE_FN(const char *buf, size_t len, cj_token *tokens, unsigned int num_tokens)
{
    const uintptr_t lo = (uintptr_t)buf;
    const uintptr_t hi = lo + len;
    const int32_t len_i = (int32_t)len;
    cj_s1 s1 = { lo & ~(uintptr_t)3U, lo, hi, 0U, 0U, CJ_UTF8_IDLE, -1 };
    uint32_t bits = 0U;
    int32_t base = 0, n_base;
    int32_t cur = 0, p, q, e;
    uint32_t c, kinds = 0U; /* bit 0: the innermost container is an object */
    int32_t depth = 0;
    int32_t ntok = 0, cnt = 0;
    cj_token *tp = tokens, *const tend = (tokens != NULL) ? (tokens + num_tokens) : NULL;
    cj_token *ctok = NULL; /* the innermost container's token */
    cj_token *tok_stack[CJ_MAX_DEPTH];
    int32_t cnt_stack[CJ_MAX_DEPTH];
    uint32_t win[CJ_WINDOW], wn = 0U, wk = 0U; /* stage 1's bitmaps, one per block */
    int32_t wbase = 0;
    void *resume;
    int err = CJ_ERROR_INVAL;

    if ((buf == NULL) || (len == 0U) || (len >= 0x7FFFFFF0U))
    {
        return CJ_ERROR_INVAL;
    }

    goto st_value;

    /* ---- stage 2 ---------------------------------------------------- */

st_key: /* after ',' in an object */
    CJ_NEXT(p, n_key)
    if ((p != cur) && !cj_ws_only(buf, cur, p))
    {
        goto fail;
    }

    if (p == len_i)
    {
        err = CJ_ERROR_PART;
        goto fail;
    }

    c = (uint8_t)buf[p];
key_at:
    if (c != '"')
    {
        goto fail;
    }

    CJ_NEXT(q, n_key_end)
    if (q == len_i)
    {
        err = CJ_ERROR_PART;
        goto fail;
    }

    CJ_EMIT(CJ_STRING, p + 1, q, 1);
    cnt++;
    cur = q + 1;

    /* st_colon */
    CJ_NEXT(p, n_colon)
    if ((p != cur) && !cj_ws_only(buf, cur, p))
    {
        goto fail;
    }

    if (p == len_i)
    {
        err = CJ_ERROR_PART;
        goto fail;
    }

    if (buf[p] != ':')
    {
        goto fail;
    }

    cur = p + 1;

st_value: /* a value is expected */
    CJ_NEXT(p, n_value)
value_at:
    if (p != cur)
    {
        q = cj_skip_ws(buf, cur, p);

        if (q != p)
        {
            /* A number or literal in the gap; then only whitespace. */
            e = cj_scalar(buf, q, p);

            if ((e < 0) || !cj_ws_only(buf, e, p))
            {
                goto fail;
            }

            CJ_EMIT(CJ_PRIMITIVE, q, e, 0);
            cnt += (int32_t)(~kinds & 1U);
            cur = p;
            goto after_at;
        }
    }

    if (p == len_i)
    {
        err = CJ_ERROR_PART;
        goto fail;
    }

    c = (uint8_t)buf[p];

    if (c == '"')
    {
        CJ_NEXT(q, n_str_end)
        if (q == len_i)
        {
            err = CJ_ERROR_PART;
            goto fail;
        }

        CJ_EMIT(CJ_STRING, p + 1, q, 0);
        cnt += (int32_t)(~kinds & 1U);
        cur = q + 1;
        goto st_after;
    }

    if ((c | 0x20U) == '{') /* '{' or '[' */
    {
        if (depth == CJ_MAX_DEPTH)
        {
            err = CJ_ERROR_DEPTH;
            goto fail;
        }

        cnt += (int32_t)(~kinds & 1U);
        CJ_EMIT((c == '{') ? CJ_OBJECT : CJ_ARRAY, p, -1, 0);

        if (CJ_WANT)
        {
            tok_stack[depth] = ctok;
            cnt_stack[depth] = cnt;
            ctok = tp - 1;
            cnt = 0;
        }

        depth++;
        kinds = (kinds << 1) | (uint32_t)(c == '{');
        cur = p + 1;

        /* Empty container, or the first key / element. */
        CJ_NEXT(p, n_first)
        if ((p == cur) || cj_ws_only(buf, cur, p))
        {
            if (p == len_i)
            {
                err = CJ_ERROR_PART;
                goto fail;
            }

            c = (uint8_t)buf[p];

            if (c == ((kinds & 1U) ? (uint32_t)'}' : (uint32_t)']'))
            {
                goto close_at;
            }

            if (kinds & 1U)
            {
                goto key_at;
            }
        }
        else if (kinds & 1U)
        {
            goto fail; /* only a key may start an object */
        }
        else
        {
            /* MISRA 15.7 */
        }

        goto value_at;
    }

    goto fail;

st_after: /* after a value: ',' or the container's close */
    CJ_NEXT(p, n_after)
after_at:
    if ((p != cur) && !cj_ws_only(buf, cur, p))
    {
        goto fail;
    }

    if (p == len_i)
    {
        if (depth == 0)
        {
            return CJ_WANT ? (int)(tp - tokens) : (int)ntok;
        }

        err = CJ_ERROR_PART;
        goto fail;
    }

    if (depth == 0)
    {
        goto fail; /* more after the top-level value */
    }

    c = (uint8_t)buf[p];
    cur = p + 1;

    if (c == ',')
    {
        if (kinds & 1U)
        {
            goto st_key;
        }

        goto st_value;
    }

    if (c != ((kinds & 1U) ? (uint32_t)'}' : (uint32_t)']'))
    {
        goto fail;
    }

close_at:
    if (CJ_WANT)
    {
        ctok->end = p + 1;
        ctok->size = cnt;
        ctok = tok_stack[depth - 1];
        cnt = cnt_stack[depth - 1];
    }

    depth--;
    kinds >>= 1;
    cur = p + 1;
    goto st_after;

    /* ---- stage 1: classify the next block(s) ------------------------ */

refill:
    /* The next non-empty bitmap of the current window, if any. */
    while (wk < wn)
    {
        bits = win[wk];
        base = wbase + (int32_t)(32U * wk);
        wk++;

        if (bits != 0U)
        {
            goto *resume;
        }
    }

    if (s1.blk >= hi)
    {
        /* Input used up (stage 1 has checked the end): every further
         * CJ_NEXT gives len. */
        bits = 1U;
        base = len_i;
        goto *resume;
    }

    n_base = (int32_t)(s1.blk - lo);

    {
        int n = cj_stage1(&s1, win);

        if (n < 0)
        {
            err = n;
            goto fail;
        }

        wbase = n_base;
        wn = (uint32_t)n;
        wk = 0U;
    }

    goto refill;

fail:
    return err;
}
