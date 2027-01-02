# Engine Sounds Measurement Report

- **Profiles**: 26
- **Cars mapped**: 130
- **Engines folder size (excl. `.import`)**: 7.28 MB (limit: 8.00 MB)
- **Open failures**: 0

## Status

All measurement checks passed with zero open failures.

## Per-Profile Measurements

| Profile | Expected Mid Freq (Hz) | Harmonic SNR | Max Seam Ratio | 300–3kHz Ratio | Stock Mid RMS (dB) |
|---|---:|---:|---:|---:|---:|
| `i3_kei` | 120.0 | 33333.4x | 0.56 | 0.48 | -19.37 |
| `i4_economy` | 126.7 | 68689.3x | 0.65 | 0.39 | -19.33 |
| `i4_highrev` | 166.7 | 125149.9x | 1.24 | 0.54 | -19.36 |
| `i4_turbo` | 140.0 | 196075.8x | 0.80 | 0.28 | -19.28 |
| `i5_turbo` | 175.0 | 49520.8x | 0.68 | 0.45 | -19.30 |
| `flat4` | 140.0 | 15688.6x | 1.13 | 0.30 | -19.41 |
| `rotary` | 173.3 | 18801.9x | 1.31 | 0.65 | -19.39 |
| `i6_na` | 215.0 | 218428.9x | 1.58 | 0.26 | -19.25 |
| `i6_turbo` | 210.0 | 95792.7x | 1.58 | 0.72 | -19.29 |
| `v6_na` | 210.0 | 31038.7x | 1.09 | 0.49 | -19.36 |
| `v6_turbo` | 205.0 | 15216.2x | 1.21 | 0.49 | -19.33 |
| `flat6` | 230.0 | 221948.5x | 0.72 | 0.34 | -19.30 |
| `v8_classic` | 226.7 | 10173.4x | 0.99 | 0.29 | -19.41 |
| `v8_modern` | 253.3 | 17294.4x | 0.73 | 0.43 | -19.36 |
| `v8_supercharged` | 246.7 | 14292.3x | 1.19 | 0.32 | -19.41 |
| `v8_highrev` | 320.0 | 9236.8x | 1.13 | 0.77 | -19.42 |
| `v8_flatplane` | 333.3 | 29445.1x | 0.54 | 0.89 | -19.36 |
| `v10_exotic` | 433.3 | 126771.8x | 0.78 | 0.95 | -19.31 |
| `v10_muscle` | 291.7 | 10453.6x | 0.99 | 0.40 | -19.32 |
| `v12_gt` | 400.0 | 46361.2x | 0.98 | 0.92 | -19.30 |
| `v12_exotic` | 560.0 | 11042.3x | 0.64 | 0.77 | -19.27 |
| `w16` | 506.7 | 28525.2x | 1.04 | 0.28 | -19.28 |
| `electric` | 212.0 | 528393.8x | 1.24 | N/A (EV) | -23.80 |
| `electric_hyper` | 340.9 | 120286.3x | 1.23 | N/A (EV) | -21.46 |
| `diesel_truck` | 107.5 | 94643.6x | 0.33 | 0.39 | -19.48 |
| `kart_single` | 40.0 | 72549.3x | 0.39 | 0.55 | -19.52 |

## Loudness Spread Across Combustion Profiles (limit: 2.0 dB)

| Level | Layer | Spread (dB) |
|---|---|---:|
| `budget` | `high` | 0.15 |
| `budget` | `idle` | 0.33 |
| `budget` | `low` | 0.17 |
| `budget` | `mid` | 0.15 |
| `drift_wizard` | `high` | 0.26 |
| `drift_wizard` | `idle` | 0.33 |
| `drift_wizard` | `low` | 0.18 |
| `drift_wizard` | `mid` | 0.20 |
| `pro` | `high` | 0.22 |
| `pro` | `idle` | 0.32 |
| `pro` | `low` | 0.20 |
| `pro` | `mid` | 0.18 |
| `sport` | `high` | 0.22 |
| `sport` | `idle` | 0.31 |
| `sport` | `low` | 0.11 |
| `sport` | `mid` | 0.17 |
| `stock` | `high` | 0.32 |
| `stock` | `idle` | 0.56 |
| `stock` | `low` | 0.36 |
| `stock` | `mid` | 0.27 |

## 10 Closest Profile Pairs (Mid+High Normalized Log-Spectrum Cosine)

| Rank | Profile A | Profile B | Cosine Similarity |
|---:|---|---|---:|
| 1 | `i4_highrev` | `v8_flatplane` | 0.9250 |
| 2 | `rotary` | `v8_flatplane` | 0.8054 |
| 3 | `i4_highrev` | `rotary` | 0.7930 |
| 4 | `i6_turbo` | `electric` | 0.7569 |
| 5 | `v8_modern` | `v8_supercharged` | 0.7407 |
| 6 | `i3_kei` | `flat6` | 0.7124 |
| 7 | `i4_turbo` | `flat4` | 0.6948 |
| 8 | `i6_na` | `v10_exotic` | 0.6864 |
| 9 | `i6_turbo` | `v6_na` | 0.6335 |
| 10 | `v8_classic` | `v10_muscle` | 0.6331 |
