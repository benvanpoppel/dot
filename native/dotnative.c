/*
 * dotnative.c - native shim for Dot.
 *
 * Wraps BRLAPI (display I/O) and liblouis (translation) for Janet, and
 * provides small UTF-8 helpers. All positions handed to Janet are in
 * Unicode code points, never UTF-16 units or bytes.
 *
 * Dot patterns use the same bit layout everywhere: bit 0 = dot 1 ...
 * bit 7 = dot 8. This matches BRLAPI, liblouis's dotsIO and the low byte
 * of Unicode braille (U+2800 + pattern).
 */

#include <janet.h>
#include <brlapi.h>
#include <liblouis/liblouis.h>

#include <stdint.h>
#include <stdlib.h>
#include <string.h>

/* ------------------------------------------------------------------ */
/* UTF-8                                                               */
/* ------------------------------------------------------------------ */

/* Decode UTF-8 into a malloc'd array of code points. Invalid sequences
 * become U+FFFD. */
static uint32_t *utf8_decode(const uint8_t *s, int32_t len, int32_t *out_n) {
    uint32_t *cps = malloc(sizeof(uint32_t) * (size_t)(len + 1));
    if (!cps) janet_panic("out of memory");
    int32_t i = 0, n = 0;
    while (i < len) {
        uint8_t c = s[i];
        uint32_t cp;
        int extra;
        if (c < 0x80) { cp = c; extra = 0; }
        else if ((c & 0xE0) == 0xC0) { cp = c & 0x1F; extra = 1; }
        else if ((c & 0xF0) == 0xE0) { cp = c & 0x0F; extra = 2; }
        else if ((c & 0xF8) == 0xF0) { cp = c & 0x07; extra = 3; }
        else { cps[n++] = 0xFFFD; i++; continue; }
        int ok = 1;
        for (int k = 1; k <= extra; k++) {
            if (i + k >= len || (s[i + k] & 0xC0) != 0x80) { ok = 0; break; }
            cp = (cp << 6) | (s[i + k] & 0x3F);
        }
        if (!ok) { cps[n++] = 0xFFFD; i++; continue; }
        cps[n++] = cp;
        i += extra + 1;
    }
    *out_n = n;
    return cps;
}

static void utf8_push(JanetBuffer *b, uint32_t cp) {
    if (cp < 0x80) {
        janet_buffer_push_u8(b, (uint8_t) cp);
    } else if (cp < 0x800) {
        janet_buffer_push_u8(b, (uint8_t)(0xC0 | (cp >> 6)));
        janet_buffer_push_u8(b, (uint8_t)(0x80 | (cp & 0x3F)));
    } else if (cp < 0x10000) {
        janet_buffer_push_u8(b, (uint8_t)(0xE0 | (cp >> 12)));
        janet_buffer_push_u8(b, (uint8_t)(0x80 | ((cp >> 6) & 0x3F)));
        janet_buffer_push_u8(b, (uint8_t)(0x80 | (cp & 0x3F)));
    } else {
        janet_buffer_push_u8(b, (uint8_t)(0xF0 | (cp >> 18)));
        janet_buffer_push_u8(b, (uint8_t)(0x80 | ((cp >> 12) & 0x3F)));
        janet_buffer_push_u8(b, (uint8_t)(0x80 | ((cp >> 6) & 0x3F)));
        janet_buffer_push_u8(b, (uint8_t)(0x80 | (cp & 0x3F)));
    }
}

static Janet cfun_utf8_decode(int32_t argc, Janet *argv) {
    janet_fixarity(argc, 1);
    JanetByteView v = janet_getbytes(argv, 0);
    int32_t n;
    uint32_t *cps = utf8_decode(v.bytes, v.len, &n);
    JanetArray *a = janet_array(n);
    for (int32_t i = 0; i < n; i++) janet_array_push(a, janet_wrap_integer((int32_t) cps[i]));
    free(cps);
    return janet_wrap_array(a);
}

static Janet cfun_utf8_encode(int32_t argc, Janet *argv) {
    janet_fixarity(argc, 1);
    JanetView v = janet_getindexed(argv, 0);
    JanetBuffer *b = janet_buffer(v.len * 2);
    for (int32_t i = 0; i < v.len; i++) utf8_push(b, (uint32_t) janet_getinteger(v.items, i));
    return janet_stringv(b->data, b->count);
}

static Janet cfun_utf8_length(int32_t argc, Janet *argv) {
    janet_fixarity(argc, 1);
    JanetByteView v = janet_getbytes(argv, 0);
    int32_t n = 0;
    for (int32_t i = 0; i < v.len; i++) if ((v.bytes[i] & 0xC0) != 0x80) n++;
    return janet_wrap_integer(n);
}

/* ------------------------------------------------------------------ */
/* Code points <-> liblouis widechars                                  */
/* ------------------------------------------------------------------ */

