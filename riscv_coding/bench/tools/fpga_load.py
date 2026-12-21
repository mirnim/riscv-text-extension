"""Load benchmark programs into the FPGA core over UART (through the ESP32) and collect results.

The ESP32 relays between this script (its USB serial port) and the FPGA's UART:
  PC -> ESP32:  "LOAD <n>\\n" followed by n raw bytes (one load frame)
  ESP32 -> PC:  "LOAD OK" / "LOAD ERR" / "LOAD TIMEOUT"
                "RESULT <target> <variant> <payload> pass=.. cycles=.. iters=.. window_ms=.. avg_mW=.. idle_mW=.. samples=.."
                "FPGA <line>" for any other line the FPGA prints
The load frame is what the FPGA's program_loader.sv expects:
  "RVLD", word count (u32 LE), the words (LE), sum of the words mod 2^32 (u32 LE).
The FPGA writes the words into instruction and data memory, then restarts the core.

Usage:
  python3 tools/fpga_load.py --port COM6 load build/core/corejson/insn.bin
  python3 tools/fpga_load.py --port COM6 run corejson insn payload_wot_ventilator.json --seconds 2
  python3 tools/fpga_load.py --port COM6 sweep --seconds 2 --csv results.csv
  python3 tools/fpga_load.py --port COM6 sweep --variants base simd     (only what the bitstream runs,
   e.g. set_isa.py im; see README.md for which variants each configuration runs)
  (--seconds runs each program once with ITERS=1 to get its cycles, then picks ITERS so the
   measured window lasts that long at --clk-mhz, default 27; or give a fixed --iters)
  python3 tools/fpga_load.py frame build/core/corejson/insn.bin out.bin     (no serial port)
Builds use build.sh with RUNNER=core. On Windows, build.sh runs inside WSL (--wsl-bench gives
the bench directory's WSL path). Needs pyserial (pip install pyserial) for the serial commands.
"""
import argparse, csv, math, os, re, struct, subprocess, sys, time

BENCH = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TARGETS = ["corejson", "picohttpparser"]


