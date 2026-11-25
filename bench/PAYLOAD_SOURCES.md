# Payload sources

Every payload is IoT or embedded data published by a standards body, an IoT cloud's
documentation, a certificate authority, or a public IoT traffic dataset. Each is used as
published, except where the "Changes" column says otherwise. Nothing was written or filled
in by hand. Files are named `payload_<source>_<name>`. Retrieved 2026-11-25 (UTC).

The previous payload set (the target libraries' own tests and other parsers' test suites)
is in `old_payloads/parser_tests/`, with its own `PAYLOAD_SOURCES.md`.

## JSON (corejson, custom_json: the same files)

| File | Bytes | Tokens | Source | Changes |
|---|---|---|---|---|
| `payload_senml_single.json` | 61 | 8 | RFC 8428 (SenML) §5.1.1 "Single Data Point": one temperature reading from a 1-wire sensor. https://www.rfc-editor.org/rfc/rfc8428.txt | The RFC's 3-space page indent is removed. |
| `payload_azure_twin_patch.json` | 245 | 13 | Azure IoT Hub, "Understand and use device twins": the desired-properties patch example. https://learn.microsoft.com/en-us/azure/iot-hub/iot-hub-devguide-device-twins | None. (The page's full twin documents contain `...` and are not used.) |
| `payload_aws_shadow.json` (default) | 433 | 39 | AWS IoT Core Developer Guide, "Device Shadow service documents": the complete shadow document (state, version, timestamp). https://docs.aws.amazon.com/iot/latest/developerguide/device-shadow-document.html | None. |
| `payload_senml_multiple.json` | 451 | 84 | RFC 8428 §5.1.3 "Multiple Measurements": humidity, position and battery from a mobile device. | Page indent removed. |
| `payload_wot_lamp.json` | 779 | 52 | W3C Web of Things Thing Description 1.1 (Recommendation, 2023-12-05), Example 1: the "MyLampThing" Thing Description. https://www.w3.org/TR/2023/REC-wot-thing-description11-20231205/ | None. |
| `payload_senml_resolved.json` | 1097 | 118 | RFC 8428 §5.1.4 "Resolved Data": the §5.1.3 data in resolved form. | Page indent removed. |
| `payload_wot_coap_lamp.json` | 1434 | 67 | W3C WoT TD 1.1, Appendix A.1 "MyLampThing Example with CoAP Protocol Binding". | None. |
| `payload_wot_ventilator.json` | 2595 | 129 | W3C WoT TD 1.1, §9.3.3 "Composition": the "Smart Ventilator" Thing Description. | None. |
| `payload_kma_midfcst.json` | 801 | 26 | Korea Meteorological Administration API Hub, mid-term forecast service `MidFcstInfoService/getMidFcst` (`stnId=108`, nationwide; `tmFc=202611250600`, the 06:00 KST forecast of 2026-11-25; `dataType=JSON`): https://apihub.kma.go.kr/api/typ02/openApi/MidFcstInfoService/getMidFcst . The `wfSv` field is the Korean forecast text; 480 of the 801 bytes are non-ASCII UTF-8. Fetching it needs your own API Hub key (`authKey`), which is not part of the response. | None (response body as received; SHA-256 `7c1e5eff...9fc69057`). |

Token counts are objects + arrays + keys + values, as jsmn-style parsers count them.
custom_json's token array holds 512.

## HTTP requests (picohttpparser)

All ten are requests that real consumer IoT devices sent, cut byte for byte from the
UNSW Sydney IoT traffic traces: the capture of 2016-10-01 (`16-10-01.pcap` in
https://iotanalytics.unsw.edu.au/iottestbed/pcap/16-10-01.tar.gz, SHA-256 of the archive
`72869affe9f28b026780a1904331ea924383ef62f30305a6a2d22eab80b3a950`). The dataset is
described in A. Sivanathan et al., "Classifying IoT Devices in Smart Environments Using
Network Traffic Characteristics", IEEE Transactions on Mobile Computing, 2018, and is
released under MIT-0. Devices are identified by MAC address from the dataset's
`List_Of_Devices.txt`.

`tools/http_from_pcap.py` extracts them. For TCP, it reassembles each connection's
client-to-server bytes in sequence order and cuts each request at the end of its headers
plus its `Content-Length` or chunked body. For UDP, each SSDP datagram on port 1900 is one
message. The "#" column is the request's index in that tool's catalog for this capture.

| File | Bytes | # | Device | Request |
|---|---|---|---|---|
| `payload_unsw_ihome_time.http` | 85 | 1313 | iHome smart plug | `GET /time?tz=...` time sync to the EVRYTHNG cloud |
| `payload_unsw_echo_msearch.http` | 121 | 6633 | Amazon Echo | SSDP `M-SEARCH` (UPnP discovery, UDP multicast) |
| `payload_unsw_wemo_subscribe.http` | 152 | 109 | Belkin WeMo motion sensor | UPnP GENA `SUBSCRIBE` to a WeMo switch's events |
| `payload_unsw_insteon_setinfo.http` | 160 | 25 | Insteon camera | `GET /setinfo.asp?...` cloud check-in with a long query string |
| `payload_unsw_smartcam_event.http` | 232 | 2833 | Samsung SmartCam | `POST /web/event.stw`, form-encoded body (87 B) |
| `payload_unsw_triby_update.http` | 303 | 5190 | Invoxia Triby speaker | firmware-update `GET` with a long query and `Range` |
| `payload_unsw_wemo_event.http` | 319 | 140 | Belkin WeMo switch | UPnP GENA `NOTIFY` event, XML body (132 B, ending in a NUL byte, as sent) |
| `payload_unsw_smartcam_notify.http` (default) | 379 | 6011 | Samsung SmartCam | SSDP `NOTIFY ssdp:alive`, 11 header lines (the most frequent message in the capture) |
| `payload_unsw_withings_baby_measure.http` | 1846 | 36 | Withings Smart Baby Monitor | `POST /cgi-bin/measure`, measurements as JSON in a form body (1647 B) |
| `payload_unsw_withings_aura_measure.http` | 3063 | 3265 | Withings Aura sleep sensor | `POST /cgi-bin/v2/measure`, measurements as JSON in a form body (2860 B) |

