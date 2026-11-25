#include "bench.h"
#include "picohttpparser.h"

int bench_run(const char *buf, size_t len){
    const char *method, *path;
    size_t method_len, path_len, num_headers = 32;
    int minor_version;
    struct phr_header headers[32];
    /* success = the request line and headers parse completely; picohttpparser
     * returns where they end, and a body after them (Content-Length) is left
     * to the application, as in real use */
    return phr_parse_request(buf, len, &method, &method_len, &path, &path_len,
                             &minor_version, headers, &num_headers, 0) > 0;
}