def frame(image):
    image += bytes((-len(image)) % 4)
    words = struct.unpack("<%dI" % (len(image) // 4), image)
    if not 0 < len(words) <= 8192:
        raise ValueError("image must be 1..8192 words (32 KB), got %d" % len(words))
    return b"RVLD" + struct.pack("<I", len(words)) + image + struct.pack("<I", sum(words) & 0xFFFFFFFF)


def bench_conf(target, key, default):
    text = open(os.path.join(BENCH, "targets", target, "bench.conf")).read()
    m = re.search(r'^%s="?([^"\n]*)"?' % key, text, re.M)
    return m.group(1) if m else default


def payloads(target):
    return sorted(f for f in os.listdir(os.path.join(BENCH, "targets", target)) if f.startswith("payload"))


def build(target, variant, payload, iters, wsl_bench):
    extra = "-DITERS=%d" % iters
    env = "RUNNER=core PAYLOAD=%s EXTRA='%s'" % (payload, extra)
    # ~/riscv/bin first: a non-interactive WSL shell skips ~/.bashrc and would find
    # /usr/bin's older riscv64-unknown-elf-gcc, which compiles different code.
    cmd = 'export PATH="$HOME/riscv/bin:$PATH" && cd %s && %s bash build.sh %s %s >/dev/null && cat build/core/%s/%s.bin' % (
        wsl_bench if os.name == "nt" else BENCH, env, target, variant, target, variant)
    argv = ["wsl", "bash", "-lc", cmd] if os.name == "nt" else ["bash", "-c", cmd]
    out = subprocess.run(argv, capture_output=True)
    if out.returncode != 0:
        raise RuntimeError("build failed: %s %s %s\n%s" % (target, variant, payload, out.stderr.decode(errors="replace")))
    return out.stdout


class Link:
    def __init__(self, port, baud):
        try:
            import serial
        except ImportError:
            sys.exit("pyserial is needed: pip install pyserial")
        print("opening %s ..." % port, flush=True)
        self.ser = serial.Serial()
        self.ser.port, self.ser.baudrate, self.ser.timeout, self.ser.write_timeout = port, baud, 0.1, 10
        self.ser.dtr = False   # on the ESP32-C6's native USB, DTR/RTS changes can reset the chip
        self.ser.rts = False
        try:
            self.ser.open()
        except serial.SerialException as e:
            sys.exit("could not open %s: %s\n(is another program, e.g. an ESP-IDF monitor, using it?)" % (port, e))
        time.sleep(0.2)
        self.ser.reset_input_buffer()
        self.held = []   # RESULT lines that arrived while waiting for something else

    def line(self, timeout):
        end = time.time() + timeout
        buf = b""
        while time.time() < end:
            c = self.ser.read(1)
            if not c:
                continue
            if c == b"\n":
                return buf.decode(errors="replace").strip()
            buf += c
        return None

    def wait_for(self, prefixes, timeout):
        for i, l in enumerate(self.held):
            if l.startswith(prefixes):
                return self.held.pop(i)
        end = time.time() + timeout
        while time.time() < end:
            l = self.line(end - time.time())
            if l is None:
                break
            if l.startswith(prefixes):
                return l
            if l.startswith("RESULT"):
                # a short program can finish and print its result before the ESP32 says LOAD OK
                self.held.append(l)
            elif l:
                print("  ", l)
        return None

    def load(self, image):
        data = frame(image)
        print("sending %d bytes ..." % len(data), flush=True)
        self.ser.write(b"\n")              # ends any partial line the ESP32 is holding
        time.sleep(0.1)
        self.ser.reset_input_buffer()
        self.held.clear()
        self.ser.write(b"LOAD %d\n" % len(data))
        self.ser.write(data)
        reply = self.wait_for(("LOAD ",), 10 + len(data) / 5000)
        if reply is None:
            raise RuntimeError("no reply from the ESP32 (wrong port, or its firmware isn't running?)")
        if reply != "LOAD OK":
            raise RuntimeError("load failed: %s" % reply)
        print("loaded, waiting for the result ...", flush=True)


def parse_result(line):
    fields = line.split()
    r = {"target": fields[1], "variant": fields[2], "payload": fields[3]}
    for f in fields[4:]:
        if "=" in f:
            k, v = f.split("=", 1)
            r[k] = v
    return r


def run_once(link, target, variant, payload, iters, wsl_bench, timeout):
    print("building %s %s %s (ITERS=%d) ..." % (target, variant, payload, iters), flush=True)
    link.load(build(target, variant, payload, iters, wsl_bench))
    line = link.wait_for(("RESULT",), timeout)
    if line is None:
        raise RuntimeError("no RESULT line within %d s" % timeout)
    return parse_result(line)


def iters_for(cycles_one, seconds, clk_mhz):
    """ITERS that makes the measured window about `seconds` long at clk_mhz."""
    return max(1, math.ceil(seconds * clk_mhz * 1e6 / max(1, cycles_one)))


def run_one(link, target, variant, payload, iters, wsl_bench, timeout, seconds=None, clk_mhz=27.0):
    """With seconds, first run ITERS=1 to get the cycles of one run, then pick ITERS for that window."""
    if seconds:
        probe = run_once(link, target, variant, payload, 1, wsl_bench, timeout)
        if probe.get("pass") != "1":
            return probe
        iters = iters_for(int(probe["cycles"]), seconds, clk_mhz)
        timeout = max(timeout, 3 * seconds + 30)
    return run_once(link, target, variant, payload, iters, wsl_bench, timeout)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--port", help="the ESP32's serial port, e.g. COM6 or /dev/ttyACM0")
    p.add_argument("--baud", type=int, default=115200, help="ESP32 console baud rate (default 115200)")
    p.add_argument("--wsl-bench", default="/home/mirnim/documents/coding/riscv_coding/bench",
                   help="WSL path of the bench directory (used on Windows)")
    p.add_argument("--timeout", type=float, default=60, help="seconds to wait for each RESULT line")
    sub = p.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("frame"); s.add_argument("image"); s.add_argument("out")
    s = sub.add_parser("load"); s.add_argument("image")
    run_p = sub.add_parser("run"); run_p.add_argument("target"); run_p.add_argument("variant"); run_p.add_argument("payload")
    sweep_p = sub.add_parser("sweep")
    sweep_p.add_argument("--targets", nargs="*", default=TARGETS); sweep_p.add_argument("--csv", default="fpga_results.csv")
    sweep_p.add_argument("--variants", nargs="*",
                         help="only these variants (default: each target's VARIANTS). A bitstream without some "
                              "instructions can't run the variants that use them: e.g. on set_isa.py tcor, use "
                              "--variants insn-tcor")
    for s in (run_p, sweep_p):
        s.add_argument("--iters", type=int, default=1, help="iterations of the timed loop (ignored with --seconds)")
        s.add_argument("--seconds", type=float,
                       help="pick ITERS so each measured window lasts about this long (a 1-iteration run first gives the cycles)")
        s.add_argument("--clk-mhz", type=float, default=27.0, help="the FPGA's real clock, for --seconds (default 27)")
    a = p.parse_args()

    if a.cmd == "frame":
        open(a.out, "wb").write(frame(open(a.image, "rb").read()))
        return
    if not a.port:
        sys.exit("--port is needed")
    link = Link(a.port, a.baud)
    if a.cmd == "load":
        link.load(open(a.image, "rb").read())
        print(link.wait_for(("RESULT",), a.timeout))
    elif a.cmd == "run":
        print(run_one(link, a.target, a.variant, a.payload, a.iters, a.wsl_bench, a.timeout, a.seconds, a.clk_mhz))
    else:
        keys = ["target", "variant", "payload", "pass", "cycles", "iters", "window_ms", "avg_mW", "idle_mW", "samples"]
        with open(a.csv, "w", newline="", encoding="utf-8") as f:
            w = csv.DictWriter(f, fieldnames=keys, extrasaction="ignore")
            w.writeheader()
            for t in a.targets:
                for v in bench_conf(t, "VARIANTS", "base b simd insn insn-tcor insn-utf8").split():
                    if a.variants and v not in a.variants:
                        continue
                    for pl in payloads(t):
                        try:
                            r = run_one(link, t, v, pl, a.iters, a.wsl_bench, a.timeout, a.seconds, a.clk_mhz)
                        except RuntimeError as e:
                            print("FAILED %s %s %s: %s" % (t, v, pl, e))
                            continue
                        print(" ".join("%s=%s" % (k, r.get(k, "")) for k in keys))
                        w.writerow(r)
                        f.flush()


if __name__ == "__main__":
    main()
