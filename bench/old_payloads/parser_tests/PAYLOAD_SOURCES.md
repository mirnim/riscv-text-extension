# Payload sources

Each payload comes from the target library's own repository (tests, examples or
benchmark), or from another parser's test suite where the target's own inputs are too few
or too small. Filenames are `payload_<source>_<name>`. All files were retrieved on
2026-11-24 (UTC) from the commits listed below. Each one was checked byte for byte
against the upstream file or the upstream C string literal.

| Source | Repository | Commit (date) | License |
|---|---|---|---|
| coreJSON | https://github.com/FreeRTOS/coreJSON | `cffa492da18c890181d64462f8af63992a69d3b0` (2026-01-27) | MIT |
| cJSON | https://github.com/DaveGamble/cJSON | `6d9f2443ab071f86e5d9b43025a40929ec41c46c` (2026-09-16) | MIT |
| simdjson | https://github.com/simdjson/simdjson-data | `4197c425e857f0ec38e89822fdd0bd9ea21f4daf` (2025-11-20) | "for educational and testing purposes"; see the note below |
| picohttpparser | https://github.com/h2o/picohttpparser | `dd573d8fa9264c646a400e96ce9f07dea6f156e4` (2026-10-27) | Perl License or MIT |
| http-parser | https://github.com/nodejs/http-parser | `ec8b5ee63f0e51191ea43bb0c6eac7bfbff3141d` (main) | MIT |
| libb64 | https://github.com/libb64/libb64 | `d86057c7382913ffc4ce82a9e71cec639267d130` (2025-11-26) | Public domain |

simdjson-data is the simdjson project's benchmark and test-data repository. Its README
says the files are provided "for educational and testing purposes" and to check
individual files for licensing. `twitter.json` is a Twitter search API response, so the
tweet text belongs to its authors. `pass01.json` is json.org's JSON_checker `pass1.json`.

## JSON (corejson, custom_json; both use the same set)

| File | Bytes | Tokens | Origin | Changes |
|---|---|---|---|---|
| `payload_corejson_readme.json` | 33 | 7 | coreJSON: the example document in `source/include/core_json.h` (lines 101 and 160) and README, which the unit test also uses ("Sample test from the docs"). | The C string literal is unescaped. |
| `payload_corejson_scalars.json` (default) | 210 | 27 | coreJSON: `JSON_DOC_VARIED_SCALARS` in `test/unit-test/core_json_utest.c`. It covers literals, exponents, negative and decimal numbers, and tab/CR/LF whitespace. | The macro is expanded with the C preprocessor. |
| `payload_cjson_glossary.json` | 583 | 33 | cJSON `tests/inputs/test1` (json.org "glossary" example) | None |
| `payload_cjson_widget.json` | 603 | 45 | cJSON `tests/inputs/test3` (json.org "widget") | None |
| `payload_cjson_menu.json` | 873 | 89 | cJSON `tests/inputs/test5` (json.org "menu", with `null`s in an array) | None |
| `payload_cjson_webapp.json` | 3464 | 168 | cJSON `tests/inputs/test4` (json.org "web-app") | None |
| `payload_simdjson_smalldemo.json` | 204 | 26 | simdjson-data `jsonexamples/small/smalldemo.json`. A compact document (no whitespace). | None |
| `payload_simdjson_pass1.json` | 1441 | 102 | simdjson-data `jsonchecker/pass01.json` (json.org JSON_checker `pass1.json`). It exercises every escape and number form. | None |
| `payload_simdjson_tweet.json` | 3408 | 156 | simdjson-data `jsonexamples/twitter.json`, `statuses[0]` (the first tweet; lines 3–91). It is mostly Japanese: 424 non-ASCII UTF-8 bytes. | Excerpt: the bytes of that one object, unchanged. The file's indentation is kept. |

The largest payload, `payload_cjson_webapp.json`, has 168 tokens (custom_json's array holds 512).
None of coreJSON's or cJSON's own test documents have non-ASCII text, so the tweet is the
UTF-8 case.

## HTTP requests (httpparser)

| File | Bytes | Origin | Changes |
|---|---|---|---|
| `payload_pico_bench.http` (default) | 703 | picohttpparser `bench.c`, the `REQ` request (Firefox 3.6 with cookies). This is picohttpparser's own benchmark input. | The C string literal is unescaped. |
| `payload_pico_headers.http` | 51 | picohttpparser `test.c`, request test "parse headers" | The C string literal is unescaped. |
| `payload_httpparser_firefox.http` | 365 | http-parser `test.c`, request "firefox get" | The C string literal is unescaped. |
| `payload_httpparser_curl.http` | 154 | http-parser `test.c`, request "curl get" | The C string literal is unescaped. |
| `payload_httpparser_msearch.http` | 89 | http-parser `test.c`, request "m-search request" (an SSDP/UPnP discovery request) | The C string literal is unescaped. |
| `payload_httpparser_upgrade.http` | 224 | http-parser `test.c`, request "upgrade request" (a WebSocket handshake) | The C string literal is unescaped. The 16 bytes after the header block (`Hot diggity dogg`) are dropped, because the benchmark parses one complete request header block. |

picohttpparser's other valid test requests are edge cases of 18 to 63 bytes, such as "simple",
"parse multiline" and "accept MSB chars". The rest of its tests are invalid or partial requests.
For more realistic requests, the remaining inputs come from http-parser's request tests.

## base64 (libb64)

libb64 decodes the base64 encoding of each file (`PAYLOAD_BASE64=1`); `bench_check` compares
the decoded bytes with the file.

| File | Bytes | Base64 bytes | Origin | Changes |
|---|---|---|---|---|
| `payload_libb64_loremgibson.txt` (default) | 3016 | 4024 | libb64 `examples/loremgibson.txt`, the input of libb64's encode/decode round-trip example (`examples/Makefile`: `c-example2 loremgibson.txt ...`) | None |
| `payload_libb64_hello.txt` | 11 | 16 | libb64 `examples/c-example1.c`, its input string `"hello world"` | None |

## Previous payload sets

`old_payloads/realworld/` holds the previous set: RFC examples, AWS IoT documents, Open-Meteo,
Korean Wikipedia and root CA certificates. It has its own `PAYLOAD_SOURCES.md`.
`old_payloads/<target>/` holds the original AI-generated payloads, which have no source.