/* liblouis may be built with 16- or 32-bit widechars. With 16-bit ones,
 * characters outside the BMP become surrogate pairs, so we keep a map
 * between widechar indexes and code point indexes. */
typedef struct {
    widechar *w;      /* widechars */
    int32_t wn;       /* widechar count */
    int32_t *w2cp;    /* widechar index -> code point index, length wn+1 */
    int32_t *cp2w;    /* code point index -> widechar index, length cpn+1 */
    int32_t cpn;
} WideText;

static void wide_free(WideText *t) {
    free(t->w); free(t->w2cp); free(t->cp2w);
}

static void wide_from_cps(WideText *t, const uint32_t *cps, int32_t n) {
    t->cpn = n;
    t->w = malloc(sizeof(widechar) * (size_t)(2 * n + 1));
    t->w2cp = malloc(sizeof(int32_t) * (size_t)(2 * n + 1));
    t->cp2w = malloc(sizeof(int32_t) * (size_t)(n + 1));
    if (!t->w || !t->w2cp || !t->cp2w) janet_panic("out of memory");
    int32_t wn = 0;
    for (int32_t i = 0; i < n; i++) {
        uint32_t cp = cps[i];
        t->cp2w[i] = wn;
        if (sizeof(widechar) == 2 && cp >= 0x10000) {
            cp -= 0x10000;
            t->w2cp[wn] = i; t->w[wn++] = (widechar)(0xD800 | (cp >> 10));
            t->w2cp[wn] = i; t->w[wn++] = (widechar)(0xDC00 | (cp & 0x3FF));
        } else {
            t->w2cp[wn] = i; t->w[wn++] = (widechar) cp;
        }
    }
    t->cp2w[n] = wn;
    t->w2cp[wn] = n;
    t->wn = wn;
}

/* Turn a widechar run into code points, with a widechar->cp index map. */
static uint32_t *cps_from_wide(const widechar *w, int32_t wn, int32_t *out_n, int32_t **w2cp_out) {
    uint32_t *cps = malloc(sizeof(uint32_t) * (size_t)(wn + 1));
    int32_t *w2cp = malloc(sizeof(int32_t) * (size_t)(wn + 1));
    if (!cps || !w2cp) janet_panic("out of memory");
    int32_t n = 0;
    for (int32_t i = 0; i < wn; i++) {
        uint32_t c = w[i];
        w2cp[i] = n;
        if (sizeof(widechar) == 2 && c >= 0xD800 && c < 0xDC00 && i + 1 < wn
                && w[i + 1] >= 0xDC00 && w[i + 1] < 0xE000) {
            c = 0x10000 + ((c - 0xD800) << 10) + (w[i + 1] - 0xDC00);
            w2cp[i + 1] = n;
            i++;
        }
        cps[n++] = c;
    }
    w2cp[wn] = n;
    *out_n = n;
    *w2cp_out = w2cp;
    return cps;
}

static int parse_modes(Janet *argv, int32_t argc, int32_t n) {
    int mode = 0;
    if (argc <= n || janet_checktype(argv[n], JANET_NIL)) return 0;
    JanetView v = janet_getindexed(argv, n);
    for (int32_t i = 0; i < v.len; i++) {
        const uint8_t *k = janet_getkeyword(v.items, i);
        if (!janet_cstrcmp(k, "no-contractions")) mode |= noContractions;
        else if (!janet_cstrcmp(k, "compbrl-at-cursor")) mode |= compbrlAtCursor;
        else if (!janet_cstrcmp(k, "partial-trans")) mode |= partialTrans;
        else if (!janet_cstrcmp(k, "no-undefined")) mode |= noUndefined;
        else janet_panicf("unknown translation mode %v", v.items[i]);
    }
    return mode;
}

/* ------------------------------------------------------------------ */
/* liblouis                                                            */
/* ------------------------------------------------------------------ */

static Janet cfun_lou_version(int32_t argc, Janet *argv) {
    (void) argv;
    janet_fixarity(argc, 0);
    return janet_cstringv(lou_version());
}

static Janet cfun_lou_check_table(int32_t argc, Janet *argv) {
    janet_fixarity(argc, 1);
    return janet_wrap_boolean(lou_checkTable(janet_getcstring(argv, 0)));
}

/* liblouis messages are collected here instead of going to stderr, so
 * Dot can show them. (louis-messages) returns and clears them. */
static JanetBuffer *lou_log;

static void EXPORT_CALL dot_lou_log(logLevels level, const char *message) {
    if (level < LOU_LOG_WARN) return;
    if (!lou_log) {
        lou_log = janet_buffer(256);
        janet_gcroot(janet_wrap_buffer(lou_log));
    }
    if (lou_log->count > 4096) return;
    if (lou_log->count) janet_buffer_push_u8(lou_log, '\n');
    janet_buffer_push_cstring(lou_log, message);
}

