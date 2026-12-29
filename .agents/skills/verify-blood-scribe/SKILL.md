---
name: verify-blood-scribe
description: Drive and prove the real blood-scribe binary (CLI fixture replay, live framed TCP ingest server, auth enforcement, FileDirSink, and Pi 4 ARMv8.0-A container build). Use after editing wire framing, Opus/PCM codecs, segmentation, STT HTTP/failover, Markdown formatting, or Docker/CI builds.
---

# Verify `blood-scribe`

Scripted end-to-end verification for the standalone `blood-scribe` transcription engine (CLI + framed TCP server). Every check drives the real compiled binary—never internal test setters—and leaves timestamped proof artifacts under `.verify-artifacts/`.

## Launch

Build the release binary once and ensure `blood` (`0.0.26`) is on `PATH`:

```sh
export PATH="$HOME/.blood/bin:$PATH"
blood pkg fetch
blood check --all-errors && blood lint && blood test
blood build --release -o ./blood-scribe
```

Start an isolated server instance on an ephemeral port (`127.0.0.1:0`) with deterministic offline STT and a temporary output directory so multiple instances can run side by side without port or file collisions:

```sh
STT_BACKEND=mock \
BLOOD_SCRIBE_AUTH_TOKEN=verify-secret \
BLOOD_SCRIBE_OUTPUT_DIR=.verify-artifacts/out \
./blood-scribe serve --bind 127.0.0.1:0
```

**Ready signal:** stdout prints `blood-scribe listening on 127.0.0.1:<PORT>`. Parse `<PORT>` from that line before connecting; do not hardcode `:7474`.

## Doctor

Read-only check before driving:

```sh
export PATH="$HOME/.blood/bin:$PATH"
blood --version                        # expects: blood 0.0.26 (...)
test -x ./blood-scribe                 # release binary exists and is executable
otool -L ./blood-scribe 2>/dev/null || ldd ./blood-scribe   # confirms libopus + libcurl linked
```

## Drive

Run the bundled executable verifier to exercise all primary user surfaces (CLI `gen-fixture` + `replay` for both `opus` and `pcm_s16le`, live TCP `serve` auth rejection, `ping`/`pong`, multi-speaker Opus streaming, `segment_ready`, `session_result`, `FileDirSink` write, and clean `SIGTERM` shutdown):

```sh
.agents/skills/verify-blood-scribe/scripts/verify-e2e.sh
```

Add `--docker` to also build the `linux/arm64` image (`BLOOD_CPU=generic`), confirm the `objdump` zero-`dotprod` / zero-unguarded-LSE gate passes, and run an in-container Opus fixture replay:

```sh
.agents/skills/verify-blood-scribe/scripts/verify-e2e.sh --docker
```

See the feature map in [`features/README.md`](features/README.md) for per-surface acceptance criteria.

## Evidence

Proof artifacts are written to `.verify-artifacts/<timestamp>/` (gitignored) and survive teardown:
- `replay-opus.md` and `replay-pcm.md`: CLI fixture Markdown outputs (Obsidian YAML frontmatter + chronological speaker lines).
- `tcp-session-result.json`: full decoded `0x83 session_result` payload from the live TCP server.
- `out/<session_id>.md`: side-effect file written by `FileDirSink` (`BLOOD_SCRIBE_OUTPUT_DIR`).
- `server.log`: stdout/stderr from the spawned `blood-scribe serve` process confirming readiness and clean `SIGTERM` exit (`0`).

Proof standards:
- Drive the real `./blood-scribe` binary over real TCP sockets and real `libopus`-encoded fixtures (`STT_BACKEND=mock` isolates only the external STT HTTP API boundary; live `libcurl` multipart + failover is covered by `blood test` against a loopback HTTP server).
- Verify side effects (`out/<session_id>.md` exists and matches `session_result.markdown`, unauthorized token returns `0x84 error` with `code: "unauthorized"`, server exits `0` on `SIGTERM`).

## Cleanup

`verify-e2e.sh` traps `EXIT` to send `SIGTERM` strictly to the specific `$SERVER_PID` it spawned and removes only its temporary fixture scratch files—never kills by process name and never deletes `.verify-artifacts/<timestamp>/`.

## Helpers

- [`scripts/verify-e2e.sh`](scripts/verify-e2e.sh) — executable end-to-end driver (`--docker` optional).
- [`features/README.md`](features/README.md) — feature verification map.
