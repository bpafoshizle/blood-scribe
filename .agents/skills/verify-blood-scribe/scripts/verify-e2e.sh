#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
cd "$ROOT"

export PATH="$HOME/.blood/bin:$PATH"

RUN_DOCKER=0
if [ "${1:-}" = "--docker" ]; then
  RUN_DOCKER=1
fi

STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
EVIDENCE_DIR="$ROOT/.verify-artifacts/$STAMP"
OUT_DIR="$EVIDENCE_DIR/out"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/blood-scribe-verify.XXXXXX")"
SERVER_PID=""

cleanup() {
  local rc=$?
  if [ -n "$SERVER_PID" ] && kill -0 "$SERVER_PID" 2>/dev/null; then
    kill -TERM "$SERVER_PID" 2>/dev/null || true
    wait "$SERVER_PID" 2>/dev/null || true
  fi
  rm -rf "$TMP_DIR"
  exit "$rc"
}
trap cleanup EXIT

mkdir -p "$OUT_DIR"

echo "[verify] 1/4 Doctor & build release binary"
blood --version
blood check --all-errors
blood lint src/
blood test
blood build blood_scribe.main --release -o "$ROOT/blood-scribe"

echo "[verify] 2/4 Drive CLI gen-fixture + replay (opus & pcm_s16le)"
"$ROOT/blood-scribe" gen-fixture "$TMP_DIR/sample.opusfix" --codec opus
STT_BACKEND=mock "$ROOT/blood-scribe" replay "$TMP_DIR/sample.opusfix" > "$EVIDENCE_DIR/replay-opus.md"
grep -q "type: voice-transcript" "$EVIDENCE_DIR/replay-opus.md"
grep -q "Alice" "$EVIDENCE_DIR/replay-opus.md"
grep -q "Bob" "$EVIDENCE_DIR/replay-opus.md"

"$ROOT/blood-scribe" gen-fixture "$TMP_DIR/sample.pcmfix" --codec pcm_s16le
STT_BACKEND=mock "$ROOT/blood-scribe" replay "$TMP_DIR/sample.pcmfix" > "$EVIDENCE_DIR/replay-pcm.md"
grep -q "type: voice-transcript" "$EVIDENCE_DIR/replay-pcm.md"

echo "[verify] 3/4 Drive live TCP serve (auth rejection, ping/pong, multi-speaker Opus, FileDirSink)"
STT_BACKEND=mock \
BLOOD_SCRIBE_AUTH_TOKEN="verify-secret" \
BLOOD_SCRIBE_OUTPUT_DIR="$OUT_DIR" \
"$ROOT/blood-scribe" serve --bind 127.0.0.1:0 > "$EVIDENCE_DIR/server.log" 2>&1 &
SERVER_PID=$!

PORT=""
for _ in $(seq 1 50); do
  if [ -f "$EVIDENCE_DIR/server.log" ]; then
    PORT="$(sed -n 's/.*listening on 127\.0\.0\.1:\([0-9][0-9]*\).*/\1/p' "$EVIDENCE_DIR/server.log" | head -n 1 || true)"
    [ -n "$PORT" ] && break
  fi
  sleep 0.1
done
[ -n "$PORT" ] || { echo "Server failed to print listening port:" >&2; cat "$EVIDENCE_DIR/server.log" >&2; exit 1; }
echo "[verify] server ready on 127.0.0.1:$PORT (pid=$SERVER_PID)"

python3 - "$PORT" "$TMP_DIR/sample.opusfix" "$EVIDENCE_DIR/tcp-session-result.json" "$OUT_DIR" <<'PY'
import json, os, socket, struct, sys

port = int(sys.argv[1])
fixture_path = sys.argv[2]
result_out = sys.argv[3]
out_dir = sys.argv[4]

def send_frame(sock, msg_type, payload):
    sock.sendall(struct.pack(">IB", 1 + len(payload), msg_type) + payload)

def recv_exact(sock, n):
    buf = bytearray()
    while len(buf) < n:
        chunk = sock.recv(n - len(buf))
        if not chunk:
            raise EOFError("unexpected EOF")
        buf.extend(chunk)
    return bytes(buf)