static Janet cfun_lou_messages(int32_t argc, Janet *argv) {
    (void) argv;
    janet_fixarity(argc, 0);
    if (!lou_log || lou_log->count == 0) return janet_cstringv("");
    Janet s = janet_stringv(lou_log->data, lou_log->count);
    lou_log->count = 0;
    return s;
}

/* (louis-list-tables) - paths of the tables liblouis knows (those with
 * metadata, on its table path). */
static Janet cfun_lou_list_tables(int32_t argc, Janet *argv) {
    (void) argv;
    janet_fixarity(argc, 0);
    JanetArray *a = janet_array(0);
    char **list = lou_listTables();
    if (list) {
        for (char **p = list; *p; p++) janet_array_push(a, janet_cstringv(*p));
        lou_freeTableFiles(list);
    }
    return janet_wrap_array(a);
}

/* (louis-compile-string tables rule) - add a rule to the compiled
 * tables in memory. Returns true on success. */
static Janet cfun_lou_compile_string(int32_t argc, Janet *argv) {
    janet_fixarity(argc, 2);
    return janet_wrap_boolean(lou_compileString(janet_getcstring(argv, 0), janet_getcstring(argv, 1)));
}

/* (louis-free) - drop all compiled tables; they reload from file on
 * next use, losing rules added with louis-compile-string. */
static Janet cfun_lou_free(int32_t argc, Janet *argv) {
    (void) argv;
    janet_fixarity(argc, 0);
    lou_free();
    return janet_wrap_nil();
}

/* (louis/translate tables text &opt cursor modes typeforms)
 * typeforms  - emphasis for each code point of text, as liblouis
 *              typeform bits (1 italic, 2 underline, 4 bold,
 *              0x1000 no contractions); nil for plain text
 * -> @{:braille "⠞⠓⠑" :dots @"..." :input-pos @[...] :output-pos @[...] :cursor n}
 * :input-pos  - for each output cell, the code point index it came from
 * :output-pos - for each input code point, the cell it went to
 * :cursor     - the output cell of the cursor (when a cursor was given) */
static Janet cfun_lou_translate(int32_t argc, Janet *argv) {
    janet_arity(argc, 2, 5);
    const char *tables = janet_getcstring(argv, 0);
    JanetByteView text = janet_getbytes(argv, 1);
    int32_t cursor_cp = -1;
    if (argc > 2 && !janet_checktype(argv[2], JANET_NIL)) cursor_cp = janet_getinteger(argv, 2);
    int mode = parse_modes(argv, argc, 3) | dotsIO | ucBrl;

    int32_t cpn;
    uint32_t *cps = utf8_decode(text.bytes, text.len, &cpn);
    WideText in;
    wide_from_cps(&in, cps, cpn);
    free(cps);

    int inlen = in.wn;
    int cap = in.wn * 8 + 64;
    widechar *out = malloc(sizeof(widechar) * (size_t) cap);
    int *inputPos = malloc(sizeof(int) * (size_t) cap);
    int *outputPos = malloc(sizeof(int) * (size_t)(in.wn + 1));
    if (!out || !inputPos || !outputPos) janet_panic("out of memory");
    int outlen = cap;
    int cursorPos = -1;
    int *cursorArg = NULL;
    if (cursor_cp >= 0) {
        if (cursor_cp > cpn) cursor_cp = cpn;
        cursorPos = in.cp2w[cursor_cp];
        if (cursorPos >= in.wn) cursorPos = in.wn > 0 ? in.wn - 1 : 0;
        cursorArg = &cursorPos;
    }

    formtype *forms = NULL;
    if (argc > 4 && !janet_checktype(argv[4], JANET_NIL)) {
        JanetView tf = janet_getindexed(argv, 4);
        forms = calloc((size_t) in.wn + 1, sizeof(formtype));
        if (!forms) janet_panic("out of memory");
        for (int32_t c = 0; c < cpn && c < tf.len; c++) {
            formtype v = (formtype) janet_unwrap_integer(tf.items[c]);
            int end = (c + 1 < cpn) ? in.cp2w[c + 1] : in.wn;
            for (int w = in.cp2w[c]; w < end; w++) forms[w] = v;
        }
    }

    int ok = lou_translate(tables, in.w, &inlen, out, &outlen, forms, NULL,
                           outputPos, inputPos, cursorArg, mode);
    free(forms);
    if (!ok) {
        wide_free(&in); free(out); free(inputPos); free(outputPos);
        janet_panicf("liblouis could not translate with tables %s", tables);
    }

    JanetBuffer *dots = janet_buffer(outlen);
    JanetBuffer *uni = janet_buffer(outlen * 3);
    JanetArray *ip = janet_array(outlen);
    for (int i = 0; i < outlen; i++) {
        uint8_t d = (uint8_t)(out[i] & 0xFF);
        janet_buffer_push_u8(dots, d);
        utf8_push(uni, 0x2800u + d);
        int src = inputPos[i];
        if (src < 0) src = 0;
        if (src > in.wn) src = in.wn;
        janet_array_push(ip, janet_wrap_integer(in.w2cp[src]));
    }
    JanetArray *op = janet_array(cpn);
    for (int32_t c = 0; c < cpn; c++) {
        int w = in.cp2w[c];
        janet_array_push(op, janet_wrap_integer(w < inlen ? outputPos[w] : outlen));
    }

    JanetTable *res = janet_table(5);
    janet_table_put(res, janet_ckeywordv("braille"), janet_stringv(uni->data, uni->count));
    janet_table_put(res, janet_ckeywordv("dots"), janet_wrap_buffer(dots));
    janet_table_put(res, janet_ckeywordv("input-pos"), janet_wrap_array(ip));
    janet_table_put(res, janet_ckeywordv("output-pos"), janet_wrap_array(op));
    if (cursorArg) janet_table_put(res, janet_ckeywordv("cursor"), janet_wrap_integer(cursorPos));

    wide_free(&in); free(out); free(inputPos); free(outputPos);
    return janet_wrap_table(res);
}

