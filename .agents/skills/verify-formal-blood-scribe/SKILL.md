---
name: verify-formal-blood-scribe
description: Run and maintain Blood pkg/verify formal verification proofs for blood-scribe (exhaustive finite-state model checking, temporal liveness, direct-code conformance of UtteranceSegmenter, mutation gates, and property-based wire framing proofs). Use whenever editing src/segmenter.blood, src/wire.blood, or Recording Session flush/splitting invariants.
---

# Formal Verification: `blood-scribe` (`pkg/verify`)

Uses Blood `0.0.26`'s native `pkg/verify` model checker and property-based shrinker to formally verify the two highest-risk pure state/parser invariants in `blood-scribe` directly against production code—no external TLA+ installation and no hand-maintained model drift.

## Coverage Record

| Property | Plain-English Promise & Harm Prevented | Tool & Mechanism | Covered Production Code | Proof File |
|---|---|---|---|---|
| **Segmenter lifecycle safety & liveness** | Leading silence never opens a Speaker Track buffer; open buffers never exceed `max_utterance_ms` or `silence_ms` hang-time; `SessionEnd` leaves zero pending samples; every open voiced buffer eventually flushes/emits with monotonic `seq` (prevents silent utterance loss, stuck buffers, and runaway RAM). | `verify.Model` + `Spec.explore` (exhaustive BFS -> `Proof.Proved`) + `Spec.liveness` (`LeadsTo(HasPending ~> EmptyBuffer)` under weak fairness) + **`Spec.conform`** directly replaying every reachable edge against real `UtteranceSegmenter` + `verify.breaks` mutation gates + `Spec.render_statechart` Mermaid diagram | [`src/segmenter.blood`](../../../../src/segmenter.blood) (`UtteranceSegmenter.push_pcm`, `on_speaker_silence`, `flush_all`, `finalize_track`, `pcm_rms`, `samples_duration_ms`) | [`src/formal_verify_tests.blood`](../../../../src/formal_verify_tests.blood) |
| **Binary wire frame & chunk-split roundtrip** | `AudioFrame` big-endian binary encoding and `[u32_be len][u8 type][payload]` framing roundtrip losslessly across arbitrary payloads and arbitrary TCP split boundaries without trapping (prevents silent frame corruption or parser desync). | `verify.property` (200 trials/property with ShortLex shrinking + `bt1_` replay tokens) | [`src/wire.blood`](../../../../src/wire.blood) (`encode_raw_frame`, `try_decode_raw_frame`, `encode_audio_frame_payload`, `decode_audio_frame_payload`) | [`src/formal_verify_tests.blood`](../../../../src/formal_verify_tests.blood) |

- **Tool & pinned version:** Blood `0.0.26`, `verify 0.1.0` (`package.lock` hash `5e39bf1df33b`, `test_deps` only—zero runtime binary overhead).
- **Sync commit:** `d99f41f` (last commit where `src/segmenter.blood` and `src/wire.blood` were confirmed to match `src/formal_verify_tests.blood`).

## Check Whether Your Change Touches Verified Code

```sh
git diff d99f41f..HEAD -- src/segmenter.blood src/wire.blood
```

If that diff is non-empty, you **must** re-run the formal suite below and inspect whether any model or invariant needs updating. Only advance the `Sync commit` SHA above after confirming the model and `RealSegmenterSut` accurately describe the code at the new commit.

## Run the Formal Check

One command (runs in <2 seconds):

```sh
export PATH="$HOME/.blood/bin:$PATH"
blood pkg fetch
blood test src/formal_verify_tests.blood --show-output
```

To print the exact failing trace on a single formal test or replay a `bt1_` property token:

```sh
blood test 'blood_scribe.formal: segmenter exhaustive safety, liveness, code conformance, and statechart' --show-output
```

## Interpreting Results (Real Bug vs. Modeling Error)

- **`segmenter_real_conform ... conform.drift` (or `conform.refused` / `conform.accepted`):** Production `UtteranceSegmenter` disagreed with `SegModel` on the named action (`voiced_frame`, `quiet_frame`, `gap_voiced_frame`, `speaker_silence`, `session_end`).
  - If you did **not** intentionally change segmentation rules, this is a **real bug** in `src/segmenter.blood`—fix the production code, never weaken the invariant.
  - If you **intentionally** changed segmentation behavior (e.g., new split threshold or trailing silence rule), update `SegModel` and `RealSegmenterSut` together, prove the new invariant catches a scratch break, and update the sync commit SHA.
- **`segmenter_lifecycle ... Violated` or `segmenter_liveness ... Violated`:** A safety invariant or `HasPending ~> EmptyBuffer` liveness property failed in the model itself.
- **`verify.assert_all_break` failed (`Survived`):** A planted bug mutant (`skip_end_flush` or `skip_hard_split`) stopped triggering the expected `FailureId`—the specification was accidentally weakened.
- **`wire_*_rt` property failure:** Blood prints a shrunk `bt1_` replay token and minimal failing input; fix `src/wire.blood` and optionally pin the token in `regress: [...]`.

## Verified Scope & Explicit Bounds

- **Proved exhaustively (`Proof.Proved`):** Single-track `UtteranceSegmenter` lifecycle over discrete 200 ms frames with `min_utterance_ms=400`, `silence_ms=400`, `soft_split_ms=600`, `max_utterance_ms=800`, `min_rms=150`, and `emitted_count <= 2`, covering all interleavings of voiced frames, quiet frames, inter-frame timestamp gaps, explicit `speaker_silence`, and `session_end`.
- **Sampled with shrinking (`200` trials each):** `AudioFrame` payloads (`<= 256 B`, `speaker_id <= 32 B`) and raw frame single-split boundaries (`<= 512 B`).
- **Out of scope (covered by integration tests, not formal proof):** OS TCP socket scheduling, `libopus` C FFI internals, `libcurl` TLS/HTTP network failures, and multi-thread OS scheduling inside `PoolTasks`.
- **Maintenance:** After changes to covered files that skipped this check, reconcile the model against `git diff <sync_commit>..HEAD` (or invoke `/maintain-formal-verification-skill`) before moving the sync commit forward.
