# Payload sources

Every payload is published data, taken unchanged unless the "Changes" column says
otherwise. All were retrieved on 2026-11-24 (UTC). Each file was checked against its
source byte for byte: for the files that were extracted, the extracted text was compared;
for the certificates, the DER fingerprints were compared.

## JSON (corejson, custom_json)

| File | Bytes | Tokens | Source | Changes |
|---|---|---|---|---|
| `payload.json` | 308 | 25 | RFC 8259 §13, the first example ("Image" object). https://www.rfc-editor.org/rfc/rfc8259.txt | The RFC's 6-space page indent is removed from each line. |
| `payload_telemetry.json` | 416 | 39 | Open-Meteo forecast API response for Seoul (37.57 N, 126.98 E), current conditions. `https://api.open-meteo.com/v1/forecast?latitude=37.57&longitude=126.98&current=temperature_2m,relative_humidity_2m,wind_speed_10m` | None (response body as received). |
| `payload_shadow.json` | 434 | 39 | AWS IoT Core Developer Guide, "Device Shadow service documents", the 8th code block (a full shadow document with `state`, `metadata`, `version`, `timestamp`). https://docs.aws.amazon.com/iot/latest/developerguide/device-shadow-document.html | A trailing newline is added. |
| `payload_config.json` | 603 | 45 | json.org example "widget", as shipped in cJSON's test suite: `tests/inputs/test3`. https://raw.githubusercontent.com/DaveGamble/cJSON/master/tests/inputs/test3 | None. |
| `payload_webapp.json` | 3464 | 168 | json.org example "web-app" (a servlet configuration), cJSON `tests/inputs/test4`. https://raw.githubusercontent.com/DaveGamble/cJSON/master/tests/inputs/test4 | None. |
| `payload_korean.json` | 3886 | 81 | Korean Wikipedia REST API page summary for "임베디드 시스템" (embedded system). It is mostly UTF-8 Hangul and escaped URLs. https://ko.wikipedia.org/api/rest_v1/page/summary/%EC%9E%84%EB%B2%A0%EB%94%94%EB%93%9C_%EC%8B%9C%EC%8A%A4%ED%85%9C | None (response body as received). |

Token counts are objects + arrays + keys + values, as jsmn-style parsers count them. On the
riscv_cpu core, custom_json is built with `-DCJ_BENCH_TOKENS=176` so that `payload_webapp.json` fits.

## HTTP requests (picohttpparser)

| File | Bytes | Source | Changes |
|---|---|---|---|
| `payload.http` | 365 | nodejs/http-parser `test.c`, request test "firefox get" (a real Firefox 3 request). https://raw.githubusercontent.com/nodejs/http-parser/main/test.c | The C string literal is unescaped. |
| `payload_curl.http` | 154 | The same file, request test "curl get". | The C string literal is unescaped. |
| `payload_firefox.http` | 703 | picohttpparser `bench.c`, the `REQ` request (Firefox 3.6 with cookies), which is picohttpparser's own benchmark input. https://raw.githubusercontent.com/h2o/picohttpparser/master/bench.c | The C string literal is unescaped. |
| `payload_aws_publish.http` | 173 | The request header block that curl 8.5.0 sends for the AWS IoT HTTP publish example in "HTTPS" of the AWS IoT Core Developer Guide (https://docs.aws.amazon.com/iot/latest/developerguide/http.html). Captured locally; see below. | Only the header block (up to and including the blank line) is kept; the 29-byte body `{ "message": "Hello, world" }` is not included. |

The AWS request was captured by pointing curl at a local listener
(`capture_http.py 18443 out.bin` (in this folder), which records the bytes it receives). The guide's own example command was
used, with plain HTTP so the header bytes could be read, and with the guide's placeholder
endpoint name kept as the Host:

```
curl -s --request POST --data "{ \"message\": \"Hello, world\" }" \
     --connect-to IoT_data_endpoint:8443:127.0.0.1:18443 \
     "http://IoT_data_endpoint:8443/topics/topic?qos=1"
```

Over TLS (the guide's `https://` with `--cert/--key`), curl sends the same header block
inside the encrypted stream.

## base64 (libb64)

libb64 decodes the base64 encoding of each file (`PAYLOAD_BASE64=1`); `bench_check` compares
the decoded bytes with the file.

| File | Bytes | Base64 bytes | Source | Changes |
|---|---|---|---|---|
| `payload_basicauth.txt` | 19 | 28 | RFC 7617 §2, the credentials `Aladdin:open sesame`. Its base64 is the RFC's `Authorization: Basic QWxhZGRpbjpvcGVuIHNlc2FtZQ==`. https://www.rfc-editor.org/rfc/rfc7617.txt | None. |
| `payload_key.bin` | 44 | 60 | RFC 8439 §2.8.2 AEAD_CHACHA20_POLY1305 test vector: the 32-byte key `80..9f`, then the 12-byte nonce, which is the 32-bit fixed-common part `07 00 00 00` followed by the 8-byte IV `40..47` ("@ABCDEFG"). https://www.rfc-editor.org/rfc/rfc8439.txt | The key and nonce are joined into one file. |
| `payload_aws_root_ca.der` | 837 | 1116 | Amazon Root CA 1, the root that AWS IoT Core's server certificates chain to. SHA-256 fingerprint `8E:CD:E6:88:4F:3D:87:B1:12:5B:A3:1A:C3:FC:B1:3D:70:16:DE:7F:57:CC:90:4F:E1:CB:97:C6:AE:98:19:6E`. https://www.amazontrust.com/repository/AmazonRootCA1.pem | PEM converted to DER (`openssl x509 -outform der`). |
| `payload_isrg_root_x1.der` | 1391 | 1856 | ISRG Root X1 (Let's Encrypt). SHA-256 fingerprint `96:BC:EC:06:26:49:76:F3:74:60:77:9A:CF:28:C5:A7:CF:E8:A3:C0:AA:E1:1A:8F:FC:EE:05:C0:BD:DF:08:C6`. https://letsencrypt.org/certs/isrgrootx1.pem | PEM converted to DER. |

The default payload (`bench.conf`) of libb64 is `payload_aws_root_ca.der`. Decoding a
PEM-stored CA certificate is what an embedded TLS client does at startup.

## Licenses

Check these against the current terms before you redistribute the files.

- RFC text and examples (RFC 7617, 8259, 8439): IETF Trust Legal Provisions. Code components are under the Revised BSD License.
- Open-Meteo API data: CC BY 4.0. Attribution: "Weather data by Open-Meteo.com".
- Wikipedia content: CC BY-SA 4.0. Attribution: Korean Wikipedia, "임베디드 시스템".
- AWS documentation example: the AWS developer guides. AWS publishes their sample code under MIT-0.
- cJSON (test3, test4, originally from json.org/example.html): MIT.
- nodejs/http-parser: MIT.
- picohttpparser: MIT.
- Amazon Root CA 1 and ISRG Root X1: public root certificates that their CAs distribute for anyone to use.