The two Withings requests use `Expect: 100-continue`, so their body followed the server's
interim response on the wire. The payload is the client's bytes, which is what a server's
parser reads.

picohttpparser parses the request line and headers and leaves a body to the
application, so the four requests with bodies (SmartCam event, WeMo event, both Withings
uploads) are timed on their headers only. The body bytes stay in the payload as captured.

## base64 (libb64)

libb64 decodes the base64 encoding of each file (`PAYLOAD_BASE64=1`); `bench_check`
compares the decoded bytes with the file. Only the size matters for decoding speed. For the
certificates, the base64 decoded is exactly the published PEM's body, joined into one line
(checked).

| File | Bytes | Base64 bytes | Source |
|---|---|---|---|
| `payload_rfc4648_foobar.txt` | 6 | 8 | RFC 4648 §10 test vector `BASE64("foobar") = "Zm9vYmFy"`. https://www.rfc-editor.org/rfc/rfc4648.txt |
| `payload_libb64_hello.txt` | 11 | 16 | libb64 `examples/c-example1.c`, its input string `"hello world"` (libb64 commit `d86057c`) |
| `payload_amazon_root_ca3.der` | 442 | 592 | Amazon Root CA 3 (ECC P-256), https://www.amazontrust.com/repository/AmazonRootCA3.pem |
| `payload_isrg_root_x2.der` | 543 | 724 | ISRG Root X2 (Let's Encrypt, ECC P-384), https://letsencrypt.org/certs/isrg-root-x2.pem |
| `payload_amazon_root_ca1.der` | 837 | 1116 | Amazon Root CA 1 (RSA 2048, the AWS IoT Core server root), https://www.amazontrust.com/repository/AmazonRootCA1.pem |
| `payload_digicert_global_root_g2.der` | 914 | 1220 | DigiCert Global Root G2 (Azure IoT Hub's root), https://cacerts.digicert.com/DigiCertGlobalRootG2.crt.pem |
| `payload_isrg_root_x1.der` | 1391 | 1856 | ISRG Root X1 (Let's Encrypt, RSA 4096), https://letsencrypt.org/certs/isrgrootx1.pem |
| `payload_libb64_loremgibson.txt` (default) | 3016 | 4024 | libb64 `examples/loremgibson.txt`, the input of its encode/decode round-trip example |

Certificate checks: the Amazon roots' SHA-256 of subject public key info matches the values
listed at https://www.amazontrust.com/repository/ (Root CA 1 `fbe30180...57d5a2`, Root CA 3
`36abc326...d7abc9`). The ISRG roots were taken from Let's Encrypt's own site, and DigiCert's
from its CA certificate host (its information page blocks automated clients). SHA-256
fingerprints of the certificates:

- Amazon Root CA 1: `8E:CD:E6:88:4F:3D:87:B1:12:5B:A3:1A:C3:FC:B1:3D:70:16:DE:7F:57:CC:90:4F:E1:CB:97:C6:AE:98:19:6E`
- Amazon Root CA 3: `18:CE:6C:FE:7B:F1:4E:60:B2:E3:47:B8:DF:E8:68:CB:31:D0:2E:BB:3A:DA:27:15:69:F5:03:43:B4:6D:B3:A4`
- ISRG Root X1: `96:BC:EC:06:26:49:76:F3:74:60:77:9A:CF:28:C5:A7:CF:E8:A3:C0:AA:E1:1A:8F:FC:EE:05:C0:BD:DF:08:C6`
- ISRG Root X2: `69:72:9B:8E:15:A8:6E:FC:17:7A:57:AF:B7:17:1D:FC:64:AD:D2:8C:2F:CA:8C:F1:50:7E:34:45:3C:CB:14:70`
- DigiCert Global Root G2: `CB:3C:CB:B7:60:31:E5:E0:13:8F:8D:D3:9A:23:F9:DE:47:FF:C3:5E:43:C1:14:4C:EA:27:D4:6A:5A:B1:CB:5F`

## Licenses

Check these against the current terms before redistributing the files.

- KMA API Hub data: published by the Korea Meteorological Administration under its open-data terms (KOGL); check the API Hub's terms of use before redistributing.
- RFC 8428, RFC 4648: IETF Trust Legal Provisions (code components under the Revised BSD License).
- W3C WoT Thing Description 1.1: W3C Software and Document Notice and License (2023).
- AWS IoT and Azure IoT Hub documentation examples: the vendors' documentation terms. AWS
  publishes its documentation sample code under MIT-0; Microsoft's documentation repositories
  are CC BY 4.0 (code samples MIT).
- UNSW IoT traffic traces: MIT-0 (cite the IEEE TMC 2018 paper above).
- libb64: public domain.
- Root certificates: published by their CAs for anyone to install and use.