/* (louis/back-translate tables braille &opt cursor modes)
 * braille is Unicode braille (U+2800-U+28FF); other characters are passed
 * through as-is. Returns @{:text :input-pos :output-pos :cursor} where
 * :input-pos maps each output code point to a cell, :output-pos maps each
 * cell to an output code point. */
static Janet cfun_lou_back_translate(int32_t argc, Janet *argv) {
    janet_arity(argc, 2, 4);
    const char *tables = janet_getcstring(argv, 0);
    JanetByteView text = janet_getbytes(argv, 1);
    int32_t cursor_cell = -1;
    if (argc > 2 && !janet_checktype(argv[2], JANET_NIL)) cursor_cell = janet_getinteger(argv, 2);
    int mode = parse_modes(argv, argc, 3) | dotsIO;

    int32_t cpn;
    uint32_t *cps = utf8_decode(text.bytes, text.len, &cpn);
    widechar *in = malloc(sizeof(widechar) * (size_t)(cpn + 1));
    if (!in) janet_panic("out of memory");
    for (int32_t i = 0; i < cpn; i++) {
        uint32_t c = cps[i];
        in[i] = (c >= 0x2800 && c <= 0x28FF) ? (widechar)(LOU_DOTS | (c & 0xFF))
                                             : (widechar)(c > 0xFFFF ? 0xFFFD : c);
    }
    free(cps);

    int inlen = cpn;
    int cap = cpn * 8 + 64;
    widechar *out = malloc(sizeof(widechar) * (size_t) cap);
    int *inputPos = malloc(sizeof(int) * (size_t) cap);
    int *outputPos = malloc(sizeof(int) * (size_t)(cpn + 1));
    if (!out || !inputPos || !outputPos) janet_panic("out of memory");
    int outlen = cap;
    int cursorPos = cursor_cell;
    int *cursorArg = NULL;
    if (cursor_cell >= 0) {
        if (cursorPos >= cpn) cursorPos = cpn > 0 ? cpn - 1 : 0;
        cursorArg = &cursorPos;
    }

    int ok = lou_backTranslate(tables, in, &inlen, out, &outlen, NULL, NULL,
                               outputPos, inputPos, cursorArg, mode);
    free(in);
    if (!ok) {
        free(out); free(inputPos); free(outputPos);
        janet_panicf("liblouis could not back-translate with tables %s", tables);
    }

    int32_t on;
    int32_t *w2cp;
    uint32_t *ocps = cps_from_wide(out, outlen, &on, &w2cp);
    JanetBuffer *b = janet_buffer(on * 2);
    for (int32_t i = 0; i < on; i++) utf8_push(b, ocps[i]);

    JanetArray *ip = janet_array(on);
    for (int i = 0; i < outlen; i++) {
        if (i > 0 && w2cp[i] == w2cp[i - 1]) continue; /* second half of a pair */
        janet_array_push(ip, janet_wrap_integer(inputPos[i]));
    }
    JanetArray *op = janet_array(cpn);
    for (int32_t c = 0; c < cpn; c++) {
        int w = c < inlen ? outputPos[c] : outlen;
        if (w < 0) w = 0;
        if (w > outlen) w = outlen;
        janet_array_push(op, janet_wrap_integer(w2cp[w]));
    }

    JanetTable *res = janet_table(4);
    janet_table_put(res, janet_ckeywordv("text"), janet_stringv(b->data, b->count));
    janet_table_put(res, janet_ckeywordv("input-pos"), janet_wrap_array(ip));
    janet_table_put(res, janet_ckeywordv("output-pos"), janet_wrap_array(op));
    if (cursorArg) janet_table_put(res, janet_ckeywordv("cursor"),
                                   janet_wrap_integer(cursorPos <= outlen ? w2cp[cursorPos] : on));

    free(ocps); free(w2cp); free(out); free(inputPos); free(outputPos);
    return janet_wrap_table(res);
}

