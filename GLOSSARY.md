# Domain Glossary

Canonical terms for the multi-stream speech transcription domain.

## Core Entities

- **Recording Session**: A bounded multi-participant audio capture identified by a unique session identifier, a human-readable title, a source label, an audio codec specification, and start/end timestamps.
- **Speaker Track**: A single participant's logical audio stream within a Recording Session, identified by a stable speaker identifier and associated with a display name.
- **Audio Frame**: A single timestamped, sequenced unit of encoded or raw audio belonging to one Speaker Track.
- **Utterance**: A contiguous span of speech isolated from a single Speaker Track after silence detection, energy gating, and duration bounds have been applied.
- **Transcript Segment**: The transcribed text produced from a single Utterance, carrying speaker attribution, start and end timestamps, and sequence metadata.
- **Transcript Artifact**: The finalized, speaker-attributed, chronologically ordered transcript document produced when a Recording Session ends.

## Pipeline Roles

- **Ingest Adapter**: A boundary component that accepts Recording Session metadata and Audio Frames from an external capture source or replay medium.
- **Codec Decoder**: A component that converts raw Audio Frame payloads into normalized mono linear PCM audio.
- **Utterance Segmenter**: A component that accumulates normalized audio per Speaker Track and emits discrete Utterances based on silence intervals, signal energy, and duration limits.
- **STT Backend**: A speech-to-text transcription component that converts an Utterance into an optional Transcript Segment while filtering non-speech and hallucinated outputs.
- **Output Formatter**: A component that orders, merges, and renders Transcript Segments and session metadata into a Transcript Artifact.
- **Output Sink**: A destination that delivers or persists a completed Transcript Artifact.