def recv_frame(sock):
    (flen,) = struct.unpack(">I", recv_exact(sock, 4))
    body = recv_exact(sock, flen)
    return body[0], body[1:]

# 1. Unauthorized token must fail closed with 0x84 error
with socket.create_connection(("127.0.0.1", port), timeout=5) as s:
    start = json.dumps({
        "protocol_version": 1, "auth_token": "wrong", "session_id": "bad-auth",
        "source": "verify", "title": "bad", "codec": "opus", "sample_rate": 48000, "channels": 2
    }).encode()
    send_frame(s, 0x01, start)
    t, p = recv_frame(s)
    assert t == 0x84, f"expected error 0x84, got {hex(t)}"
    err = json.loads(p)
    assert err["code"] == "unauthorized" and err["fatal"] is True

# 2. Authorized multi-speaker Opus session
with open(fixture_path, "rb") as f:
    raw = f.read()

pos = 0
frames = []
while pos < len(raw):
    (flen,) = struct.unpack(">I", raw[pos:pos+4])
    body = raw[pos+4:pos+4+flen]
    frames.append((body[0], body[1:]))
    pos += 4 + flen

session_id = "verify-e2e-session"
with socket.create_connection(("127.0.0.1", port), timeout=10) as s:
    send_frame(s, 0x01, json.dumps({
        "protocol_version": 1, "auth_token": "verify-secret", "session_id": session_id,
        "source": "verify-cli", "title": "e2e-room", "codec": "opus", "sample_rate": 48000, "channels": 2
    }).encode())
    t, p = recv_frame(s)
    assert t == 0x81 and json.loads(p)["session_id"] == session_id

    send_frame(s, 0x06, json.dumps({"ts_ms": 9999}).encode())
    t, p = recv_frame(s)
    assert t == 0x86 and json.loads(p)["ts_ms"] == 9999

    for ft, fp in frames:
        if ft in (0x02, 0x03, 0x04):
            send_frame(s, ft, fp)

    send_frame(s, 0x05, json.dumps({"session_id": session_id, "reason": "verify_done"}).encode())
    segments = []
    result = None
    while result is None:
        t, p = recv_frame(s)
        if t == 0x82:
            segments.append(json.loads(p))
        elif t == 0x83:
            result = json.loads(p)
        else:
            raise AssertionError(f"unexpected frame {hex(t)}: {p}")

assert result["utterance_count"] >= 2, result
assert len(segments) >= 2, segments
assert "type: voice-transcript" in result["markdown"]
with open(result_out, "w") as out:
    json.dump({"result": result, "live_segments": segments}, out, indent=2)

saved = os.path.join(out_dir, f"{session_id}.md")
assert os.path.isfile(saved), f"missing FileDirSink output: {saved}"
assert open(saved).read() == result["markdown"]
print(f"[verify] TCP session OK: utterances={result['utterance_count']} live_segments={len(segments)} speakers={result['speakers']}")
PY

# Verify graceful SIGTERM exit 0
kill -TERM "$SERVER_PID"
wait "$SERVER_PID"
SERVER_PID=""
echo "[verify] server exited cleanly on SIGTERM"

if [ "$RUN_DOCKER" -eq 1 ]; then
  echo "[verify] 4/4 Build & smoke-test linux/arm64 Pi 4-safe container"
  docker build --platform linux/arm64 -t blood-scribe:verify-arm64 "$ROOT"
  docker run --rm --platform linux/arm64 -e STT_BACKEND=mock --entrypoint /bin/sh blood-scribe:verify-arm64 -c '
    /usr/local/bin/blood-scribe gen-fixture /tmp/c.opusfix --codec opus &&
    /usr/local/bin/blood-scribe replay /tmp/c.opusfix
  ' > "$EVIDENCE_DIR/docker-arm64-replay.md"
  grep -q "type: voice-transcript" "$EVIDENCE_DIR/docker-arm64-replay.md"
  docker rmi blood-scribe:verify-arm64 >/dev/null
else
  echo "[verify] 4/4 Docker arm64 check skipped (pass --docker to run)"
fi

echo "[verify] PASS — proof artifacts preserved at: $EVIDENCE_DIR"
