# NOTES — decision log (lead)

Mission: Pearl (PRL) FP8 (PIP-3) miner for RTX 40-series (Ada, sm_89). Gated phases; see README of mission in chat.

## Inputs from user
- [x] GPU: RTX 4070 (AD104, sm_89; 12 GB VRAM per NVIDIA spec — confirm with `nvidia-smi`). Host RAM 32 GB DDR5. (2026-11-30)
- [x] Electricity: free → Gate 3 economics = PRL/day only (CHF/day from PRL price, power cost 0).
      Efficiency (hash/W) still reported for reference, but it is not the deciding metric.
- [x] Baseline: ~130 TH/s on current INT7 algo, overclocked, SRBMiner. (Units as reported by user/pool.)
      Note: our benchmarks must state clocks used; we will NOT touch clocks/power ourselves (ground rule).
- [x] Driver 617.42 (Windows; supports CUDA ≤ 13.4). nvcc 13.5. ComfyUI has its own PyTorch 2.14.1 + CUDA 13.0
      runtime — leave it alone; our build must not touch it.
      **Decision:** toolkit (13.5) is newer than the driver's CUDA level (13.4). Build SASS for sm_89 explicitly
      (`-gencode arch=compute_89,code=sm_89`), don't rely on PTX JIT (13.5 PTX won't JIT on a 13.4 driver).
      Same major version → minor-version compatibility should cover the runtime; verify at first build. If it
      bites, use a 13.4 toolkit side-by-side (ask user before installing) rather than updating the driver.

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
