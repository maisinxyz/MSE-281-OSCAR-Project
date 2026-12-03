# Requirements trace (copy of docs/IMPLEMENTATION_PLAN.md §14, with status)

Status values: **todo** · **in progress** · **done** (Verify passed + AI log line written) · **cut**. Update as steps finish.

**Physical modelling and numerical solution (20)**

| Requirement | Plan step(s) | Status |
|---|---|---|
| FBDs + assumptions, both configurations | paper (PAPER_WORK 1.1–1.2, 2.1–2.3) | **todo — group (mathematical report, deliverable 1)** |
| First-order state equations | §4.3, S2.1, S3.1, S3.4, S5.5 | done (MATLAB-verified Dec 3, `verify_all` 280/280) |
| Engaged step and sine demos (prescribed yₘ) | S3.3 | done (MATLAB-verified Dec 3, `verify_all` 280/280) — `cp2_engaged_step.png`, `cp2_engaged_sine.png` |
| Own ode45 integration, discontinuity splitting | S1.3 | done (2026-11-23, test_simulate) |
| Underdamped / critical / overdamped | S2.2 | done (test_free_msd, cp1_damping_cases.png) |
| Independent time-domain verification | S2.2, S3.1 tests | done (MATLAB-verified Dec 3, `verify_all` 280/280) — closed forms in test_free_msd, test_engaged |

**Lab 1/2 data and time-domain identification (20)**

| Requirement | Plan step(s) | Status |
|---|---|---|
| Own records, labelled | S1.4, Tab 6 | done (MATLAB-verified Dec 3, `verify_all` 280/280) — loaders + Lab Data tab |
| Log decrement raw vs corrected, flags | S2.3, S2.5 | done (test_log_decrement, lab1_identification.csv) |
| Overlay + adjusted equivalent viscous | S2.6 | done (cp1_lab1_overlay.png, lab1_overlay_residuals.csv) |
| k/m_extra with uncertainty | S2.4 | done (test_fit_k_mextra; see DESIGN_LOG S2.4) |
| Dry-friction amplitude dependence | S2.7 | done (REQ part; EXT split deferred) |
| Step import, metrics, "not applicable" | S3.6, S3.7 | done (MATLAB-verified Dec 3, `verify_all` 280/280) — S3.6/S3.7, `cp2_partA_metrics.csv` |
| Applicability check beside every number | S2.3, S3.6, S4.5 | done (MATLAB-verified Dec 3, `verify_all` 280/280) |

**FRF, likely order and parameter identification (25)**

| Requirement | Plan step(s) | Status |
|---|---|---|
| Correct I/O TFs, never mixed | S4.1 | done (MATLAB-verified Dec 3, `verify_all` 280/280) — frf_theory, test_frf |
| Magnitude + phase, theory and simulation | S4.1, S4.2 | done (MATLAB-verified Dec 3, `verify_all` 280/280) |
| Poles (and zeros) in the s-plane | S4.4, Tab 4 | done (2026-11-25, `demo_cp3` part 2 → `cp3_splane.png`; test_poles_zeros MATLAB pass) |
| Pointwise with normalization, 1−a check, readout below graphs | S4.5, Tab 3 | done (MATLAB-verified Dec 3, `verify_all` 280/280) — Frequency Response tab readout |
| Several frequencies, constant on ideal model, low-frequency sensitivity | S4.6 | done (MATLAB-verified 2026-11-25; `tests/demo_cp3.m` part 1 → `cp3_pointwise_sensitivity.png`, `cp3_pointwise_ideal.csv`) |
| Order hypothesis with limits (Case C zero) | S4.7 | done (MATLAB-verified 2026-11-25, test_order_hypothesis 178/178; `tests/demo_cp3.m` part 2 → `cp3_order_hypothesis.csv`) |
| Experimental comparison X/Yₘ + X/F, X/U "not available" | S4.8 | done (MATLAB-verified 2026-11-25; `tests/demo_cp3.m` part 2 → `cp3_lab2_XYm.png`, `cp3_lab2_XF.png`, `cp3_pointwise_lab2.png`, `cp3_pointwise_lab2.csv`; `test_lab2_xym_points` 4/4) |
| Independent FRF verification | S4.2 | done (MATLAB-verified Dec 3, `verify_all` 280/280) — frf_by_simulation vs frf_theory (test_frf) |
| [EXT] LS identification | S4.9 | cut (optional extension; handout: optional only after required elements) |

