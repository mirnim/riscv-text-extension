# Payload sources

Every payload is IoT or embedded data published by a standards body, an IoT cloud's
documentation, a weather service's API, or a public IoT traffic dataset. Each is used as
published, except where the "Changes" column says otherwise (the JSON payloads are minified). Nothing was written or filled
in by hand. Files are named `payload_<source>_<name>`. Retrieved 2026-11-25 (UTC).

The previous payload set (the target libraries' own tests and other parsers' test suites)
is in `old_payloads/parser_tests/`, with its own `PAYLOAD_SOURCES.md`.

## JSON (corejson)

| File | Bytes | Formatted | Tokens | Source | Changes |
|---|---|---|---|---|---|
| `payload_senml_single.json` | 56 | 61 | 8 | RFC 8428 (SenML) §5.1.1 "Single Data Point": one temperature reading from a 1-wire sensor. https://www.rfc-editor.org/rfc/rfc8428.txt | Minified. |
| `payload_azure_twin_patch.json` | 131 | 245 | 13 | Azure IoT Hub, "Understand and use device twins": the desired-properties patch example. https://learn.microsoft.com/en-us/azure/iot-hub/iot-hub-devguide-device-twins | Minified. (The page's full twin documents contain `...` and are not used.) |
| `payload_aws_shadow.json` (default) | 198 | 433 | 39 | AWS IoT Core Developer Guide, "Device Shadow service documents": the complete shadow document (state, version, timestamp). https://docs.aws.amazon.com/iot/latest/developerguide/device-shadow-document.html | Minified. |
| `payload_senml_multiple.json` | 406 | 451 | 84 | RFC 8428 §5.1.3 "Multiple Measurements": humidity, position and battery from a mobile device. | Minified. |
| `payload_wot_lamp.json` | 518 | 779 | 52 | W3C Web of Things Thing Description 1.1 (Recommendation, 2023-12-05), Example 1: the "MyLampThing" Thing Description. https://www.w3.org/TR/2023/REC-wot-thing-description11-20231205/ | Minified. |
| `payload_senml_resolved.json` | 1004 | 1097 | 118 | RFC 8428 §5.1.4 "Resolved Data": the §5.1.3 data in resolved form. | Minified. |
| `payload_wot_coap_lamp.json` | 802 | 1434 | 67 | W3C WoT TD 1.1, Appendix A.1 "MyLampThing Example with CoAP Protocol Binding". | Minified. |
| `payload_wot_ventilator.json` | 1209 | 2595 | 129 | W3C WoT TD 1.1, §9.3.3 "Composition": the "Smart Ventilator" Thing Description. | Minified. |
| `payload_kma_midfcst.json` | 801 | 801 | 26 | Korea Meteorological Administration API Hub, mid-term forecast service `MidFcstInfoService/getMidFcst` (`stnId=108`, nationwide; `tmFc=202611250600`, the 06:00 KST forecast of 2026-11-25; `dataType=JSON`): https://apihub.kma.go.kr/api/typ02/openApi/MidFcstInfoService/getMidFcst . The `wfSv` field is the Korean forecast text; 480 of the 801 bytes are non-ASCII UTF-8. Fetching it needs your own API Hub key (`authKey`), which is not part of the response. | None (response body as received; SHA-256 `7c1e5eff...9fc69057`). |

Token counts are objects + arrays + keys + values, as jsmn-style parsers count them.

"Minified" means the whitespace outside strings is removed, as a device sends JSON; strings,
numbers and escapes are byte for byte as published, and each file parses to the same value
as the formatted document. "Formatted" is the size as published (for SenML, with the RFC's
3-space page indent removed). The KMA response is already compact and is unchanged. The
formatted files are in the repository's history.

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

## Licenses

Check these against the current terms before redistributing the files.

- KMA API Hub data: published by the Korea Meteorological Administration under its open-data terms (KOGL); check the API Hub's terms of use before redistributing.
- RFC 8428: IETF Trust Legal Provisions (code components under the Revised BSD License).
- W3C WoT Thing Description 1.1: W3C Software and Document Notice and License (2023).
- AWS IoT and Azure IoT Hub documentation examples: the vendors' documentation terms. AWS
  publishes its documentation sample code under MIT-0; Microsoft's documentation repositories
  are CC BY 4.0 (code samples MIT).
- UNSW IoT traffic traces: MIT-0 (cite the IEEE TMC 2018 paper above).
