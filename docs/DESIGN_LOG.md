# Design log — OSCAR 7 Digital Twin

Dated decisions. D1–D11 are copied from `IMPLEMENTATION_PLAN.md` §2. Implementation rulings (choices made while
building, where the plan was silent or didn't match the data) follow, each with what it costs if wrong.

## Decisions (settled before coding)

| # | Date | Decision | Source |
|---|---|---|---|
| D1 | 2026-11-23 | MATLAB only, `ode45`. No Simulink. | Vince, handout §2 |
| D2 | 2026-11-20 | OSCAR ID = **7**. | Vince |
| D3 | 2026-11-20 | Lab 2 data = TA idealized simulator. X/U → "not available (no PWM data)"; Lab 2 FRF row becomes TA X/Yₘ. | Vince, TA simulator note |
| D4 | 2026-11-20 | No Lab 1 time series. Lab 1 overlay = simulated x(t) with measured peak points. | Vince |
| D5 | 2026-11-20 | Per-disk mass irrelevant; m_extra identified from the 1/ωn² fit. | Vince |
| D6 | 2026-11-23 | D2 peaks = Fig 9 trace values 38.58 / 22.95 / 14.336 mm, rest 7.6 mm. CSV row kept as flagged alternative. | Vince |
| D7 | 2026-11-23 | GUI = programmatic `uifigure` classdef app. | Vince |
| D8 | 2026-11-23 | Motor τ = 0.05 s, K = 50 rad/s per unit command, ASSUMED. | Vince |
| D9 | 2026-11-23 | Friction is not double-counted (plain preset: c0 equivalent viscous, friction OFF; `_dry` preset: viscous part + Fc). | Review |
| D10 | 2026-11-23 | TA X/F force sweep (Lab 2 measurement sheet) added as a summary-only dataset. | Review |
| D11 | 2026-11-23 | Due Mon Dec 7 2026. | Vince |

## Implementation rulings

Format: **Step — Ruling: what was decided — why — cost if wrong.**
- **S0.2 — Ruling:** MATLAB MCP server not connected this session ("no valid MATLAB environments"); all verification runs use the plan's fallback `matlab -batch`. Installed toolboxes: **MATLAB only** (no Control System Toolbox), so the optional S7.5 CROSS-CHECK must use closed forms, not `step`/`bode`. — cost if wrong: none (fallback is the documented runner).
- **S0.3 — Ruling:** `run_all_tests` runs only `tests/test_*.m` (not `runtests('tests')`), because `runtests` would also execute the `demo_cp*.m` scripts that live in `tests/`. — cost if wrong: a test not named `test_*` is silently skipped.
- **S1.1 — Ruling:** demo presets need OSCAR 7's m and k0, which only exist after S2.9. Until then they use the plan's estimates (m 1.374 kg, k0 948 N/m) with src = "PROVISIONAL … replaced by identify_oscar7 in S2.9"; `oscar_params` switches automatically once `identify_oscar7` exists. — cost if wrong: demo c0 values shift slightly after S2.9 (ζ stays exact).
- **S1.1 — Ruling:** provenance keys for nested fields are the path joined by `_` (`p.src.fric_Fc`). Case A presets store total k = k1 + k2 in `k0` and c in `c0`. Added `fric.wref` (NaN = automatic) beside `fric.Xref`, since c_eq = 4Fc/(πωX) needs both. — cost if wrong: renames only.
- **S1.2 — Ruling:** added kinds `step_u`/`sine_u` (motor alone), `step_xdd`/`sine_xdd` (accelerometer alone) and `step_va`/`sine_va` (RC alone), because S1.3's `oscar_simulate` must run the `motor`, `accel_only` and `rc_only` subsystems and each needs a named input. Inputs carry generic `fun`/`dfun` handles plus the plan's named aliases (`in.ym`, `in.F`, …; unused ones are `[]`), and `break_jumps` for the Case C velocity jump. — cost if wrong: extra kinds unused by the GUI.
- **S1.2 — Ruling:** `'motor_crank'` raises `make_input:needsMotorToYm` until S3.5, since the crank input needs `motor_to_ym(p, u_in, tspan)` (which needs p and tspan, not available to `make_input`). The GUI will call `motor_to_ym` directly. — cost if wrong: one extra branch to wire in S3.5.
- **S1.3 — Ruling:** the RHS functions (`free_msd_rhs`, `engaged_rhs`, `force_msd_rhs`, `motor_rhs`, `accel_rhs`, `rc_rhs`, `full_rhs`) and `friction_force` were written in S1.3, earlier than their phase steps, because S1.3's Verify ("runs without error for each subsystem") cannot pass without them. Each is a one-line call into `cart_accel` or a single equation. Their closed-form tests stay in S2.2 / S3.1 / S3.4 / S5.1 / S5.3–S5.5, and those steps are not done until the tests pass. — cost if wrong: none; the plan's per-phase tests still gate them.
- **S1.3 — Ruling:** inside each ode45 segment the input is evaluated with t clamped to [ta + 1e-9·L, tb − 1e-9·L]. Dormand–Prince evaluates stage 6 at t + h, so without the clamp the last step before a step onset would see the post-step value. For continuous inputs the clamp changes values by ≈ A·ω·1e-9·L (negligible). — cost if wrong: a 1e-9-scale input error at segment ends.
- **S1.3 — Ruling:** `oscar_simulate` refuses physically meaningless pairs (ym input on a disengaged cart, force input on an engaged cart, wrong input for motor/accel/RC alone) with `oscar_simulate:badInput`, instead of silently ignoring the input. `coulomb_stick` is refused (`oscar_simulate:notYet`) until the S5.1 event loop exists. The `coulomb_tanh` MaxStep rule is also deferred to S5.1. — cost if wrong: GUI must catch these errors (it wraps Run in try/catch anyway).
- **S1.3 — Ruling:** eqviscous reference values are resolved inside `oscar_simulate` (S5.1's rule), using a local friction-free |H(jω)| for sine inputs. S4.1's `frf_theory` should replace that local formula when it exists. — cost if wrong: two copies of one transfer function until S4.1.
- **S1.4 — Ruling:** the X/Yₘ summary CSV is *not* "header + duplicate 1 Hz row" as the plan and `data/README.md` describe. It is a header + **three** rows (1, 1.25, 1.5 Hz), then the header again + all nine rows. The loader keeps the block after the last header (9 rows, as the plan expects) and asserts the leading three rows equal their repeats (`S.duplicate_block_matches`, true). — cost if wrong: none; the final block is complete.
- **S1.4 — Ruling:** `data/README.md` gained a section for the new X/F file, as S1.4 instructs; this is documentation, not a raw-data edit. All raw data files were verified byte-identical to their originals after Phase 1. — cost if wrong: none.
- **S1.4 — Ruling:** `load_lab2_sim` takes the input from `reference_value_SI` for Part A (`F_N`) and from `motor_displacement_m`/`motor_velocity_m_s` for Part B (`ym_m`, `dym_m_s`). Data are already SI; the conversions are explicit identity calls to `unit_conv` so the one-place rule holds. — cost if wrong: none for these files.
- **S1.4 — Ruling:** `load_any_csv` refuses to load without `map.source` (a `source_label` key), so imported data can never appear unlabelled. — cost if wrong: one extra field in the GUI import dialog.
- **2026-11-23 — Version control:** local git repo initialised (branch `main`). `.gitignore` excludes `mse 281 lab info/` (student numbers, S0.5), `old-web-repo/` (its own public repo), `.DS_Store`, `*.asv`, `*.mex*`, `slprj/`, `*.autosave`, `.Rhistory`, `.superpowers/`, `.claude/settings.local.json`. Any remote must be **private** (course PDFs are tracked). From now on each plan step is committed separately ("S2.3: …").
- **S2.2 — Note:** `free_msd_rhs` existed since S1.3, so `test_free_msd` passed on first run; a mutation check (stiffness × 1.0001 in `cart_accel`) made all 5 tests fail, so they are sensitive. Report figures force `theme(fig,'light')` (R2026b defaults to dark).
- **S2.4 — Ruling: ωn uses the offset-corrected ζ** (ωn = ωd/√(1−ζ_corr²)). Result: k_small 421.7 N/m, m_extra 0.1733 kg, **k0_medium 970.2 N/m** (plan: 419 / 0.174 / 948, which come from the raw-ζ ωn; reproduced as `fk.alt_raw_zeta`). Why: the twin's c0 comes from the corrected ζ (S2.9), and only with the same ζ in ωn does the model reproduce the measured B2 period (26.18 rad/s); mixing raw-ζ ωn with corrected-ζ c0 would put the simulated ωd at 25.87 rad/s and the overlay would drift in phase. — cost if wrong: k0 ≈ 2.3 % high, inside the band either way.
- **S2.4 — Ruling: bands.** The plan's k band (390–455) is matched by moving one run's Td at a time by ±0.005 s → `k_band` 395–452 N/m, `m_extra_band` 0.119–0.235 kg, `k0_band` 931–1014 N/m. Moving all runs at once gives a worst case `k_band_worst` 377–479 N/m, `m_extra_band_worst` 0.055–0.324 kg, `k0_band_worst` 851–1123 N/m; both are reported. The plan's m_extra band 0.11–0.27 matches neither exactly (it sits between them). — cost if wrong: band wording in the report.
- **S2.4 — Ruling: two-point fits** with corrected ζ give 0.105 / 0.162 / 0.219 kg. The plan's 0.12 / 0.17 / 0.22 come from ωn = ωd (damping ignored), reproduced as `fk.alt_wd_only` (0.124 / 0.171 / 0.217). — cost if wrong: none; both are shown.
- **S2.6 — Ruling:** added `analysis/lab1_overlay.m` (not in the §4.2 contract table) so the overlay's peak matching and residuals live in a function, not in the demo script (CLAUDE.md rule 3). — cost if wrong: one extra file.