/* ------------------------------------------------------------------ */
/* BRLAPI                                                              */
/* ------------------------------------------------------------------ */

typedef struct {
    brlapi_handle_t *h;
    int connected;
    int in_tty;
    int raw;
    int width, height;
} DotBrl;

/* The default BRLAPI exception handler aborts the process. Ours just
 * records the error so the next call can report it. */
static char last_exception[256];

static void BRLAPI_STDCALL dot_exception_handler(brlapi_handle_t *handle, int error,
        brlapi_packetType_t type, const void *packet, size_t size) {
    (void) handle;
    brlapi_strexception(last_exception, sizeof(last_exception), error, type, packet, size);
}

static void brl_close_internal(DotBrl *b) {
    if (b->connected) {
        if (b->in_tty) brlapi__leaveTtyMode(b->h);
        brlapi__closeConnection(b->h);
    }
    b->connected = 0;
    b->in_tty = 0;
}

static int brl_gc(void *p, size_t len) {
    (void) len;
    DotBrl *b = (DotBrl *) p;
    brl_close_internal(b);
    free(b->h);
    b->h = NULL;
    return 0;
}

static const JanetAbstractType brl_type = {
    "dot/brlapi", brl_gc, JANET_ATEND_GC
};

static DotBrl *getbrl(Janet *argv, int32_t n) {
    DotBrl *b = (DotBrl *) janet_getabstract(argv, n, &brl_type);
    if (!b->connected) janet_panic("BRLAPI connection is closed");
    return b;
}

static void brl_panic(const char *what) {
    if (last_exception[0]) {
        char msg[300];
        snprintf(msg, sizeof(msg), "%s: %s", what, last_exception);
        last_exception[0] = 0;
        janet_panic(msg);
    }
    janet_panicf("%s: %s", what, brlapi_strerror(&brlapi_error));
}

/* (brlapi/open &opt host auth) */
static Janet cfun_brl_open(int32_t argc, Janet *argv) {
    janet_arity(argc, 0, 2);
    brlapi_connectionSettings_t settings = BRLAPI_SETTINGS_INITIALIZER;
    if (argc > 0 && !janet_checktype(argv[0], JANET_NIL)) settings.host = (char *) janet_getcstring(argv, 0);
    if (argc > 1 && !janet_checktype(argv[1], JANET_NIL)) settings.auth = (char *) janet_getcstring(argv, 1);

    DotBrl *b = janet_abstract(&brl_type, sizeof(DotBrl));
    memset(b, 0, sizeof(*b));
    b->h = malloc(brlapi_getHandleSize());
    if (!b->h) janet_panic("out of memory");
    if (brlapi__openConnection(b->h, &settings, NULL) < 0) brl_panic("cannot connect to BRLTTY");
    b->connected = 1;
    brlapi__setExceptionHandler(b->h, dot_exception_handler);

    unsigned int x = 0, y = 0;
    if (brlapi__getDisplaySize(b->h, &x, &y) < 0) brl_panic("cannot get display size");
    b->width = (int) x;
    b->height = (int) y;
    return janet_wrap_abstract(b);
}

/* (brlapi/info h) -> {:driver :model :width :height} */
static Janet cfun_brl_info(int32_t argc, Janet *argv) {
    janet_fixarity(argc, 1);
    DotBrl *b = getbrl(argv, 0);
    char driver[64] = "", model[64] = "";
    brlapi__getDriverName(b->h, driver, sizeof(driver));
    brlapi__getModelIdentifier(b->h, model, sizeof(model));
    unsigned int x = 0, y = 0;
    if (brlapi__getDisplaySize(b->h, &x, &y) >= 0) { b->width = (int) x; b->height = (int) y; }
    JanetKV *st = janet_struct_begin(4);
    janet_struct_put(st, janet_ckeywordv("driver"), janet_cstringv(driver));
    janet_struct_put(st, janet_ckeywordv("model"), janet_cstringv(model));
    janet_struct_put(st, janet_ckeywordv("width"), janet_wrap_integer(b->width));
    janet_struct_put(st, janet_ckeywordv("height"), janet_wrap_integer(b->height));
    return janet_wrap_struct(janet_struct_end(st));
}

/* (brlapi/enter-tty h &opt tty raw?)
 * tty nil  -> take the display at the root of the tty tree (a headless
 *             BRLTTY with no screen driver), via enterTtyModeWithPath.
 * raw? true -> ask for driver-specific key codes instead of BRLTTY
 *             commands, so Dot sees every key press and release. */
