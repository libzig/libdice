# API Stability

## Current Status: Pre-1.0 (v0.0.3)

libdice is in active development. The API may change between minor versions.

## Stable Surface

The following types and functions are considered stable and will not change
without a major version bump:

### Core Types
- `Agent` — ICE agent lifecycle management
- `Stream` — Per-stream state and credentials
- `Component` — Per-component state machine
- `Candidate` — ICE candidate representation and priority computation
- `CandidateType` — host, srflx, relay, prflx

### Runtime
- `IceRuntime` — Global ICE orchestration
- `IceUdpRuntimeBridge` — Main UDP I/O integration

### Protocol
- STUN message encode/decode (`protocol.stun.*`)
- TURN request/response builders (`protocol.stun.usage_turn.*`)
- Transaction ID matching (`protocol.stun.transaction.*`)

## Unstable Surface

The following may change before 1.0:

- Feature flag names and defaults (`build_options`)
- Internal checklist ordering details
- Timer wheel internals
- Consent probe intervals and thresholds
- TURN TCP client reconnection behavior
- Event dispatch callback signatures

## Versioning Policy

- **0.0.x** — Patch releases. Bug fixes only. No API changes.
- **0.x.0** — Minor releases. May add new APIs. May change unstable surface.
- **x.0.0** — Major releases. May change stable surface.

Pin your dependency to an exact version in `build.zig.zon` and test before
upgrading.
