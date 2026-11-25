# AI-use log (syllabus §11, handout §12)

One line per generated file. The report's AI-use statement is built from this table.
"Human check" is filled in by the group member who reviewed the file (leave blank until done).

| Date | File | What the AI (Claude Code, Claude Opus 5.5) generated | Verified by | Human check |
|---|---|---|---|---|
| 2026-11-23 | `startup_oscar.m` | Whole file (path setup) | `which oscar_params` resolves after startup | |
| 2026-11-23 | `run_all_tests.m` | Whole file (runs tests/test_*.m, errors on failure) | Exit 0 on pass; exit 1 with a deliberately failing test | |
| 2026-11-23 | `docs/DESIGN_LOG.md`, `docs/AI_LOG.md`, `docs/REQUIREMENTS_TRACE.md` | Log skeletons; D1–D11 and §14 copied from the plan | Read through | |
| 2026-11-23 | `analysis/source_label.m` | Whole file (standard source strings §4.6) | Used by test_params | |
| 2026-11-23 | `analysis/unit_conv.m` | Whole file (single unit-conversion table) | Spot checks; test_loaders (S1.4) | |
| 2026-11-23 | `models/oscar_params.m` | Whole file (presets, units/src bookkeeping, overrides) | `tests/test_params.m` 9/9 | |
| 2026-11-23 | `tests/test_params.m` | Whole file (S1.1 verify) | Watched fail (function missing), then pass | |
| 2026-11-23 | `analysis/make_input.m` | Whole file (input struct: free/step/sine/array kinds, breaks, jumps, desc) | `tests/test_inputs.m` 11/11 | |
| 2026-11-23 | `tests/test_inputs.m` | Whole file (S1.2 verify) | Watched fail (function missing), then pass | |
| 2026-11-23 | `models/cart_accel.m` | Whole file (the single cart force balance: free / engaged / Case C / Case A + friction) | `tests/test_simulate.m` | |
| 2026-11-23 | `models/free_msd_rhs.m`, `engaged_rhs.m`, `force_msd_rhs.m`, `motor_rhs.m`, `accel_rhs.m`, `rc_rhs.m`, `full_rhs.m` | Whole files (state-equation RHSs with documented states/units) | `tests/test_simulate.m` (structural); closed-form tests come in S2.2, S3.1, S3.4, S5.3–S5.5 | |
| 2026-11-23 | `models/friction_force.m` | Whole file (eqviscous, coulomb_stick force law, coulomb_tanh) | Smoke run in `test_simulate`; full test in S5.1 | |
| 2026-11-23 | `analysis/oscar_simulate.m` | Whole file (RHS selection, break splitting, Case C jump, MaxStep, eqviscous references, deval grid, res struct) | `tests/test_simulate.m` 11/11 | |
| 2026-11-23 | `tests/test_simulate.m` | Whole file (S1.3 verify + structural checks) | Watched fail (functions missing), then pass | |
| 2026-11-23 | `data/lab2/partB_force_sweep_XF/xf_sweep_summary_transcribed.csv` | New transcription file with provenance comment lines (D10); 8 rows typed from the plan | Every value checked against the .docx text (textutil); phase = −360·f·delay to ±0.02° | |
| 2026-11-23 | `data/README.md` | Added the X/F file's section (existing text unchanged) | Read through | |
| 2026-11-23 | `analysis/load_lab1_peaks.m` | Whole file (offset correction, clipped/rest_approx flags, D2 = Fig 9, D2_alt) | `tests/test_loaders.m` | |
| 2026-11-23 | `analysis/load_lab2_sim.m` | Whole file (TA raw export → SI struct, input by true name) | `tests/test_loaders.m` | |
| 2026-11-23 | `analysis/load_lab2_summary.m` | Whole file (X/Ym summary de-duplication + X/F transcription; X/U refused) | `tests/test_loaders.m` | |
| 2026-11-23 | `analysis/load_any_csv.m` | Whole file (generic import with unit mapping, mandatory source label) | `tests/test_loaders.m` | |
| 2026-11-23 | `analysis/unit_conv.m` (edit) | Added `'SI'` target (returns the SI unit name) for the generic importer | `test_loaders/testLoadAnyCsv` | |
| 2026-11-23 | `tests/test_loaders.m` | Whole file (S1.4 verify) | Watched fail (functions missing), then pass 10/10 | |
| 2026-11-23 | `.gitignore` | Whole file (excludes `mse 281 lab info/`, `old-web-repo/`, OS/MATLAB clutter) | `git status` checked: no private folder staged; privacy scan found no student numbers/emails | |
| 2026-11-23 | `tests/test_free_msd.m` | Whole file (S2.2 verify: closed-form CROSS-CHECK under/critical/over, energy, RHS = state equations) | 5/5 pass; mutation check (k0 × 1.0001) fails 5/5 | |
| 2026-11-23 | `tests/demo_cp1.m` (part 1) | Three damping cases figure `report/figures/cp1_damping_cases.png` | Figure inspected | |
| 2026-11-23 | `analysis/log_decrement.m` | Whole file (n-cycle log decrement, refusals, clipped flag) | `tests/test_log_decrement.m` 11/11 (hand values B2/D1/D2) | |
| 2026-11-23 | `analysis/find_peaks_simple.m` | Whole file (interior maxima + parabolic refinement, min-height guard) | `test_log_decrement` sine + tail tests; round trip in `test_free_msd` | |
| 2026-11-23 | `tests/test_log_decrement.m`, `tests/test_free_msd.m` (round-trip test added) | S2.3 verify + S2.2 round trip | Watched fail (functions missing), then 17/17 | |
| 2026-11-23 | `analysis/fit_k_mextra.m` | Whole file (1/ωn² line fit, Td bands one-at-a-time + worst case, two-point fits, k0_medium, raw-ζ and ωd-only comparisons, assumptions) | `tests/test_fit_k_mextra.m` 6/6 | |
| 2026-11-23 | `tests/test_fit_k_mextra.m` | Whole file (S2.4 verify) | Watched fail (function missing), then pass | |
| 2026-11-23 | `analysis/lab1_id_table.m` | Whole file (raw vs corrected identification table with flags) | `test_lab1_identification/testTableShapeAndValues` | |
| 2026-11-23 | `tests/test_lab1_identification.m` | Whole file (S2.5–S2.7 checks) | Written before each function; table test watched fail then pass | |
| 2026-11-23 | `tests/demo_cp1.m` (part 2) | Prints S2.4 fit + bands + assumptions, S2.5 table; writes `report/tables/lab1_identification.csv` | Output read | |
| 2026-11-23 | `analysis/lab1_overlay.m` | Whole file (simulate from first measured peak, match model/measured peaks, residuals) | `test_lab1_identification` overlay tests (B2 adjust exact; D1 residual sign) | |
| 2026-11-23 | `tests/demo_cp1.m` (part 3) | Overlay figure `cp1_lab1_overlay.png`, residual table `lab1_overlay_residuals.csv` | Figure inspected; residuals B2 0/0, D1 −1.77 mm, D2 −5.07/−3.32 mm | |
| 2026-11-23 | `analysis/lab1_dry_friction.m` | Whole file (corrected ζ per peak pair vs amplitude, trend, explanation) | `test_lab1_identification/testDryFrictionEvidence` (0.111/0.128/0.130/0.173) | |
| 2026-11-23 | `tests/demo_cp1.m` (part 4; S2.8 complete) | Dry-friction figure `cp1_dry_friction_zeta_vs_amplitude.png`; demo runs S2.2→S2.7 end to end | Figure inspected; 5/5 tests | |
| 2026-11-23 | `analysis/identify_oscar7.m` | Whole file (cached Lab 1 identification chain, measured-value overrides, provenance per value) | `test_params` OSCAR 7 tests | |
| 2026-11-23 | `models/oscar7_measured.m` | Whole file (fill-in register F1–F3 hook, all NaN) | `identify_oscar7` uses fit when NaN | |
| 2026-11-23 | `models/oscar_params.m` (edit) | OSCAR 7 presets switched on; PROVISIONAL fallback removed | `tests/test_params.m` 12/12 | |
| 2026-11-23 | `tests/test_params.m` (edit) | OSCAR 7 preset tests vs S2.4 values | Watched fail (4 new tests), then pass | |
| 2026-11-23 | `tests/demo_cp1.m` (part 3 edit, part 5) | Overlay now uses the `oscar7_1200g_medium` preset; prints identify_oscar7 + presets | Residual table byte-identical before/after | |
| 2026-11-24 | `tests/test_engaged.m` | Whole file (S3.1 verify: ym step and ym sine from rest vs closed form, steady state kc/(k0+kc)·Y0, sine gain/phase vs \|H\|, RHS = state equations, no cm without Case C, refuses disengaged) | Cloud session had no MATLAB: run under Octave 8.4 with a scratch shim for `functiontests`/`deval` (not committed); 6/6 non-Lab-1 tests pass; the two OSCAR 7 tests checked with hand-typed m/k0/c0 (Octave lacks `readtable`): step err 3e-9·Y0, gain err 6e-12; mutation kc × 1.0001 fails 6 tests. **Still to do: `run_all_tests` in MATLAB R2026b.** | |
| 2026-11-24 | `tests/demo_cp2.m` (part 1) | S3.3: OSCAR 7 engaged (kc ASSUMED = k0), yₘ step 10 mm at 0.2 s and yₘ sine 10 mm at 2 Hz; input yₘ and output x on separate labelled axes; prints parameters with sources; saves `cp2_engaged_step.png`, `cp2_engaged_sine.png` | Logic run under Octave with no-op graphics stand-ins and hand-typed OSCAR 7 numbers: step settles at 5.000 mm (= kc/(k0+kc)·Y0), sine steady amplitude 5.605 mm (= \|H(j4π)\|·A by hand); curves inspected in a scratch preview. **Still to do: run `demo_cp2` in MATLAB to make the PNGs and inspect them.** | |
| 2026-11-25 | `tests/test_caseC.m` | Whole file (S3.2 [EXT] verify: TA Case C preset values; ym step vs closed form with xd(0+) = cm·Y0/m; first peak vs zero-free prediction; sine vs (km + j cm ω)/(k1 − mω² + j c1 ω); cm = 0 reduces to the required model) | 5/5 pass under GNU Octave 8.4 with shims. MATLAB R2026b run passed 2026-11-25 (91/91) | |
| 2026-11-25 | `tests/demo_cp2.m` (part 1b) | S3.2 [EXT] figure `cp2_caseC_vs_required_step.png`: required vs Case C step, zero-free peak line, PO and ζ-from-PO printout | Octave dry run: PO 72.81 % vs 70.23 %, ζ from PO 0.1005 vs 0.1118. MATLAB R2026b run passed 2026-11-25 (numbers match); figures eye-checked by Vince + Claude 2026-11-25 (committed 603d696) | |
| 2026-11-25 | `tests/test_motor.m` | Whole file (S3.4 verify: ω, θ step vs closed forms; RHS = state equations; θ ramps (not a position servo); synthetic sine fit; frf_theory motor formulas; frf_by_simulation vs frf_theory for Ω/U, Θ/U at 0.5–30 Hz) | Watched fail (FRF functions missing), then 7/7 under GNU Octave 8.4 with shims; mutation (τ × 1.0001) fails 4/7. MATLAB R2026b run passed 2026-11-25 (91/91) | |
| 2026-11-25 | `analysis/frf_theory.m` | Whole file (all S4.1 ioTypes; phase as sum of factor angles so it never wraps; num/den returned) | `test_motor` motor rows; other ioTypes get their check in S4.2 `test_frf`. MATLAB R2026b run passed 2026-11-25 (91/91) | |
| 2026-11-25 | `analysis/frf_from_timeseries.m` | Whole file (sine/cosine/offset least squares, TA method) | `test_motor/testFrfFromTimeseriesSynthetic` (1e-10). MATLAB R2026b run passed 2026-11-25 (91/91) | |
| 2026-11-25 | `analysis/frf_by_simulation.m` | Whole file (ode45 sine runs, transient from slowest pole, last 5 cycles fitted, phase unwrapped and anchored) | `test_motor/testFrfBySimulationMatchesTheory`. MATLAB R2026b run passed 2026-11-25 (91/91) | |
| 2026-11-25 | `analysis/oscar_simulate.m` (edit) | eqviscous sine reference amplitude now calls `frf_theory` (closes the S1.3 ruling) | `test_simulate` 11/11 under Octave. MATLAB R2026b run passed 2026-11-25 (91/91) | |
| 2026-11-25 | `tests/demo_cp2.m` (part 2) | S3.4 motor step figure `cp2_motor_step.png`, FRF figure `cp2_motor_frf.png` (theory lines + ode45 markers), printed read-outs | Octave dry run: ω 10.0000, θ slope 10.0000, Ω/U 35.3553 / −45.00°, Θ/U 1.7678 / −135.00°, sim error 2e-6. MATLAB R2026b run passed 2026-11-25 (numbers match); figures eye-checked by Vince + Claude 2026-11-25 (committed 603d696) | |
| 2026-11-25 | `analysis/motor_to_ym.m` | Whole file (motor sim → crank ym = A sin θ → spline 'array' input with exact dym = A cos θ ω; prescribed, no cable-load feedback) | `test_motor_to_ym` 6/6 under GNU Octave 8.4 with shims; mutation (A × 1.0001) fails 2/6. MATLAB R2026b run passed 2026-11-25 (97/97) | |
| 2026-11-25 | `tests/test_motor_to_ym.m` | Whole file (S3.5 verify: ym vs closed-form θ; crank frequency K u0/2π; cart with interpolated ym = cart with exact ym handle; resonant crank amplitude = |X/Ym(jωn)|·A; non-u refused; make_input('motor_crank') points to motor_to_ym) | Watched fail (function missing), then pass. MATLAB R2026b run passed 2026-11-25 (97/97) | |
| 2026-11-25 | `tests/demo_cp2.m` (part 3; step-label fix) | S3.5 figure `cp2_motor_to_cart.png` ((a) ym step vs (b) motor step → crank → resonance), printed read-outs and the banner text; engaged-step x-label moved right | Octave dry run: (a) 4.999 mm, (b) 55.88 vs 55.90 mm; Octave render inspected. MATLAB R2026b run passed 2026-11-25 (97/97); figure eye-checked | |
| 2026-11-25 | `analysis/step_metrics.m` | Whole file (x_initial/x_final, PO with 0.5 % noise threshold, tp, Td from successive peaks, ζ1/ωd1/ωn1, 10–90 % rise, ±2 % settling, applicability flags + reasons + definitions) | `test_step_metrics` 6/6 under GNU Octave 8.4 with shims. Function was written before the test was run (procedure deviation); mutation check instead: settling band 2 % → 2.1 % fails 3/6. MATLAB R2026b run passed 2026-11-25 (103/103) | |
| 2026-11-25 | `tests/test_step_metrics.m` | Whole file (S3.6 verify on simulated Part A c4/c20: PO 48.64 %, Td, ζ, ωn, rise 0.137, settling 1.890; c20 not applicable + reason; one-peak; noise threshold; negative step/offset; definitions) | Values reproduce the plan's TA numbers (PO 48.640, Td 0.7207, ζ 0.2236, ωn 8.944, rise 0.1375/0.4421, settling 1.8903/0.7947). MATLAB R2026b run passed 2026-11-25 (103/103) | |
| 2026-11-25 | `tests/demo_cp2.m` (part 4) | S3.6 printed metrics table for the two simulated Part A steps with the not-applicable note | Octave dry run (values above). MATLAB R2026b run passed 2026-11-25 (103/103) | |
| 2026-11-25 | `startup_oscar.m` (edit) | Skip path folders that do not exist (app/ before Phase 6) | Trivial; next MATLAB run should show no 'app' warning | |