static Janet cfun_brl_enter_tty(int32_t argc, Janet *argv) {
    janet_arity(argc, 1, 3);
    DotBrl *b = getbrl(argv, 0);
    int raw = argc > 2 && janet_truthy(argv[2]);
    char driver[64] = "";
    if (raw && brlapi__getDriverName(b->h, driver, sizeof(driver)) < 0) brl_panic("cannot get driver name");
    const char *drv = raw ? driver : NULL;
    int r;
    if (argc > 1 && !janet_checktype(argv[1], JANET_NIL)) {
        r = brlapi__enterTtyMode(b->h, janet_getinteger(argv, 1), drv);
    } else {
        r = brlapi__enterTtyModeWithPath(b->h, NULL, 0, drv);
    }
    if (r < 0) brl_panic("cannot take the display");
    b->in_tty = 1;
    b->raw = raw;
    return janet_wrap_integer(r);
}

static Janet cfun_brl_leave_tty(int32_t argc, Janet *argv) {
    janet_fixarity(argc, 1);
    DotBrl *b = getbrl(argv, 0);
    if (b->in_tty && brlapi__leaveTtyMode(b->h) < 0) brl_panic("cannot release the display");
    b->in_tty = 0;
    return janet_wrap_nil();
}

/* (brlapi/write-dots h dots) - dots is bytes, one dot pattern per cell.
 * Short input is padded with blank cells; long input is cut. */
static Janet cfun_brl_write_dots(int32_t argc, Janet *argv) {
    janet_fixarity(argc, 2);
    DotBrl *b = getbrl(argv, 0);
    JanetByteView v = janet_getbytes(argv, 1);
    int size = b->width * (b->height > 0 ? b->height : 1);
    unsigned char *cells = calloc((size_t) size + 1, 1);
    if (!cells) janet_panic("out of memory");
    memcpy(cells, v.bytes, (size_t)(v.len < size ? v.len : size));
    int r = brlapi__writeDots(b->h, cells);
    free(cells);
    if (r < 0) brl_panic("cannot write to the display");
    return janet_wrap_nil();
}

static Janet describe_key(DotBrl *b, brlapi_keyCode_t code) {
    JanetTable *t = janet_table(8);
    janet_table_put(t, janet_ckeywordv("code"), janet_wrap_u64(code));
    if (b->raw) {
        janet_table_put(t, janet_ckeywordv("type"), janet_ckeywordv("driver"));
        janet_table_put(t, janet_ckeywordv("press"),
                        janet_wrap_boolean((code & BRLAPI_DRV_KEY_PRESS) != 0));
        janet_table_put(t, janet_ckeywordv("group"), janet_wrap_integer((int32_t) BRLAPI_DRV_KEY_GROUP(code)));
        janet_table_put(t, janet_ckeywordv("number"), janet_wrap_integer((int32_t) BRLAPI_DRV_KEY_NUMBER(code)));
        return janet_wrap_table(t);
    }
    brlapi_describedKeyCode_t d;
    if (brlapi_describeKeyCode(code, &d) < 0) {
        janet_table_put(t, janet_ckeywordv("type"), janet_ckeywordv("unknown"));
        return janet_wrap_table(t);
    }
    janet_table_put(t, janet_ckeywordv("type"),
                    janet_ckeywordv((code & BRLAPI_KEY_TYPE_MASK) == BRLAPI_KEY_TYPE_CMD ? "command" : "keysym"));
    janet_table_put(t, janet_ckeywordv("command"), janet_cstringv(d.command ? d.command : ""));
    janet_table_put(t, janet_ckeywordv("argument"), janet_wrap_integer((int32_t) d.argument));
    JanetArray *flags = janet_array(d.flags);
    for (unsigned int i = 0; i < d.flags; i++) janet_array_push(flags, janet_cstringv(d.flag[i]));
    janet_table_put(t, janet_ckeywordv("flags"), janet_wrap_array(flags));
    return janet_wrap_table(t);
}

/* (brlapi/read-key h &opt timeout-ms) -> key table, or nil on timeout.
 * timeout-ms defaults to 0 (do not wait); negative waits forever. */
static Janet cfun_brl_read_key(int32_t argc, Janet *argv) {
    janet_arity(argc, 1, 2);
    DotBrl *b = getbrl(argv, 0);
    int timeout = argc > 1 ? janet_getinteger(argv, 1) : 0;
    brlapi_keyCode_t code;
    int r = brlapi__readKeyWithTimeout(b->h, timeout, &code);
    if (r < 0) {
        if (brlapi_error.brlerrno == BRLAPI_ERROR_LIBCERR && brlapi_error.libcerrno == 4 /* EINTR */)
            return janet_wrap_nil();
        brl_panic("cannot read key");
    }
    if (r == 0) return janet_wrap_nil();
    return describe_key(b, code);
}

/* (brlapi/fd h) - the connection's file descriptor, for event loops. */
static Janet cfun_brl_fd(int32_t argc, Janet *argv) {
    janet_fixarity(argc, 1);
    DotBrl *b = getbrl(argv, 0);
    return janet_wrap_integer((int32_t) brlapi__getFileDescriptor(b->h));
}

static Janet cfun_brl_close(int32_t argc, Janet *argv) {
    janet_fixarity(argc, 1);
    DotBrl *b = (DotBrl *) janet_getabstract(argv, 0, &brl_type);
    brl_close_internal(b);
    return janet_wrap_nil();
}

