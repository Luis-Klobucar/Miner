# Pearl FP8 (PIP-3 / certificate v4) — Specification Digest for an Ada (sm_89) Emulator

Author: `spec-researcher` (read-only). Date: 2026-11-30. All claims cite a source; un-cited sentences are
explicitly marked *(derived)* or *(opinion)*.

## Citation conventions

| Tag | Meaning |
|---|---|
| `M:` | `/home/user/upstream/pearl` branch `master` @ `94aaa613` (2026-11-30). (The task called it `main`; the repo's default branch is `master`.) |
| `F:` | same repo, branch `fp8-scheme` @ `9785d90b` (2026-11-30) |
| `P:` | `/home/user/upstream/pips` branch `main` @ `9dacf7f` (2026-07-30) |
| `PU:` | `/home/user/upstream/pips` branch `pip3_update_2609` @ `103d7ae` (2026-09-22) |

**The `zk-pow/` consensus crate is identical on `M:` and `F:` except `zk-pow/src/v4/api/cpu_b.rs`**
(`git diff --stat master fp8-scheme -- zk-pow` lists only that file). So every `M:zk-pow/...` citation also holds on `F:`.

Web sources (pearl-research-labs.github.io PIP page, pool.kryptex.com, HeroMiners, whitepaper at
pearlresearch.ai) were **not reachable**: the session proxy refused them (`CONNECT tunnel failed, response 403`).
GitHub REST API was also unavailable (`gh api` → HTTP 403 "GitHub access to this repository is not enabled for this
session"; attaching the repo would need push credentials, which this read-only role did not request). PR
descriptions were therefore taken from the squash-merge **commit messages** in the local clone, which carry the PR
bodies. Discord/AMA: not reached (nothing to report).

---

## ╔══════════════════════ ATTESTATION VERDICT ══════════════════════╗

**VERDICT: `device` is a pure numerics-profile selector. No hardware attestation, signature, key, driver identity,
timing check or any other hardware-binding exists anywhere in the protocol. NOT a STOP. Confidence: HIGH.**

Evidence (all from code, not prose):

1. **What it is.** One byte in the `pB` tuple of the certificate's `public_data`: `Device { H100 = 0, B200 = 1 }`,
   parsed fail-closed (`2..=255` → error). `M:zk-pow/src/v4/api/public_params.rs:148-223`, encoded at `:432-441`,
   parsed at `:1095-1103`.
2. **Everything it selects** (exhaustive grep of `zk-pow/src/v4` for device consumers):
   - the FP8 MMA emulation (`H100` vs `B200` accumulator model): `M:zk-pow/src/v4/api/utils.rs:36-44`;
   - the noise-to-signal constant `delta` (H100 `2^0`, B200 `2^-1`), accumulator window bits (13 vs 25),
     strip-rewrite gains `g`, two AIR encoding offsets: `public_params.rs:158-210`;
   - jackpot-policy replay path & window size: `M:zk-pow/src/v4/api/jackpot_policy.rs:304-342`;
   - which ZK Matmul AIR / verifier setup is used: `M:zk-pow/src/v4/circuit/driver.rs:277-279`,
     `M:zk-pow/src/v4/api/zk.rs:384-391`, `M:zk-pow/bindings/go/src/v4/mod.rs:20-35`.
   - It is also **hashed into the noise seeds** (via `pB` → `seed_B` → `seed_A` → jackpot key) and into the header's
     `ProofCommitment` (SHA256d over `public_data`): `M:zk-pow/src/v4/api/transcript.rs:160-190`,
     `M:node/wire/certificate_v2.go:71-76`, `M:node/wire/certificate_v4.go:61-63`. This only means the miner must fix the
     profile *before* learning its noise — it is not an identity check.
3. **Nothing else.** `git grep -i -E "attest|nvml|gpu_uuid|driver version|confidential comput|TEE|enclave"` over
   `zk-pow/src node/{wire,blockchain,zkpow} py-pearl-mining miner/*` on `F:` finds no protocol use (only a
   NUMA/PCI CPU-affinity helper in `F:miner/vllm-miner/src/vllm_miner/cpu_b.py:36,128` and the word "attests" about
   a recursive circuit in `M:zk-pow/src/v4/circuit/wrapper.rs:43`). The certificate fields are hash, public_data,
   ZK proof, ancestor headers — no signature or key slot: `M:node/wire/certificate_v4.go:24-38`.
4. **Upstream itself emulates devices on non-matching hardware:**
   - The node's built-in **CPU** miner produces V4 certificates for either profile:
     *"MineV4 mines and ZK-proves a small dense V4 job entirely on CPU … **Device selects the emulated device: 0 = H100,
     1 = B200**."* `M:node/zkpow/miner_v4.go:19-31`; regtest `generate` always commits device 0 on a CPU:
     `M:node/blockchain/solve.go:16,36`; Rust side `M:zk-pow/src/v4/api/mine.rs:18-46`.
   - The official GPU miner maps **consumer/workstation Blackwell SM120 (RTX 50 / RTX PRO 6000) → `Device.BLACKWELL`
     (=1)**, i.e. a non-B200 chip commits the B200 profile: `F:miner/miner-base/src/miner_base/protocol.py:75-86`,
     `F:miner/pearl-gemm/src/pearl_gemm/protocol_constants.py:43,53-64`, `F:miner/vllm-miner/README.md:3-5,31-33`.
   - Official CPU (AVX-512) code reproduces the device FP8 atom bit-exactly: `M:zk-pow/src/v4/api/cpu_b.rs:1-17`.

**Caveats (policy, not consensus):**
- PIP prose says *"the miner is required to declare the hardware it uses in advance"* and *"Hardware is therefore
  whitelisted"* (`PU:PIPS/pip-0003.md:31,109`). Nothing enforces "hardware"; only arithmetic is checked. There is
  **no explicit statement** in PIP or code that a non-Hopper/Blackwell GPU emulating a profile is either allowed or
  prohibited. Upstream code calls CPU use an "emulated device" (above).
- The official miner deliberately refuses Ada: `device_for_capability(8, 9)` must raise — pinned by test
  `test_capability_without_a_committed_device_fails_closed` with `(8, 9)` explicitly listed
  (`F:miner/miner-base/tests/test_protocol.py:84-87`); the vLLM plugin "refuses to load on any other GPU"
  (`F:miner/vllm-miner/README.md:31-32`). This is a client-side choice in the reference miner, not a consensus rule.
  *(opinion)* It most likely reflects that Ada's FP8 `mma.sync` numerics were not shown to match either profile.
- Recommendation *(opinion)*: since the PIP wording says "declare the hardware", consider asking upstream publicly
  whether profile emulation on Ada is welcome before mainnet use.

## ╚═══════════════════════════════════════════════════════════════════╝

---

## Executive summary

(a) **`device` = pure numerics profile?** Yes: selects MMA accumulator model, `delta`, window width, strip gain and
    the matching ZK circuit; hashed into seeds/commitment; no attestation. Upstream mines device 0/1 on CPU and
    device 1 on RTX-50 (SM120). **HIGH.**
(b) **Specified enough for bit-exact emulation?** Yes, as executable code: the Rust plain verifier
    (`M:zk-pow/src/v4/api/`) is a complete CPU oracle, mirrored by the ZK AIRs. The normative whitepaper [7] is not in
    the repo/unreachable. **HIGH that code is complete; MEDIUM that it is final** (Nov-2026 changes #488/#502/#514).
(c) **Fork status.** Mainnet not scheduled (V4 rejected). Testnet live since block 67415 (2026-11-17); testnet2 150283;
    regtest/simnet height 1. PIP-3 is `Draft` (cert v3) on pips `main`, `Proposed` (cert v4) only on an unmerged
    branch. Master keeps protocol version 2 until mainnet is scheduled (#552). **HIGH.**
(d) **Biggest Ada risks:** (1) Ada's FP8 `mma.sync` numerics are undocumented and upstream's miner explicitly
    fails closed on sm_89; if they match neither H100 (14-bit truncating, promote every K=128) nor B200 (25 frac bits,
    truncating, no promotion) the GEMM must be emulated in software, which is slow **MED**; (2) exactness traps
    (stored-exponent anchor, per-term truncation, 32-term groups, +0, single-rounding FMAs, strip coin reads FP32
    bits) **HIGH**; (3) spec churn before mainnet **HIGH**; (4) jackpot-policy data limits, GB-scale CPU ZK proving **MED**.

---

## 1. Fork status

### 1.1 PIP-3 document status
- `P:` (pips `main`): `status: Draft`, cert **version 3**, `r = 16` example, Jackpot Policy "TBD", Deployment "TBD",
  `mining_config_bytes` with `device // 0 = Hopper, 1 = Blackwell` (`P:PIPS/pip-0003.md:6,16,59,65-70,115-128,144,194-196`).
- `PU:` (branch `pip3_update_2609`, 4 commits 8ab8dc6 → 86fdc7d → 17a05a2 → 103d7ae, 2026-09-01..22, **not merged**):
  - status → `Proposed` (`PU:PIPS/pip-0003.md:6`; commit 86fdc7d);
  - cert version 3 → **4** (`PU:...:16,65-70,186`; commit 103d7ae "update to v4");
  - `r = 32` (`:59`); FP10 commit format (INT8 + one BF16 scale per 8 entries) (`:80,115`); Depth-`D` ancestor window
    "e.g. D = 3" (`:119-121`); certificate carries ancestor header, public params, tile bases, Merkle openings; "Roots,
    seeds, noise, and the product tile are recomputed by the verifier and not carried" (`:72`);
  - quantization now `A'[i] = FP8(α[i]·A[i])` (multiply), was "divided by the scale" on `P:` (`P:...:138` vs `PU:...:131`);
  - the `mining_config_bytes` listing with the device byte was **removed**; device is now described as
    "the device (Blackwell)" bound into noise seeds (`PU:...:117`);
  - Jackpot Policy section added with the floating-point attack (one-hot rows → `448²` dominates, H100 accumulator
    truncation makes ticket noise-independent) (`PU:...:137-156`);
  - reference [7] became "Pearl Floating Point Scheme Specification (whitepaper)" `https://pearlresearch.ai/research/whitepaper`
    (`PU:...:222`); Reference Implementation / Test Vectors / Experiments / Deployment remain "TBD"/"will be provided"
    (`PU:...:198-212`).
- `PU:` README/site has no PIP-3 index row (grep for `0003` in `README.md`, `site/` returned nothing).

### 1.2 Activation heights (code)
| Network | `Fp8ForkHeight` | Source |
|---|---|---|
| mainnet | **unset (0 = disabled)**; comment "not scheduled on mainnet" + TODO to bump protocol version when set | `M:node/chaincfg/params.go:390-393` |
| testnet | **67415** — "activated on 2026-11-17 at 22:44 UTC: block 67415, the first with a V4 certificate, is 1f6e799e…88923" | `M:node/chaincfg/params.go:605-611` |
| testnet2 | 150283 | `M:node/chaincfg/params.go:709` (set by `F:` commit 11956cb9, 2026-11-18) |
| regtest | 1 (with `PowLimitBits 0x1e010000`, `GenerateSupported: true`) | `M:node/chaincfg/params.go:493-494,500,507` |
| simnet | 1 (proofs not verified on simnet) | `M:node/chaincfg/params.go:794-797` |
| signet | none | `M:node/chaincfg/params.go:897-912` (no Fp8 field) |

- `RequiredCertVersion(h)` returns V4 iff `Fp8ForkHeight != 0 && h >= Fp8ForkHeight`:
  `M:node/chaincfg/params.go:333-355`. Selected by CLI flags `--regtest`, `--testnet`, `--testnet2`, `--simnet`
  (`M:node/config.go:161,177,181-182`); **there is no separate FP8 activation flag** — it's compiled into chain params.
- Testnet scheduling history: `F:` commits 9d670fbe (#515, 2026-11-17, scheduled 67370, version tag
  `1.6.0-fp8-testnet1`), 281c0bcf/d797c307 (→ 67415).

### 1.3 Code on master vs fp8-scheme
- **On master** (squash of fp8-scheme consensus parts, commit `adbfbbac`, #528, 2026-11-26, "FP8 (V4) hardfork, not
  scheduled on mainnet"): `wire.CertificateV4`, V4 verifier via Rust FFI, fork schedule, `getblocktemplate`
  `ancestorheaders`, CPU-only `SolveBlock`/`MineV4`, all `zk-pow/src/v4` circuits/prover/verifier, Python bindings
  (`Fp8Prover`, `verify_plain_proof_v4`), version 1.6.0. Its message: *"The V4 miner comes in a later change"* and
  *"mainnet still requires V1 to V3 and rejects V4 before verifying it"* (`git log -1 adbfbbac`).
- Master-only hardening: V4 rejected in `checkBlockSanity` when the network has no fork height
  (`M:node/blockchain/validate.go:497-503`); early height check `checkV4CertHeight` (`:514-543`). Not on `F:`.
- **#552** (`78adf84e`, 2026-11-29): reverts `wire.ProtocolVersion` 3 → **2** on master, "bump it to 3 in the release
  that sets the mainnet FP8 fork height" (`git log -1 78adf84e`; `M:node/wire/protocol.go:14-17`;
  `MinAcceptableProtocolVersion = 2` `M:node/peer/peer.go:40-47`). `F:` still has `ProtocolVersion = 3`
  (`git diff master fp8-scheme -- node/wire/protocol.go`). Master version 1.6.1 (`M:version/version.go:21-27`);
  `F:` is `1.6.0-fp8-testnet1`.
- **Only on fp8-scheme**: the whole FP8 GPU miner — `miner/pearl-gemm` (CuTe-DSL Python kernels for SM90/SM100/SM120),
  `miner/vllm-miner` plugin, `miner/miner-base` v4 protocol/commitment/prequant, `pearl-gateway` V4 + pool-mode
  ancestor headers (#541) + CPU-B subtree hashing (#546). Master's `miner/` is still the old INT7 CUDA miner and its
  gateway knows only cert versions 1-3 (`M:miner/pearl-gateway/src/pearl_gateway/blockchain_utils/zk_certificate.py:13-25`).

### 1.4 Is FP8 live anywhere today?
Yes: **testnet** (since block 67415) and any local **regtest** (from height 1). Not mainnet. *(Testnet2 height
reached or not: unknown from repo.)*

---

## 2. Certificate format and verification

### 2.1 Outer wire format (node)
`MsgCertificate` = `version:u32 LE (=4)` ‖ fields (`M:node/wire/certificate.go:148-195`). V4 fields
(`M:node/wire/certificate_v4.go:65-103,126-160`, doc `certificate.go:37-40`):

| Field | Type/size | Limit |
|---|---|---|
| `Hash` | 32 B, must equal header `BlockHash()` | |
| `PublicDataLen` | u32 LE | ≤ 832 (`PublicDataMaxSizeV4`, `certificate_v4.go:20-22`) |
| `PublicData` | bytes | |
| `ProofLen` | u32 LE | ≤ 62000 (`MaxZKProofSize`, `certificate.go:77-79`) |
| `ProofData` | compact wrapped plonky2 proof `zeta(16) ‖ compact stage-2 proof` | `M:zk-pow/src/v4/api/zk.rs:71-78` |
| `AncestorCount` | varint, ≤ 3 (`MaxCertificateV4AncestorHeaders`) | |
| `AncestorHeaders` | 108 B each, parent first; excluded from ProofCommitment | |

Whole certificate ≤ 65000 B incl. version (`certificate.go:81-83`). Header field `ProofCommitment =
SHA256d(LE32(version) ‖ PublicData)` (`M:node/wire/certificate_v2.go:71-76`, `certificate.go:107-109`).

### 2.2 `public_data` (the statement) — `PublicParams::to_bytes`/`from_bytes`
`M:zk-pow/src/v4/api/public_params.rs:1-41` (layout doc), `:742-853` (codec), dense size 240 (`:642-647`):

| Offset | Size | Field |
|---|---|---|
| 0 | 108 | `σ_d` ancestor header (76-byte incomplete header ‖ 32-byte proof commitment) |
| 108 | 4 | `k` u32 LE (common dim) |
| 112 | 2 | `r` u16 LE (**must be 32**) |
| 114 | 1 | `Quant` (only `0 = Fp8E4M3Prequant`) (`:129-146`) |
| **115** | **1** | **`Device` (0 = H100, 1 = B200)** |
| 116 | 4 | `n` u32 (B rows; MoE: stacked η·e) |
| 120 | 1 | `hash_idB` (0..3 → Merkle leaf 128/256/512/1024 B) (`:56-118`) |
| 121 | 4 | `w` u32 (B tile size = lottery tile columns) |
| 125 | 2 | `e` u16 experts (0 = dense) |
| 127 | 32 | `HB` B-side aggregate digest |
| 159 | 4 | `m` u32 (A rows) |
| 163 | 1 | `hash_idA` |
| 164 | 4 | `h` u32 (A tile size = lottery tile rows) |
| [MoE: +2 | | `hash_idR`, `hash_idO`] |
| 168 | 32 | `HA` |
| 200 | 4 | `tA` tile base (row) |
| 204 | 4 | `tB` tile base (col) |
| 208 | 32 | `J` claimed jackpot digest |
| [MoE tail] | | `w:u16 ‖ O_{w-1}:u32 ‖ O_w:u32 ‖ O_{e-1}:u32 ‖ HR:32 ‖ HO:32 ‖ I_A: h×u32` |

Parse-time checks (`PublicParams::try_new`, `:655-686`; `CommonParams::check` `:234-245`; `OperandParams::check`
`:286-294`; `JackpotStatement::check` `:589-617`; layout `M:zk-pow/src/v4/api/layout.rs:32-55`):
`r == 32`; `32 | k`; `1024 ≤ k ≤ 65536`; `1 ≤ m,n ≤ 2^24`; `h ≥ 4`, `w ≥ 16`, `h·w ≤ 2048`, `16 | h·w`,
`16 ≤ h·w/16 ≤ 256`; `h | tA`, `w | tB`, tiles inside matrix; Blake3 witness ≤ 2^22 bytes (`:637-640,699-739`);
canonical re-encoding required (`:823-826`). Unknown device byte rejects (`:212-223`, test `zk.rs:976-982`).

### 2.3 Consensus verification path (node), step by step
1. Decode (`certificate.go:166-195`, `certificate_v4.go:126-160`).
2. `checkBlockSanity`: reject any V4 if network has no FP8 height (**master only**) — `M:node/blockchain/validate.go:497-503`.
3. `ProcessBlock` → `checkV4CertHeight` if parent known (**master only**) — `validate.go:514-543`.
4. `zkpow.VerifyCertificate` → `VerifyZKProofFFI` (`M:node/zkpow/verify.go:47-63,141-192`): `cert.Hash ==
   header.BlockHash()`; `header.ProofCommitment == cert.ProofCommitment()`; non-empty public/proof; size caps.
5. `verifyV4FFI` (`verify.go:230-259`): serializes `proposed_header(108) ‖ ancestor headers` and calls Rust
   `verify_zk_proof_v4` (`M:zk-pow/bindings/go/src/v4/verify.rs:62-130`): headers length ∈ {108,216,324,432};
   proof ≤ 62000; `public_data_len` in `[240, MAX_WIRE_SIZE]`; proposed header's own commitment ignored.
6. `Fp8VerifierCache::verify_share` (`M:zk-pow/src/v4/api/zk.rs:416-428`):
   a. `decode_statement` = `PublicParams::from_bytes` (all checks in §2.2) (`zk.rs:482-484`);
   b. `check_ancestry`: `σ_d` must be the depth-`d ≤ 4` ancestor via SHA256d links (`public_params.rs:408-427`,
      `STATE_WINDOW_DEPTH = 4` at `:52-54`);
   c. `check_public_jackpot`: `U256_LE(J) ≤ target(nbits)·h·w·k` (saturating) (`zk.rs:732-734`,
      `M:zk-pow/src/v4/api/proof_utils.rs:139-159`);
   d. select verifier setup **by device byte** from embedded cache (missing → reject) (`zk.rs:384-391`; cache must
      contain exactly H100 & B200: `bindings/go/src/v4/mod.rs:20-35`);
   e. `Fp8Job::derive`: re-admission checks; recompute noise `E@F` per row with the **device atom** as public inputs
      (`zk.rs:524-641`, noise at `:575-580`);
   f. verify compact wrapped proof with all public inputs pinned to recomputation (keyA, keyB, jackpot key, HA, HB,
      HR, HO, J, geometry, `dr`/`dos` constants, dead-entry limits) and statement digest `H_"zk-public"(σ̂ ‖ public_data)`
      (`zk.rs:30-43,693-723`, `M:zk-pow/src/v4/api/transcript.rs:126-133`). The STARK tables (Blake3, InputQuant, Scale,
      Matmul-H100/B200, XorFold, LUTs) prove the same computation the plain verifier does (module docs
      `M:zk-pow/src/v4/circuit/matmul_h100/stark.rs:1-43`, `matmul_b200_stark/stark.rs:1-53`).
7. Later, `CheckCertificateRules` at connect: version must equal `RequiredCertVersion(height)`; dense-only and
   rank-penalty rules **do not apply to V4** (`IsMoE()` returns false; rank-penalty skipped for V4)
   (`validate.go:545-600`, function at `:569`, rank-penalty V4 exemption at `:586-594`; `certificate_v4.go:56-59`).

### 2.4 Plain verifier (miner/gateway/pool share check) — `verify_plain_proof`
`M:zk-pow/src/v4/api/verify.rs:75-103`. Input is the miner witness `PlainProofV4 {job, ancestor_chain, values{a,b},
scales{a,b}, moe_witness}` serialized as strict fixint bincode (`M:zk-pow/src/v4/api/plain_proof.rs:38-60,156-170`).
1. `parse_proof` (`plain_proof.rs:184-221`): ancestry; tree shapes; tile axes = consecutive rows aligned to tile
   size (`layout.rs:75-100`); keys; `HA = BLAKE3(root_vals ‖ root_scales; key=keyA)` (same for B with keyB)
   (`proof_utils.rs:336-343`); `PublicParams::try_new`; Merkle openings of exactly the tile rows
   (`M:zk-pow/src/v4/api/openings.rs:67-141`); reject non-finite BF16 scales / opened values (`openings.rs:478-500`).
2. `compute_fp8_noise` (§4.2) (`verify.rs:69`).
3. For A tile rows and B tile rows: `open_prequant`, `exact_norms`, `noisy_quantize` (§4.1, §4.3) (`verify.rs:14-56`).
4. `JackpotPolicy::for_device(device).evaluate` → 4 checks + bit-exact replay of the `h×w` tile `C' = A'·B'ᵀ` +
   64-byte xor-fold message (`M:zk-pow/src/v4/api/jackpot_policy.rs:121-193`); rejection → "The jackpot is not admissible".
5. `J = H_"jackpot"(msg; seed_A)` and `J ≤ target(nbits or override)·h·w·k` (`verify.rs:99-102`).

### 2.5 Pool / share-target path (#541, #516)
- #516 (`F:3f1a188f`): `VerifyZKProofFFI(header, cert, nbitsOverride)` judges a V4 proof at a caller-supplied target
  so a pool can check shares (`M:node/zkpow/verify.go:137-145,186-191`).
- #541 (`F:87f5b71a`, commit message): cert-v4 Stratum `mining.notify` gets an optional **11th param = list of full
  108-byte ancestor headers, parent first**; required for cert-v4 jobs, rejected for v1-v3; window capped at 4
  (`F:miner/pearl-gateway/src/pearl_gateway/comm/dataclasses.py:95-156`, `pool_stratum_client.py:177-208`). Miner
  checks its proof against the **job target** (`nbits_override=target_to_bits(job.target)`)
  (`F:miner/miner-base/src/miner_base/block_submission.py:448-460`); gateway re-checks against `share_bits`, then proves
  locally and sends the ZK certificate to the pool (`F:miner/pearl-gateway/src/pearl_gateway/miner_rpc/server.py:235-262`;
  `F:miner/pearl-gateway/README.md:112-131`).
- Solo mode: `getblocktemplate` returns `requiredcertversion` and `ancestorheaders` (hex 108-byte headers, up to 4)
  (`M:node/rpcserver.go:1764-1772`, `M:node/btcjson/chainsvrresults.go:303-313`, `M:node/rpcserverhelp.go:338-339`).

---

## 3. The `device` field — details
See verdict box. Quoted consumers:

```rust
// M:zk-pow/src/v4/api/public_params.rs:153-184
pub enum Device { H100 = 0, B200 = 1 }
pub const fn lg2_delta(self) -> i32 { match self { Self::H100 => 0, Self::B200 => -1 } }
pub const fn fp8_window_bits(self) -> u32 { match self { Self::H100 => 13, Self::B200 => 25 } }
pub const fn downscale_g(self) -> (f32, f32) { match self { Self::H100 => (0.105, 0.105), Self::B200 => (0.08, 0.1) } }
// M:zk-pow/src/v4/api/utils.rs:39-44
pub(crate) fn matmul_fp8(self, a, b, acc, m, n, k) { match self {
    Self::H100 => H100 {}.matmul_fp8(a, b, acc, m, n, k),
    Self::B200 => B200 {}.matmul_fp8(a, b, acc, m, n, k) } }
// M:zk-pow/src/v4/api/verify.rs:63-64
let device = public_params.common().device;
let quantization = Fp8E4M3Quant::new(device);
```
Miner-side mapping (not consensus): SM90→HOPPER, SM100/SM120→BLACKWELL, else error
(`F:miner/miner-base/src/miner_base/protocol.py:80-90`).

---

## 4. Exact numerics (from verifier code)

All arithmetic bans NaN/±Inf (any non-finite intermediate → verification error); subnormals are kept, no FTZ
(`M:zk-pow/src/v4/api/dtype.rs:1-16`).

### 4.0 Primitive conversions and ops
- **E4M3 decode** (OCP E4M3FN, bias 7, `S.1111.111` only NaN → reject; subnormal = `man·2^-9`): `dtype.rs:27-45`.
- **f32→E4M3**: RNE on the 20 dropped mantissa bits (normal) or `round_ties_even(|x|·512)` (subnormal, |x|<2^-6),
  **saturate to ±448** (`0x7E/0xFE`), `-0 → 0x80`, NaN/Inf → error: `dtype.rs:47-87`. GPU uses
  `cvt.rn.satfinite.e4m3x2.f32` (`F:miner/pearl-gemm/src/pearl_gemm/noisy_quant/_quantization_ops.py:98,172`).
- **f32→BF16** RNE (`bits + 0x7FFF + lsb) >> 16`), overflow → error: `dtype.rs:89-102`.
- **BF16 element-wise ops** `bf16_mul/div` = `RN_bf16(RN_f32(a op b))` (note: `div` is double-rounded),
  `bf16_min/max` exact: `M:zk-pow/src/v4/api/compute.rs:17-47`.
- **`bf16_fma(a,b,c)`** = single rounding of exact `a·b+c` to BF16 (f64 TwoSum + round-to-odd to f32 + RNE to BF16):
  `compute.rs:49-77`.
- **`fp32_fma(a,b,c)`** = single rounding of exact `a·b+c` to f32 (== C `fmaf`, round-to-odd via f64): `compute.rs:79-100`.

### 4.1 Input format, norms, per-row scales (identical for both devices except `delta`)
Inputs are **not raw BF16**: the committed operand is FP10 = int8 codes `q (rows×k)` + BF16 block scales
`s (rows×k/8)`, one per 8 consecutive entries (`M:zk-pow/src/v4/api/prequant.rs:1-24`; `PU:...:115`). Opened value
`X = RN_bf16(q·s)` (product exact in f32) (`prequant.rs:128-158`). The encoder is not mandated (`PU:...:170`);
reference encoder: per-8 block `scale = bf16(amax/127)`, `q = round(x/scale)` clamped ±127
(`F:miner/miner-base/src/miner_base/prequant.py:64-81`). **Per-row α/β are NOT in the certificate; the verifier
recomputes them** (`M:zk-pow/src/v4/api/quantization.rs:4-12`).

Per-row norms — verifier definition `exact_norms` (`prequant.rs:52-126`, sqrt in
`M:zk-pow/src/v4/circuit/scale_stark/stark.rs:1146-1214`):
```
Wl2 = 27 - ceil_log2(k)                                         # prequant.rs:41-50
for each 8-block b: amax_b = max|q|;  M_b = mant7(s_b) + (expfield(s_b)!=0 ? 128 : 0);  D_b = 2*max(expfield(s_b),1)
E_MAX = max D_b over blocks with amax_b != 0 and M_b != 0
linf  = RN_bf16( max_b amax_b * |s_b| )                          # exact in f32 before the cast
S     = Σ_b floor( (M_b² · Σ_{j∈b} q_j²) · 2^Wl2 / 2^(E_MAX - D_b) )    # u64; shift ≥ 64 → 0
l2    = (S == 0) ? 0 : grid4( RNE_bf16( sqrt( S · 2^(E_MAX - 268 - Wl2) / k ) ) )   # sqrt exactly rounded
grid4(x) = (x_bits + 2) & ~3                                     # prequant.rs:26-39 (2 low mantissa bits cleared, ties up)
```
(`l2` is the row **RMS**, not the L2 norm.) Then per row (`quantization.rs:136-157,258-263`):
```
FLOOR = bf16(2^-32)
l2f   = bf16_max(l2, FLOOR);  linff = bf16_max(linf, FLOOR)                   # zero rows get floored norms
delta = 2^lg2_delta  (H100: 1.0, B200: 0.5)                                    # public_params.rs:164-175
dr    = RN_bf16(f32(delta*sqrt(32)))        # H100 0x40B5, B200 0x4035   (quantization.rs:95-103; pins :338-355)
dos   = RN_bf16(f32(delta*sqrt(32)/65536))  # H100 0x38B5, B200 0x3835
nb    = bf16_fma(dr, l2f, linff)            # single rounding
alpha = bf16_div(0x43E0 /*448*/, nb)        # RN_bf16(RN_f32(448/nb))
beta  = bf16_mul(bf16_mul(alpha, l2f), dos)
```
*(derived: B200 `dr/dos` values computed from the pinned r=16/64 vectors and the formula; H100 r=32 values are pinned
in `quantization.rs:354-355`.)*

### 4.2 Noise generation (device-independent except the E@F atom)
Seeds/keys (`M:zk-pow/src/v4/api/transcript.rs:21-28,58-124,160-190`; Python mirror
`F:miner/miner-base/src/miner_base/protocol.py:216-277`). `Hk(label, parent)` = `BLAKE3(label)` if no parent else
`BLAKE3_keyed(key=parent, label)`; `HL(msg,label,parent) = BLAKE3_keyed(key=Hk(label,parent), msg)`:
```
keyA   = HL(proposed_header_76B, "pearl/v4/FP8/key-A")
keyB   = HL(ancestor_header_108B, "pearl/v4/FP8/key-B")
HA     = BLAKE3_keyed(key=keyA, root(int8 values tree A) ‖ root(BF16 scales tree A))   (HB likewise with keyB)
seedB  = HL(HB ‖ keyB ‖ pB(19 B), "pearl/v4/FP8/seed-B")
seedA  = HL(HA ‖ [HR ‖ HO if MoE] ‖ seedB ‖ keyA ‖ pA, "pearl/v4/FP8/seed-A")
lineKey(seed) = Hk("pearl/v4/FP8/noise-line", seed);   jackpotKey = Hk("pearl/v4/FP8/jackpot", seedA)
```
Header bytes: `version LE ‖ prev_block (reversed) ‖ merkle_root (reversed) ‖ timestamp LE ‖ nbits LE` (+32-byte
proof commitment for 108-byte form) (`proof_utils.rs:14-43,76-99`). Merkle trees: keyed BLAKE3 over zero-padded
planes with leaf size from `hash_id` (`M:pearl-blake3/src/merkle.rs:36-95`).

Noise line (`M:zk-pow/src/v4/api/noise.rs:83-132`), `r = 32` entries:
```
msg = [side, factor, u32_le(line), 0 × 58]            # 64 bytes; side A=0,B=1; factor E=0,F=1
bytes[0..32] = BLAKE3_keyed(key=lineKey).update(msg).finalize_xof()[0..32]
x_t = (b_t>>7 ? -1 : +1) * ((b_t & 0x7F) + 1)         # ±[1,128], never 0
norm_scaled = isqrt( Σ|x_t|² * 1024 )                 # exact integer
scale = bf16_div(bf16(8192), RN_bf16(f32(norm_scaled)))
entry_t = E4M3_RNE_sat( bf16_to_f32( bf16_mul(bf16(x_t), scale) ) )
```
Factors (`noise.rs:134-186`): `E_A` row i = line(lineKey(seedA), A, E, global A row index); `F_A` line j∈[0,k) =
line(lineKey(**seedB**), A, F, j); `E_B` row = line(lineKey(seedB), B, E, global B row index [MoE: `w·η + tB + i`]);
`F_B` line j = line(lineKey(seedB), B, F, j). `F` stored `k×r` (line j = column j of the PIP's `r×k` F).

Noise value: `N[i][j] = dot_device(E[i][0..32], F[j][0..32])` = **one K=32 device atom**, kept as FP32 (no BF16 cast)
(`quantization.rs:250`; `zk.rs:575-580`).

### 4.3 Noised quantization and strip rewrite (`quantization.rs:159-288`)
For row i, column j (k elements):
```
signal = (f32(alpha) * f32(s[i][j/8])) * f32(q[i][j])     # f32 RNE, both products exact
mixed  = fp32_fma(f32(beta), N[i][j], signal)             # single rounding
code0  = E4M3_RNE_sat(mixed)
# strip rewrite ("downscale"), per row:
srms   = f32(alpha) * f32(l2f)                            # exact; must be >= 4.0 else REJECT
g      = H100: 0.105 ; B200: (srms >= 8.0 ? 0.08 : 0.1)   # utils.rs:187-193, public_params.rs:202-209
gcode  = E4M3_RNE_sat(RN_f32(g * srms))                   # compared as magnitude code
sexp   = (f32_biased_exp(srms) - 127) - 9 + 7             # E4M3 exponent field
in     = (code0 & 0x7F) < gcode
coin   = (f32_bits(mixed[i][4*floor(j/4)]) >> 8) & 0x7F   # bits 14..8 of the group's FIRST mixed value
if in && coin < 112:  code = (code0 & 0x80) | (sexp << 3) | ((code0 & 7) | 1)
else:                 code = code0
```
Constants: `quantization.rs:38-57`; GPU mirror `F:.../protocol_constants.py:15-26`, `_quantization_ops.py:82-114`.
Notes: there is **no separate clamp** — saturation happens in the E4M3 cast; zero codes inside the strip become
non-zero; a row with `srms < 4` makes verification fail (`quantization.rs:167-171`). Both A' (`m×k`) and B' (`n×k`) use
this identical per-row rule (row-independent), so the verifier rebuilding only the `h` and `w` tile rows reproduces the
miner's full-matrix result.

### 4.4 FP8 MMA accumulator models (`M:zk-pow/src/v4/api/utils.rs:9-21,84-185,210-380,396-625`)
Products are exact (E4M3×E4M3 fits FP32; `dtype.rs:149-157`, test `:366-367`) but are **consumed in an internal
fixed-point "group sum", not FP32 adds**. Internal term representation `value = ±sig · 2^(exp-23)`:
```
fp8_product(a, b):                                         # utils.rs:152-185 (tabulated, :195-208)
  ea=(a>>3)&15; sa = ea ? (8|(a&7)) : (a&7); ea = max(ea,1)    (same for b)
  P = sa*sb                                                  # 0..225
  P == 0  → zero term (ignored)
  else    → sign = sign_a ^ sign_b, exp = ea + eb - 14, sig = P << 17     # NOTE: "stored" exp, sig may be ≥ 2^24
from_f32(c): normal → (exp = field-127, sig = 0x800000|frac); subnormal → (exp = -126, sig = frac); ±0 → zero term

group_sum(terms, W):                                       # utils.rs:215-293; W = 14 (H100) or 26 (B200)
  live = non-zero terms;  if none → +0
  E = max(t.exp over live)                                 # anchor = max STORED exponent, carry included
  acc = Σ ± floor( adj(t.sig) / 2^(E - t.exp) )            # terms with E - t.exp ≥ 32 dropped
        where adj(x) = x >> 10 (W=14)  |  x << 2 (W=26)    # i.e. 13 / 25 fractional bits below the anchor
  if acc == 0 → +0
  L = bitlen(|acc|);  exp' = E + L - W
  m = |acc| truncated (or left-shifted) to exactly W bits  # truncation toward zero
  if exp' < -126: m >>= (-126 - exp') (0 if ≥ 32); exp' = -126
  m = (W == 14) ? m << 10 : m >> 2                         # back to a 24-bit FP32 significand (trunc)
  m == 0 → signed zero (sign of acc) ; else FP32(sign, exp', m) (subnormal if bit 23 clear)
```
**Device 1 = B200 (`tcgen05` kind::f8f6f4)** — `B200::matmul_fp8` (`utils.rs:396-426`):
```
dot_B200(a[0..k], b[0..k]):
  c = +0.0
  for g in 0, 32, 64, … (ascending, fixed from index 0):
      c = group_sum([from_f32(c)] + 32 products a[g+u]·b[g+u], 26)   # carry + 32 products per group
  return c (zero → +0)
```
= 25 fractional bits below the group anchor, per-term truncation, group result truncated to FP32 (round toward zero),
**chained over the entire K, no FP32 promotion stage**. Documented as matching the silicon-validated
`B200_fp8_simulator` ("B200.md … verified against B200 silicon via the C++ extension"), with pinned vectors
(`utils.rs:14-17,1056-1288`). ZK AIR statement of the same rule: `M:zk-pow/src/v4/circuit/matmul_b200_stark/stark.rs:1-53`.

**Device 0 = H100 (Hopper `wgmma` QGMMA)** — `H100::matmul_fp8_replay` (`utils.rs:509-625`):
```
dot_H100(a[0..k], b[0..k]):            # requires 32 | k
  total = +0.0f
  for w0 in 0, 128, 256, …:            # 128-product windows = 4 atoms
      local = +0.0f                     # window accumulator restarts at +0
      for g in w0, w0+32, … < min(w0+128, k):
          local = group_sum([from_f32(local)] + 32 products, 14)   # 13 fractional bits, truncation
      total = RN_f32(total + local)     # ONE IEEE binary32 RNE add per window ("promotion")
      if total == 0: total = +0.0
  return total
```
So: alignment to max (stored) exponent incl. carry, **truncation (not RNE)**, **14-bit significand (13 bits below
anchor)** inside a window, **promotion to full FP32 every 4 atoms = every K=128**, partial last window promoted the
same way. Test: 128×(256·1) then 896×(1·1) gives 32896 with promotion vs 32768 without (`utils.rs:780-796`). ZK AIR
statement: `M:zk-pow/src/v4/circuit/matmul_h100/stark.rs:1-33`. Official Hopper kernel does exactly this (4 K=32
WGMMAs from +0, then `acc += window`): `F:miner/pearl-gemm/src/pearl_gemm/mixed_gemm/_kernel_sm90.py:1-20,215-257`;
`SM90_PROMOTE_K = 128` (`F:.../protocol_constants.py:45-50`).

Within one 32-product group the exact integer sum makes **product order irrelevant**; only group boundaries, anchor,
truncation and window/promotion structure matter *(derived from the code above)*.

The **noise atom** (`E@F`, K = r = 32) is one group: H100 → `RN_f32(+0 + group_sum(+0, 32 prod, 14))`; B200 →
`group_sum(32 prod, 26)` with −0→+0 (`utils.rs:336-341`).

### 4.5 Scale application, output, hash
- The lottery uses the **scaled** `C' = A'·B'ᵀ` (raw FP32 accumulator bits, no descale, no extra rounding);
  descale/peel only affect the useful output, which is **not verified** (`PU:...:107,131,174`;
  `jackpot_policy.rs:99-101,121-144`).
- Lottery tile: rows `tA..tA+h`, cols `tB..tB+w`, `h|tA`, `w|tB` (`layout.rs:1-8,75-100`). Every aligned `h×w` block is
  a ticket. Official layouts: `4×64`, `4×128` (default), `4×192`, `4×256`, `16×32`
  (`F:miner/miner-base/src/miner_base/protocol.py:330-366`).
- Fold (`utils.rs:627-654`, `layout.rs:57-73`): tile flattened row-major (`h·w` FP32 words); 16 lanes, lane `L` takes the
  `L`-th consecutive chunk of `h·w/16` words; `lane = rotl32(lane·0x9E3779B1 + bits(word), 13)` (wrapping, start 0);
  message = 16 lanes as u32 LE = 64 bytes. **`+0` vs `−0` changes the hash** (`utils.rs:220-225`).
- Ticket `J = BLAKE3_keyed(key = jackpotKey, msg)` (`transcript.rs:103-124`); win iff
  `U256::from_little_endian(J) ≤ target(nbits)·h·w·k` (`proof_utils.rs:139-159`). Bit-exact equality is on the FP32
  bit patterns of the `h·w` tile cells (through the hash).
- Verifier-side **jackpot policy** on the winning tile (binary gate, `jackpot_policy.rs:1-47,146-193`):
  (1) liveness: dead entries `|X| ≥ 8·delta·l2` ≤ 1/64 of tile entries per side; (2) noise floor
  `delta·alpha·l2 ≥ delta·4` (A) / `≥ delta·8` (B); (3) skippable-summand census with integer `lambda` scores vs
  replay magnitudes (window `Z`, cell `M`; `W` = 13/25), budget `floor(k·h·w/20)`
  (`M:zk-pow/src/v4/circuit/unpredictability.rs:1-148,324-400`); (4) per-row Gaussian noise coverage ≥ 1/25
  (`jackpot_policy.rs:384-462`, `row_noise_coverage_ok` at `:397`). Thresholds `tau_idle=8, eps_idle=1/64, rms_min_a=4, rms_min_b=8` (`:78-89`).
  These constrain the *data*, not the hardware; the official miner pre-filters with the plain verifier
  (`F:.../block_submission.py:448-460`).

---

## 5. Matrix dimensions & work
- Consensus bounds: `r = 32`; `k ∈ [1024, 65536]`, `32 | k`; `m, n ∈ [1, 2^24]`; tiles per §2.2; Blake3 witness
  ≤ 2^22 B caps `(h+w)·k` (`public_params.rs:234-245,286-294,634-640`). Official miner adds `k % 512 == 0`,
  `n % 128 == 0`; Hopper commits only 4-row tiles and SM120 lacks the tall 16×32 kernel, so layers needing it (`k > 61440` etc.) stay unmined (`F:miner/vllm-miner/README.md:33-42`).
- A/B are **not derived from the block template**: A = activations (`m` tokens × `k`), B = weights (`n × k`) of a
  vLLM-served model (`F:miner/vllm-miner/README.md:7-25`). Only the **noise** derives from commitments + headers
  (§4.2). B is keyed by an ancestor header within the 4-header window, so B' can be reused ~4 blocks
  (`F:miner/vllm-miner/README.md:110-120`; `PU:...:119-121`). Consensus does not check that A/B are "useful": the
  node's CPU miner uses random int8 data with unit scales (`M:zk-pow/src/v4/api/mine.rs:59-75`).
- Work per ticket = `h·w·k` FP8 MACs (`proof_utils.rs:146-148`: "work-bearing tile … scaled by … k"). Success
  probability per ticket `≈ target·h·w·k / 2^256` ⇒ **expected MACs per block ≈ 2^256/target, independent of tile
  shape**; per pool share ≈ `2^256/share_target` *(derived)*. "Hashrate" under FP8 is therefore effectively
  lottery-eligible FP8 MAC/s *(derived; pool display units not verified — pool pages unreachable)*. Example: regtest
  `0x1e010000` with 16×16×1024 tiles → bound `2^250`, ~1/64 tickets win (`F:` commit 87f67eb0 message).
- Useful vs overhead *(derived from PIP step list `PU:...:78-103`)*: main GEMM `m·n·k`; A-noise `m·k·r`; peel
  `A'·F2ᵀ` `m·k·r` and `C''` `m·n·2r`; B-side terms amortized per B. Relative overhead ≈ `2r/n + 2r/k`
  (≈3% at n=k=4096). Note H100 profile injects 2× the noise of B200 (`delta` 1 vs 0.5).

---

## 6. Extensibility (new device, e.g. "device 2 = Ada")
- Closed set: `Device::try_from` fails closed on unknown bytes (`public_params.rs:212-223`); the node's verifier cache
  asserts it contains **exactly** H100 and B200 (`M:zk-pow/bindings/go/src/v4/mod.rs:20-35`); each device has its own
  Matmul AIR and verifier setup (`driver.rs:277-279,938-1001`). Adding a device = new circuits + new cache + consensus
  hard fork *(derived)*.
- PIP rationale anticipates more datatypes ("MXFP8, NVFP4 … first step") but no process for new hardware
  (`PU:...:160-162`). No issue/PR text found locally about Ada/40-series (GitHub API unavailable). Locally: upstream
  supports consumer **Blackwell** (commit `85216510` "consumer blackwell support (#342)", 2026-09-28) by mapping it to
  device 1 and states its `mma.sync` e4m3 m16n8k32 datapath is *"bit-identical to the tcgen05 kind::f8f6f4 atom the
  verifier's B200 replay models"* (`F:miner/pearl-gemm/src/pearl_gemm/noisy_quant/_kernel_sm120.py:1-15`;
  digests shared by SM100/SM120 `F:miner/pearl-gemm/tests/helpers/digests.py:1-16`). sm_89 is explicitly
  unmapped (verdict box).
- No explicit legitimacy/prohibition statement for emulating a profile on other hardware (see verdict caveats).

---

## 7. Reference miner
- Location (`F:` only): `miner/pearl-gemm` — **CuTe DSL (CUTLASS Python) + Quack** kernels, not CUDA C++
  (`F:miner/pearl-gemm/src/pearl_gemm/mixed_gemm/_kernel_sm120.py:21-35`). Arch families SM90 (WGMMA, promoted FP8),
  SM100 (tcgen05/TMEM), SM120 (`mma.sync`) (`F:.../_utils/_arch.py:1-8`). Pipeline `pre_quant → tensor_hash_plus_stats →
  noisy_quant → mixed_gemm` (lottery fused in GEMM epilogue, hit signal), B-side `tensor_hash_plus_stats_b →
  noise_lines → noisy_quant_b` or CPU-B helper (`F:miner/vllm-miner/README.md:9-25,110-125`).
- Runs inside **vLLM** (`--quantization pearl`), min capability 90 (`F:miner/vllm-miner/src/vllm_miner/vllm_pearl_config.py:403-404`).
- Cert production: winner tile opened from retained FP10 planes into `PlainProofV4`, checked with
  `verify_plain_proof_for_cert_version`, submitted via JSON-RPC `submitPlainProof {plain_proof: base64, mining_job
  {incomplete_header_bytes, target, cert_version, ancestor_headers[]}}` to `pearl-gateway`, which ZK-proves on CPU
  (worker process) and submits to pearld or a Stratum pool (`F:miner/pearl-gateway/README.md:1-70,112-131`;
  `F:.../miner_rpc/schemas.py:24-49`). Third-party miners plug in at this JSON-RPC (UDS `/tmp/pearlgw.sock` or TCP
  8337) or directly at `getblocktemplate`/Stratum.
- **CPU oracles**: the Rust plain verifier (`M:zk-pow/src/v4/api/verify.rs`), exposed in Python as
  `pearl_mining.verify_plain_proof_v4` / `diagnose_jackpot_policy_v4` (`M:py-pearl-mining/src/v4.rs:15-41`);
  `zk_pow::v4::api::utils::H100{}.matmul_fp8_policy_replay` is `pub` (`utils.rs:527-539`); `B200::matmul_fp8` and
  `Device::matmul_fp8` are `pub(crate)` (`utils.rs:39,414`) — reachable only via in-crate tests or a local wrapper;
  CPU B-preparation `cpu_b::prepare_rows` (device window 14/26) exposed on `F:` as `pearl_mining.cpu_b_prepare_rows`
  (`F:py-pearl-mining/src/cpu_b.rs:89-146`). Upstream's internal Python simulators (`B200.md`, `fp8_sim.py`) are **not in
  the repo** (referenced at `utils.rs:14-17,1271-1274`, `matmul_h100/stark.rs:1-2`).

## 8. Testability (commands from the repo; not run)
(a) **Reference FP8 cases**
- `cd zk-pow && cargo test --release --lib v4::api::utils` (B200 silicon-derived vectors, H100 replay tests),
  `v4::api::quantization` (device noise/alpha/beta/code pins `quantization.rs:441-472`), `v4::api::noise`,
  `v4::api::dtype`, `v4::api::transcript`, `v4::api::compute`.
- Random end-to-end jobs: `zk_pow::v4::api::mine::mine(header, parent, Device)` (16×16×1024; test
  `v4::api::mine::tests::mines_and_plain_verifies_at_nontrivial_difficulty`, `mine.rs:96-109`).
- Pinned Blackwell digests for noise lines and A'/B' (`F:miner/pearl-gemm/tests/fixtures/reference_digests.json`).
(b) **Run the official verifier**
- Plain: `pearl_mining.verify_plain_proof_v4(header, plain_proof, nbits_override=None)` or
  `verify_plain_proof_for_cert_version(4, …)` (`M:py-pearl-mining/README.md`, "Sanity-checking").
- ZK: `Fp8Prover.setup(device).prove(header, plain)` → `Fp8Verifier.generate(public_data).verify_block(header,
  ancestor_chain, public_data, proof_data)` (`M:py-pearl-mining/README.md` V4 paragraph; `zk-pow/src/ffi/py_v4.rs`).
- Go: `node/zkpow/fp8_test.go` (`TestVerifyCertificateV4*`, fixtures `testdata/fp8_zk_proof_{h100,b200}.bin`),
  `miner_v4_test.go:TestMineV4AndVerify`; regenerate fixtures `task generate:fp8-fixture` (`M:Taskfile.yml:27-31`).
(c) **FP8 node**
- Build: `task build:pearld` (= build verifier cache via `cargo run --release --no-default-features --bin build_cache
  …`, `cargo build --release` in `zk-pow/bindings/go`, `go build -tags xmss,zkpow -o bin/pearld ./node`)
  (`M:Taskfile.yml:8-49`).
- Regtest (FP8 from height 1): `bin/pearld --regtest --nolisten --notls --rpcuser=… --rpcpass=… --rpclisten=…
  --miningaddr=<rprl1…>` (as in `F:miner/vllm-miner/tests/test_e2e_regtest.py:90-104`); `generate N` RPC mines V4 on CPU
  with device 0 (`M:node/blockchain/solve.go:22-36`). Testnet: `--testnet` (live V4), `--testnet2`.

---

## 9. Open questions, ambiguities, contradictions
1. **Whitepaper [7] (normative "exact arithmetic") unavailable**; the code is the only spec we could read. PIP
   Reference Implementation/Test Vectors/Deployment still TBD (`PU:...:198-212`).
2. **PIP-3 versions disagree**: `P:` cert v3 + device in `mining_config_bytes`; `PU:` cert v4, device "(Blackwell)"
   only; code: cert v4 (`M:zk-pow/src/v4/mod.rs:16`), devices H100 **and** B200. `PU:` unmerged.
3. **Depth**: PIP "e.g. D = 3" (`PU:...:121`) vs code `STATE_WINDOW_DEPTH = 4` (`public_params.rs:52-54`).
4. **Quantization prose vs code**: `P:` "divided by the scale" (`P:...:138`) vs multiply by `alpha` (code). Mission
   premise "per-row scales written into the certificate" is **false** for v4 (scales recomputed, `quantization.rs:6-8`).
5. **Docstring vs code** in `quantization.rs:213-216` (claims f32→BF16 cast of noise and a clamp before E4M3) — the
   code (`:250,267-273`) uses FP32 noise and saturating cast; `zk.rs:575-576` confirms "without an intermediate BF16 cast".
6. **Miner vs verifier norm definitions**: verifier `l2` = exact integer frame + exactly-rounded sqrt
   (`prequant.rs:52-126`); reference miner computes FP32 sum/sqrt then grid-rounds and relies on the grid to "absorb"
   ulp differences (`F:miner/pearl-gemm/src/pearl_gemm/_utils/_stats_ops.py:1-15`, `_quantization_ops.py:228-249`;
   `F:miner/miner-base/src/miner_base/prequant.py:54-62`). Rare mismatches are possible *(derived)*; the verifier is authoritative.
7. **H100 model provenance**: B200 model is stated as silicon-validated (`utils.rs:1271-1274`); for H100 only
   "Hopper WGMMA keeps 13 fractional bits below the atom anchor" (`utils.rs:18-19`) — validation not documented in repo.
8. **Policy numbering** inconsistent between `jackpot_policy.rs:1-43` (check 3 = summand census) and AIR docs
   (`matmul_h100/stark.rs:38-40` calls the census "check 4"). Cosmetic.
9. **Zero sign**: lottery path for B200 uses `matmul_fp8_partials().last()` (`jackpot_policy.rs:319,332`), which skips the
   final +0 canonicalisation of `matmul_fp8`; −0 appears unreachable with FP8 inputs *(derived)*, but an emulator should
   output +0 for exact zeros.
10. **Master vs fp8-scheme node divergence**: master has extra V4 early-reject checks and protocol version 2;
    fp8-scheme lacks them and advertises 3 (§1.3). Use master for consensus behaviour.
11. **Ada facts not in sources**: whether sm_89 `mma.sync.m16n8k32.e4m3` matches either model is unknown; upstream
    tests list (8,9) as "without a committed device". Must be measured on hardware.

## Appendix A — Ada-emulator risk list (opinion, grounded in §4)
1. Native Ada FP8 MMA may match neither profile → software/INT8-IMMA emulation of `group_sum` (big perf hit). Measure
   first with crafted vectors: anchor/truncation probes like `utils.rs:780-796` (H100) and `:1290-1301` (B200).
2. Bit-exact traps: stored-exponent anchor (products with `P ≥ 128` are one binade above their stored exponent);
   per-term truncation toward zero; 32-term groups aligned from k=0 ascending; H100 window restart at +0 every 128
   and single FP32 RNE promotion add; +0 canonicalisation; single-rounding `fmaf` for `mixed`; `bf16_fma` single
   rounding for `nb`; double-rounded `bf16_div`; strip coin read from FP32 bits of `mixed`.
3. Choosing the profile: H100 needs only 14-bit window (closer to "cheap" hardware truncation) but promotion every 128;
   B200 needs 25 fractional bits (close to FP32). `delta` and jackpot thresholds differ per profile.
4. Spec churn until a mainnet height is set (Nov 2026 changes: #488 quantization/jackpot revision, #502 miner fix,
   #514 H100 downscaling/noise coverage).
5. ZK proving is CPU/RAM heavy ("each proof takes gigabytes of memory", `F:` commit 87f67eb0) — budget the 32 GB host.
6. Policy risk: PIP says "declare the hardware"; upstream excludes sm_89 in its miner. See verdict caveats.