**Friction, accelerometer and RC filter (15)**

| Requirement | Plan step(s) | Status |
|---|---|---|
| Friction ON/OFF + magnitude, equivalent viscous | S5.1 | done (MATLAB-verified Dec 3, `verify_all` 280/280) — Simulate tab Friction card |
| Decay, step behaviour, input amplitude | S5.2, S3.9 | done (MATLAB-verified 2026-11-25; `tests/demo_cp4.m` part 1 → `cp4_friction_decay.png`, `cp4_friction_zeta_vs_amplitude.png`; step = S3.9 `cp2_friction_step_sine.png`) |
| Accelerometer and RC integrated as states | S5.3–S5.5 | done (MATLAB-verified 2026-11-25; `tests/test_sensors.m` 7, `tests/test_full_model.m` 6) |
| Reading-only vs real-motion demonstrations | S5.6 | done (MATLAB-verified 2026-11-25; test `tests/test_full_model.m`; figure `cp4_sensor_reading_only.png` from `demo_cp4` part 2: ωa 800→300 and R×10 move the cart ≤ 3e-12 of peak x, â/vf change 82 %/76 %; Fc 0→0.05 N moves the cart 33 %) |
| Time + frequency comparison, attenuation vs lag | S5.7 | done (MATLAB-verified 2026-11-25; `tests/demo_cp4.m` part 2 → `cp4_sensor_time.png`, `cp4_sensor_frf.png`, `report/tables/cp4_sensor_tradeoff.csv`: RC 1e4/3e4/1e5 Ω → lag 10.0/29.3/81.6 ms at 1.42 Hz, 50 Hz gain −10.4/−19.5/−30.0 dB) |
| Viscous vs Coulomb vs mixed decay, peak-vs-number and phase-plane plots (lecture) | S5.2 | done (MATLAB-verified 2026-11-25; `cp4_friction_decay.png`, `cp4_friction_phase_plane.png`, `cp4_friction_lab1_overlay.png`, `report/tables/cp4_friction_peaks.csv`) |
| [EXT] Coulomb with sticking / smooth tanh | S5.1 | done (labelled optional extension) |

**MATLAB digital twin interface (10)**

| Requirement | Plan step(s) | Status |
|---|---|---|
| All §8.4 panels | §11.1 | done (MATLAB-verified Dec 3, `verify_all` 280/280) — 6 tabs |
| Animation + engaged/disengaged | S6.2 | done (core MATLAB-verified 2026-11-25, `test_app_core`) |
| Import/export with provenance | S6.8 | done (MATLAB-verified Dec 3, `verify_all` 280/280) — tab_data, test_tab_data |
| Readable displays with units | S6.2 | done (core MATLAB-verified 2026-11-25) |
| GUI = standalone numbers | S6.9 | done (MATLAB-verified Dec 3, `verify_all` 280/280) — test_app_smoke |

**Validation, report, demo (10)**

| Requirement | Plan step(s) | Status |
|---|---|---|
| §9 table | S7.1 | done (MATLAB-verified Dec 3, `verify_all` 280/280) — `validation_table.csv` |
| Adjust/evaluate | S7.2 | done (MATLAB-verified Dec 3, `verify_all` 280/280) — `adjust_evaluate.csv` |
| ≥ 2 discrepancies | S7.3 | done (MATLAB-verified Dec 3, `verify_all` 280/280) — 5 items in VALIDATION_REPORT §5 |
| AI disclosure | S0.4, S8.2 | running log `docs/AI_LOG.md` (complete to Dec 3) |
| Short validation report (separate) | S8.2b | drafted, numbers re-checked against the Dec 3 MATLAB run (`report/VALIDATION_REPORT.md`) |
| Demo rehearsal | S8.3 | running order in `docs/APP_GUIDE.md` §4; rehearsal by the group |

## S6.10 manual click-through (tick before every code freeze)

| Date | Tabs | Input types | Engaged switch | Friction toggle | FRF click | CSV import | Export | Checked by |
|---|---|---|---|---|---|---|---|---|