/* ------------------------------------------------------------------ */
/* Module                                                              */
/* ------------------------------------------------------------------ */

/* ------------------------------------------------------------------
 * JSON
 *
 * (json-decode text &opt null) - read one JSON value. Objects become
 * tables with keyword keys, arrays arrays; null reads as `null`
 * (default nil). Here because documents come from pandoc as megabytes
 * of JSON, which is slow to read in Janet itself. */

typedef struct {
    const uint8_t *s;
    int32_t n;
    int32_t i;
    Janet null;
    int depth;
} JsonIn;

static void json_fail(JsonIn *in, const char *what) {
    janet_panicf("JSON: %s at %d", what, in->i);
}

static void json_ws(JsonIn *in) {
    while (in->i < in->n) {
        uint8_t c = in->s[in->i];
        if (c == ' ' || c == '\n' || c == '\t' || c == '\r') in->i++;
        else break;
    }
}

static uint32_t json_hex4(JsonIn *in) {
    if (in->i + 4 > in->n) json_fail(in, "short \\u");
    uint32_t v = 0;
    for (int k = 0; k < 4; k++) {
        uint8_t c = in->s[in->i++];
        v <<= 4;
        if (c >= '0' && c <= '9') v |= (uint32_t)(c - '0');
        else if (c >= 'a' && c <= 'f') v |= (uint32_t)(c - 'a' + 10);
        else if (c >= 'A' && c <= 'F') v |= (uint32_t)(c - 'A' + 10);
        else json_fail(in, "bad \\u");
    }
    return v;
}

/* Reads a string (the opening quote is at in->i) into buf. */
static void json_string(JsonIn *in, JanetBuffer *buf) {
    buf->count = 0;
    in->i++;
    for (;;) {
        if (in->i >= in->n) json_fail(in, "unterminated string");
        uint8_t c = in->s[in->i++];
        if (c == '"') return;
        if (c != '\\') { janet_buffer_push_u8(buf, c); continue; }
        if (in->i >= in->n) json_fail(in, "unterminated string");
        uint8_t e = in->s[in->i++];
        switch (e) {
            case '"': janet_buffer_push_u8(buf, '"'); break;
            case '\\': janet_buffer_push_u8(buf, '\\'); break;
            case '/': janet_buffer_push_u8(buf, '/'); break;
            case 'b': janet_buffer_push_u8(buf, '\b'); break;
            case 'f': janet_buffer_push_u8(buf, '\f'); break;
            case 'n': janet_buffer_push_u8(buf, '\n'); break;
            case 'r': janet_buffer_push_u8(buf, '\r'); break;
            case 't': janet_buffer_push_u8(buf, '\t'); break;
            case 'u': {
                uint32_t u = json_hex4(in);
                if (u >= 0xD800 && u <= 0xDBFF && in->i + 1 < in->n &&
                    in->s[in->i] == '\\' && in->s[in->i + 1] == 'u') {
                    in->i += 2;
                    uint32_t lo = json_hex4(in);
                    u = 0x10000 + ((u - 0xD800) << 10) + (lo - 0xDC00);
                }
                utf8_push(buf, u);
                break;
            }
            default: json_fail(in, "bad escape");
        }
    }
}

static Janet json_value(JsonIn *in, JanetBuffer *scratch) {
    json_ws(in);
    if (in->i >= in->n) json_fail(in, "unexpected end");
    if (++in->depth > 2000) json_fail(in, "nested too deeply");
    uint8_t c = in->s[in->i];
    Janet out;
    if (c == '{') {
        in->i++;
        JanetTable *t = janet_table(4);
        json_ws(in);
        if (in->i < in->n && in->s[in->i] == '}') {
            in->i++;
        } else {
            for (;;) {
                json_ws(in);
                if (in->i >= in->n || in->s[in->i] != '"') json_fail(in, "expected a key");
                json_string(in, scratch);
                Janet key = janet_keywordv(scratch->data, scratch->count);
                json_ws(in);
                if (in->i >= in->n || in->s[in->i] != ':') json_fail(in, "expected :");
                in->i++;
                Janet v = json_value(in, scratch);
                janet_table_put(t, key, v);
                json_ws(in);
                if (in->i >= in->n) json_fail(in, "unexpected end");
                if (in->s[in->i] == ',') { in->i++; continue; }
                if (in->s[in->i] == '}') { in->i++; break; }
                json_fail(in, "expected , or }");
            }
        }
        out = janet_wrap_table(t);
    } else if (c == '[') {
        in->i++;
        JanetArray *a = janet_array(4);
        json_ws(in);
        if (in->i < in->n && in->s[in->i] == ']') {
            in->i++;
        } else {
            for (;;) {
                janet_array_push(a, json_value(in, scratch));
                json_ws(in);
                if (in->i >= in->n) json_fail(in, "unexpected end");
                if (in->s[in->i] == ',') { in->i++; continue; }
                if (in->s[in->i] == ']') { in->i++; break; }
                json_fail(in, "expected , or ]");
            }
        }
        out = janet_wrap_array(a);
    } else if (c == '"') {
        json_string(in, scratch);
        out = janet_stringv(scratch->data, scratch->count);
    } else if (in->n - in->i >= 4 && !memcmp(in->s + in->i, "true", 4)) {
        in->i += 4; out = janet_wrap_true();
    } else if (in->n - in->i >= 5 && !memcmp(in->s + in->i, "false", 5)) {
        in->i += 5; out = janet_wrap_false();
    } else if (in->n - in->i >= 4 && !memcmp(in->s + in->i, "null", 4)) {
        in->i += 4; out = in->null;
    } else {
        char num[64];
        int k = 0;
        while (in->i < in->n && k < 63) {
            uint8_t d = in->s[in->i];
            if ((d >= '0' && d <= '9') || d == '-' || d == '+' || d == '.' || d == 'e' || d == 'E') {
                num[k++] = (char) d; in->i++;
            } else break;
        }
        if (k == 0) json_fail(in, "bad value");
        num[k] = 0;
        char *end;
        double v = strtod(num, &end);
        if (*end) json_fail(in, "bad number");
        out = janet_wrap_number(v);
    }
    in->depth--;
    return out;
}

