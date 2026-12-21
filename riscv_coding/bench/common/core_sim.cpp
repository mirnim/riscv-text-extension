// Verilator harness for `./run_bench.sh TARGET core`: runs one program on the riscv_cpu core
// (top module `core`) and reports what the program prints over the UART.
//
// The program is the core's power-on image: the core's memory reads program_hex.txt (and the
// FPGA copy its program_hex_b0..b3.txt byte lanes) from the working directory, which
// run_bench.sh prepares. The harness only drives clk and rst (other inputs, such as the FPGA
// core's loader port, stay 0) and watches two outputs:
//   uart_tx  decoded as 8N1 at +uart-bit=<clocks per bit>; a line starting "RESULT" ends the run
//   measure  high while the harness's ITERS loop runs; its length is printed
// Exit code: 0 RESULT with pass=1, 1 RESULT with pass=0, 2 no RESULT within +max-cycles.
//
// Usage: Vcore_bench +uart-bit=27 [+max-cycles=N]

#include <cinttypes>
#include <cstdio>
#include <cstdlib>
#include <memory>
#include <string>

#include "Vcore.h"
#include "verilated.h"

namespace {

std::string plusarg(VerilatedContext& ctx, const char* name) {
    const std::string prefix = std::string(name) + "=";
    const char* m = ctx.commandArgsPlusMatch(prefix.c_str());
    return (m && *m) ? std::string(m + 1 + prefix.size()) : std::string();
}

}  // namespace

int main(int argc, char** argv) {
    const auto ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(argc, argv);
    const std::string bitArg = plusarg(*ctx, "uart-bit");
    const std::string maxArg = plusarg(*ctx, "max-cycles");
    const uint64_t bit = bitArg.empty() ? 27 : std::strtoull(bitArg.c_str(), nullptr, 0);
    const uint64_t maxCycles = maxArg.empty() ? 50'000'000 : std::strtoull(maxArg.c_str(), nullptr, 0);

    const auto top = std::make_unique<Vcore>(ctx.get());
    top->clk = 0;
    top->rst = 1;
    top->eval();

    std::string line;
    bool inByte = false;
    uint64_t byteStart = 0;
    unsigned value = 0, nextBit = 0;
    uint64_t measureRise = 0, measureCycles = 0;
    bool lastMeasure = false;
    int rc = 2;

    uint64_t cycle = 0;
    for (; cycle < maxCycles; ++cycle) {
        top->rst = cycle < 2;
        top->clk = 1;
        top->eval();
        top->clk = 0;
        top->eval();

        const bool measure = top->measure;
        if (measure && !lastMeasure) measureRise = cycle;
        if (!measure && lastMeasure) measureCycles = cycle - measureRise;
        lastMeasure = measure;

        // 8N1: the start bit's falling edge at byteStart, bit k sampled mid-bit
        const bool tx = top->uart_tx;
        if (!inByte) {
            if (!tx && !top->rst) {
                inByte = true;
                byteStart = cycle;
                value = 0;
                nextBit = 0;
            }
        } else if (cycle == byteStart + bit * (nextBit + 1) + bit / 2) {
            if (nextBit < 8) {
                value |= unsigned(tx) << nextBit;
                ++nextBit;
            } else {
                inByte = false;
                if (value == '\n') {
                    if (line.rfind("RESULT", 0) == 0) {
                        std::printf("%s\n", line.c_str());
                        rc = line.find(" pass=1") != std::string::npos ? 0 : 1;
                        break;
                    }
                    if (!line.empty()) std::printf("uart: %s\n", line.c_str());
                    line.clear();
                } else {
                    line.push_back(char(value));
                }
            }
        }
    }

    if (rc == 2) std::printf("TIMEOUT after %" PRIu64 " cycles, no RESULT line\n", cycle);
    else std::printf("measure pin high for %" PRIu64 " cycles; RESULT after %" PRIu64 " cycles\n",
                     measureCycles, cycle);
    top->final();
    return rc;
}
