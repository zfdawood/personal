#!/usr/bin/env python3
"""Live captions: speech → text, on this machine, as JSON lines on stdout.

    captions.py [--source out|mic|both] [--model DIR] [--threads N] [--target NODE]

    out    what the computer plays (the default sink's monitor): calls, videos
    mic    the default microphone: people in the room
    both   each on its own stream, so two voices never garble one line

Quickshell (Captions.qml) runs this while captions are on and reads, one JSON
object per line:
    {"type": "ready"}
    {"type": "text", "src": "out", "text": "So the plan is", "final": false}
    {"type": "text", "src": "out", "text": "So the plan is to ship.", "final": true}
    {"type": "error", "src": "mic", "message": "…"}

A line stays "final": false while the model may still revise it, and becomes
final at a pause (an endpoint), when the next line starts. Audio comes from
pw-record at 16 kHz mono float32; nothing is written to disk or sent anywhere.

The model is NVIDIA's Nemotron streaming 0.6B (int8, via sherpa-onnx), picked
by measurement: lowest error on conversational speech of the three streaming
English models sherpa-onnx ships, punctuated and cased, and about 0.17× real
time on two CPU threads. `make captions` installs it.
"""
import argparse, json, os, queue, signal, subprocess, sys, threading, time
from pathlib import Path

DATA = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "cozy-archive/captions"
RATE = 16000
CHUNK = RATE // 10                     # 100 ms
SOURCES = {
    # stream.capture.sink: record what the default sink plays, not a mic.
    "out": ["-P", "{ stream.capture.sink = true }"],
    "mic": [],
}


def emit(**msg):
    sys.stdout.write(json.dumps(msg) + "\n")
    sys.stdout.flush()


def recorder(src, q, procs, target=None):
    """Read 100 ms chunks of float32 from pw-record into q as (src, bytes)."""
    cmd = ["pw-record", "--raw", "--rate", str(RATE), "--channels", "1",
           "--format", "f32", *SOURCES[src], *(["--target", target] if target else []), "-"]
    try:
        p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    except FileNotFoundError:
        q.put((src, None, "pw-record not found (install pipewire)"))
        return
    procs.append(p)
    need = CHUNK * 4
    while True:
        b = p.stdout.read(need)
        if not b:
            q.put((src, None, "audio stopped" if src == "out" else "no microphone found"))
            return
        q.put((src, b, None))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--source", choices=["out", "mic", "both"], default="out")
    ap.add_argument("--model", type=Path, default=DATA / "model")
    ap.add_argument("--threads", type=int, default=2)
    ap.add_argument("--target", help="a PipeWire node to record instead of the default (one source only)")
    a = ap.parse_args()

    try:
        import numpy as np
        import sherpa_onnx
    except ImportError:
        emit(type="error", src="", message="captions aren't installed: run make captions")
        return 1
    m = a.model
    if not (m / "tokens.txt").exists():
        emit(type="error", src="", message=f"no model in {m}: run make captions")
        return 1
    pick = lambda stem: str(next(m.glob(stem + "*.onnx")))
    rec = sherpa_onnx.OnlineRecognizer.from_transducer(
        tokens=str(m / "tokens.txt"), encoder=pick("encoder"),
        decoder=pick("decoder"), joiner=pick("joiner"),
        num_threads=a.threads,
        # Endpoints end a caption line: 0.8 s of quiet after speech, or 12 s of
        # unbroken talk (a line long enough to read, short enough to fit).
        enable_endpoint_detection=True,
        rule1_min_trailing_silence=2.4,
        rule2_min_trailing_silence=0.8,
        rule3_min_utterance_length=12.0,
    )

    srcs = ["out", "mic"] if a.source == "both" else [a.source]
    q, procs = queue.Queue(), []
    stop = lambda *_: (any(p.kill() for p in procs), sys.exit(0))
    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)

    streams, shown, last_data = {}, {}, {}
    for s in srcs:
        streams[s], shown[s], last_data[s] = rec.create_stream(), "", time.monotonic()
        threading.Thread(target=recorder, args=(s, q, procs, a.target), daemon=True).start()
    emit(type="ready")

    live = set(srcs)
    while live:
        try:
            src, b, err = q.get(timeout=1.0)
        except queue.Empty:
            # A mic with no default source gives no bytes at all: say so
            # rather than show an empty strip.
            for s in list(live):
                if time.monotonic() - last_data[s] > 3:
                    emit(type="error", src=s, message="no audio from " +
                         ("the speakers" if s == "out" else "the microphone"))
                    last_data[s] = float("inf")
            continue
        if err:
            emit(type="error", src=src, message=err)
            live.discard(src)
            continue
        last_data[src] = time.monotonic()
        st = streams[src]
        st.accept_waveform(RATE, np.frombuffer(b, dtype=np.float32))
        while rec.is_ready(st):
            rec.decode_stream(st)
        text = rec.get_result(st).strip()
        if rec.is_endpoint(st):
            if text:
                emit(type="text", src=src, text=text, final=True)
            rec.reset(st)
            shown[src] = ""
        elif text != shown[src]:
            emit(type="text", src=src, text=text, final=False)
            shown[src] = text
    return 1


if __name__ == "__main__":
    sys.exit(main())