static Janet cfun_json_decode(int32_t argc, Janet *argv) {
    janet_arity(argc, 1, 2);
    JanetByteView text = janet_getbytes(argv, 0);
    JsonIn in = {text.bytes, text.len, 0, argc > 1 ? argv[1] : janet_wrap_nil(), 0};
    /* Nothing here runs Janet code, so the collector can't run while
     * the value is half built. */
    JanetBuffer *scratch = janet_buffer(64);
    Janet v = json_value(&in, scratch);
    json_ws(&in);
    if (in.i < in.n) json_fail(&in, "extra text");
    return v;
}

static const JanetReg cfuns[] = {
    {"utf8-decode", cfun_utf8_decode, "(utf8-decode s)\n\nDecode UTF-8 bytes into an array of code points."},
    {"utf8-encode", cfun_utf8_encode, "(utf8-encode cps)\n\nEncode code points as a UTF-8 string."},
    {"utf8-length", cfun_utf8_length, "(utf8-length s)\n\nNumber of code points in a UTF-8 string."},
    {"json-decode", cfun_json_decode, "(json-decode text &opt null)\n\nRead one JSON value: objects as tables with keyword keys, arrays as arrays, null as `null` (default nil)."},
    {"louis-version", cfun_lou_version, "(louis-version)\n\nliblouis version string."},
    {"louis-check-table", cfun_lou_check_table, "(louis-check-table tables)\n\nTrue if the table list compiles."},
    {"louis-compile-string", cfun_lou_compile_string,
     "(louis-compile-string tables rule)\n\nAdd a rule to compiled tables in memory."},
    {"louis-list-tables", cfun_lou_list_tables, "(louis-list-tables)\n\nPaths of the tables liblouis knows."},
    {"louis-messages", cfun_lou_messages, "(louis-messages)\n\nReturn and clear liblouis's warnings and errors."},
    {"louis-free", cfun_lou_free, "(louis-free)\n\nDrop compiled tables so they reload from file."},
    {"louis-translate", cfun_lou_translate,
     "(louis-translate tables text &opt cursor modes)\n\nTranslate print to braille with positions."},
    {"louis-back-translate", cfun_lou_back_translate,
     "(louis-back-translate tables braille &opt cursor modes)\n\nBack-translate Unicode braille to print."},
    {"brlapi-open", cfun_brl_open, "(brlapi-open &opt host auth)\n\nConnect to BRLTTY."},
    {"brlapi-info", cfun_brl_info, "(brlapi-info h)\n\nDriver, model and display size."},
    {"brlapi-enter-tty", cfun_brl_enter_tty, "(brlapi-enter-tty h &opt tty raw?)\n\nTake the display."},
    {"brlapi-leave-tty", cfun_brl_leave_tty, "(brlapi-leave-tty h)\n\nRelease the display."},
    {"brlapi-write-dots", cfun_brl_write_dots, "(brlapi-write-dots h dots)\n\nShow dot patterns."},
    {"brlapi-read-key", cfun_brl_read_key, "(brlapi-read-key h &opt timeout-ms)\n\nRead one key event."},
    {"brlapi-fd", cfun_brl_fd, "(brlapi-fd h)\n\nConnection file descriptor."},
    {"brlapi-close", cfun_brl_close, "(brlapi-close h)\n\nClose the connection."},
    {NULL, NULL, NULL}
};

JANET_MODULE_ENTRY(JanetTable *env) {
    lou_registerLogCallback(dot_lou_log);
    janet_cfuns(env, "dotnative", cfuns);
}
