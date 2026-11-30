# NOTES — decision log (lead)

Mission: Pearl (PRL) FP8 (PIP-3) miner for RTX 40-series (Ada, sm_89). Gated phases; see README of mission in chat.

## Open inputs from user (needed by Gate 3, not before)
- [ ] Exact GPU model + VRAM
- [ ] NVIDIA driver version, CUDA toolkit version
- [ ] Swiss power price (CHF/kWh)
- [ ] Current SRBMiner INT7 hashrate + wall power on this card (for the economics baseline)

## Environment facts
- 2026-11-30: Lead runs in a cloud Linux container (4 CPU, 15 GB RAM). **No GPU, no nvcc here.**
  Phases 1–2 (research, CPU reference, verifier fuzzing) can run here. Phase 3+ (CUDA sm_89
  kernel, benchmarks, testnet mining) needs the user's machine or a rented Ada GPU — ask first.
- Upstream clones (read-only, not committed): `/home/user/upstream/pips` (incl. branch
  `pip3_update_2609`), `/home/user/upstream/pearl` (main @ 94aaa613, plus branch `fp8-scheme` @ 9785d90b).
- Notable upstream commit on main: `78adf84e fix(wire): keep protocol version 2 until mainnet schedules FP8 (#552)`
  → suggests FP8 code is merged but not yet scheduled on mainnet. To be verified by spec-researcher.

## Log
### 2026-11-30 — Phase 1 start
- Repo was empty. Created NOTES.md. Cloned upstream sources.
- Spawned `spec-researcher` (read-only) → deliverable `research/SPEC.md`.
