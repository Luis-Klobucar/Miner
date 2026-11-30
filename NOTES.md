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

### 2026-11-30 — GATE 1 decision: **GO** (Phase 2 may start)
spec-researcher delivered `research/SPEC.md` (597 lines, cites pearl master@94aaa613, fp8-scheme@9785d90b, pips).
Lead spot-checked the load-bearing citations directly in the clones:
- `zk-pow/src/v4/api/public_params.rs:148-223` — `enum Device { H100=0, B200=1 }`; methods only return numeric
  constants (delta, window bits 13/25, strip gains). Fails closed on other bytes. ✔
- `node/zkpow/miner_v4.go:19-31` — upstream's own CPU miner: "Device selects the **emulated** device: 0 = H100, 1 = B200". ✔
- `node/blockchain/solve.go` — regtest `generate` mines device 0 on CPU. ✔
- `git grep -i attest|nvml|gpu_uuid|spdm|confidential` over zk-pow/node/miner/py-pearl-mining → only a docstring about a
  recursive ZK circuit. No signature/key slot in `CertificateV4`. ✔
- fp8-scheme `miner/miner-base/tests/test_protocol.py:84-87` — official miner refuses sm_89 (client-side, not consensus). ✔
- pips `pip3_update_2609:PIPS/pip-0003.md:31,109` — "the miner is required to declare the hardware it uses in advance,
  and both the miner and the verifier follow a specific computation on the declared hardware"; "Hardware is therefore
  whitelisted ... the miner is also restricted to a specific computation". ✔

Decision:
1. `device` is a **numerics profile**, no attestation → not a STOP.
2. Rules are specified as **executable code**: Rust plain verifier `zk-pow/src/v4/api/` = CPU oracle (+ `cpu_b.rs`
   AVX-512 bit-exact atom). Whitepaper (normative per PIP) unreachable → code is the spec. Sufficient to emulate.
3. Fork status: mainnet unscheduled (master rejects V4); **testnet live since block 67415 (2026-11-17)**; regtest V4
   from height 1 → Phase 4 can run on regtest locally and on public testnet.
4. **Policy flag carried to Gate 4 (user decision, not a blocker for Phases 2–3):** PIP text frames `device` as a
   hardware declaration + "whitelist"; reading in context, the purpose is that verifier and miner follow one specified
   computation, and upstream itself emulates on CPU and maps non-B200 silicon (RTX 50/SM120) to device 1. Still, the
   official miner deliberately excludes Ada. Before any mainnet use, recommend asking upstream publicly.
5. Corrections to the mission brief: per-row scales are NOT in the certificate (verifier recomputes them); inputs are a
   committed "FP10" (int8 + BF16 scale per 8), not raw BF16; default branch is `master`.
6. Architecture implication: certificates carry a ZK proof generated on CPU by `pearl-gateway` ("gigabytes per proof").
   Our miner should emit `PlainProofV4` to the official gateway (JSON-RPC `submitPlainProof`) — no need to reimplement
   proving. RAM budget on user's 32 GB host to be checked in Phase 4.

Profile choice (hypothesis, to be settled by a hardware probe at Phase 3 start): implement **both** profiles in the
CPU reference (cheap). Prior favours device 0 (H100): its atom is a 32-product group with a 14-bit window and
promotion every 128 products — same shape as Ada `mma.sync.m16n8k32.e4m3` + software promotion, *if* Ada's FP8
datapath truncates like Hopper's. Unverified; needs crafted-vector probes on the 4070.

### 2026-11-30 — Phase 2 start
- Spawn `kernel-engineer` (CPU reference, both profiles, vs unmodified upstream oracle, ≥100k cases).
- Spawn `verifier-skeptic` in parallel (independent): re-check SPEC.md numerics against source; build the
  unmodified-verifier harness + edge-case fuzz corpus. Firewalled from kernel-engineer's reasoning.

### 2026-11-30 — User instruction: stop the agents if it looks like we won't figure it out
Kill criteria the lead will apply (any one → stop agents, write REPORT.md with findings so far):
- K1 (Phase 2): upstream zk-pow can't be built/used as an oracle in this container without system installs the user declines.
- K2 (Phase 2): CPU reference still has unexplained mismatches vs the unmodified oracle after the engineer's first full pass
  + one root-cause iteration, OR the skeptic finds the numerics depend on something not in the code (e.g. hidden data).
- K3 (Phase 3, first step): Ada `mma.sync.m16n8k32.e4m3` probe matches neither profile AND the best emulation path
  (INT8-IMMA / CUDA-core) projects below ~10–15% of native-FP8 throughput → no point continuing to Phase 4.
- K4 (any time): spec/consensus changes upstream that invalidate the approach, or evidence of attestation.
Status at time of instruction: both Phase-2 agents ~minutes in (worktrees created, upstream building). No signal yet.

### 2026-11-30 — PAUSED by user
- User: "stop them for now, I will tell you when to continue". Both Phase-2 agents stopped early (setup stage).
- State at pause:
  - kernel-engineer: had created worktree `/home/user/work/engineer/pearl`; no files under `miner/` yet.
  - verifier-skeptic: worktree `/home/user/work/skeptic/pearl` (upstream build started), partial oracle hook in
    `verify/oracle/` (forwarder-only shim + `install_hook.sh` + `check_upstream_pristine.sh`; reviewed, benign). No
    SPEC_REVIEW, fuzz corpus or diff runner yet.
- Gate 2 NOT reached. Resume = restart both Phase-2 agents with the same prompts (they can reuse the worktrees).
  Note: `/home/user/work` and `/home/user/upstream` live outside the repo and vanish if the container is reclaimed;
  re-clone per "Environment facts" above.
