//! verifier-skeptic oracle hook — NOT part of upstream.
//!
//! This is the ONLY file added to the private upstream copy (plus one
//! `pub mod skeptic_oracle;` line in `src/v4/api/mod.rs`). It contains no
//! arithmetic of its own: every function is a thin, read-only forwarder to an
//! existing `pub(crate)` upstream item so an out-of-crate oracle binary can call
//! the verifier's own code. `check_upstream_pristine.sh` proves via `git diff`
//! that nothing else in the upstream tree was touched.

use anyhow::{Result, ensure};

use crate::v4::api::noise::{OperandNoise, sample_noise};
use crate::v4::api::primitives::{Hash256, Sides};
use crate::v4::api::public_params::Device;
use crate::v4::api::quantization::Fp8E4M3Quant;
use crate::v4::api::utils::{B200, H100};

/// Exactly `Device::matmul_fp8(a, b, None, m, n, k)` (accumulator from +0):
/// `a` is `m x k`, `b` is `n x k`, both row-major E4M3 codes; output `m x n`.
pub fn device_matmul_fp8(device: Device, a: &[u8], b: &[u8], m: usize, n: usize, k: usize) -> Result<Vec<f32>> {
    device.matmul_fp8(a, b, None, m, n, k)
}

/// The lottery-tile replay exactly as the verifier's jackpot policy consumes it
/// (`JackpotPolicy::census_counts`): H100 -> `H100::matmul_fp8_policy_replay(..).0`,
/// B200 -> `B200::matmul_fp8_partials(..)` last partial per cell.
pub fn verifier_lottery_matmul(device: Device, a: &[u8], b: &[u8], m: usize, n: usize, k: usize) -> Result<Vec<f32>> {
    match device {
        Device::H100 => Ok(H100 {}.matmul_fp8_policy_replay(a, b, m, n, k)?.0),
        Device::B200 => {
            let partials = B200 {}.matmul_fp8_partials(a, b, m, n, k)?;
            ensure!(partials.len() == m * n, "partials shape");
            partials
                .into_iter()
                .map(|cell| cell.last().copied().ok_or_else(|| anyhow::anyhow!("k > 0 yields a partial")))
                .collect()
        }
    }
}

/// Per-cell running accumulators (diagnostics only): B200 -> one per 32-product
/// group; H100 -> one per rank-32 atom (`RNE(total + local)` projections).
pub fn device_matmul_fp8_partials(device: Device, a: &[u8], b: &[u8], m: usize, n: usize, k: usize) -> Result<Vec<Vec<f32>>> {
    match device {
        Device::H100 => H100 {}.matmul_fp8_partials(a, b, m, n, k),
        Device::B200 => B200 {}.matmul_fp8_partials(a, b, m, n, k),
    }
}

/// Upstream `sample_noise` (the verifier's noise-line draw) for given seeds.
pub fn sample_noise_factors(k: usize, rank: u16, seed_a: Hash256, seed_b: Hash256, a_rows: &[u32], b_cols: &[u32]) -> (OperandNoise, OperandNoise) {
    let noise = sample_noise(k, rank, Sides { a: seed_a, b: seed_b }, a_rows, b_cols);
    (noise.a, noise.b)
}

/// Upstream `Fp8E4M3Quant::noisy_quantize` (A'/B' codes + per-row alpha/beta/l2).
#[allow(clippy::type_complexity)]
pub fn noisy_quantize(
    device: Device,
    codes: &[i8],
    scales: &[u16],
    noise: &OperandNoise,
    norms: &[(u16, u16)],
) -> Result<(Vec<u8>, Vec<u16>, Vec<u16>, Vec<u16>)> {
    let built = Fp8E4M3Quant::new(device).noisy_quantize(codes, scales, noise, norms)?;
    Ok((built.noised_part, built.alpha, built.beta, built.l2))
}
