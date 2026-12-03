# TODO — OSCAR Digital Twin (MATLAB)

Do these in order. Each subsystem becomes a standalone, tested `.m` function before it goes into the GUI.
See CLAUDE.md for the hard rules and `docs/PHYSICS_NOTES.md` for the equations. Due **Mon Dec 7 2026**. Paper derivations are tracked separately in `PAPER_WORK_TODO.md`.

## 0. Inputs and decisions (full plan in IMPLEMENTATION_PLAN.md)

- [x] OSCAR ID = **7** (confirmed 2026-11-20)
- [x] Per-disk mass is irrelevant: use recorded load masses; identify the cart's own mass m_extra from the 1/ωn² fit
- [x] Lab 1 raw time series: **none exist**. The overlay uses the measured peak points on the simulated curve
- [x] Lab 2 = TA simulation is the **intended** dataset. X/U is replaced by simulated X/Yₘ (simulator's own adaptation note)
- [x] Handout and Lab 2 manual equations verified against `docs/PHYSICS_NOTES.md` (rendered, OCR'd, visually checked)
- [ ] **Remind Vince:** resolve the Lab 1 **trial order / mass assignment** conflict (Table 1 vs Appendix 5) and the **D2 peak** conflict
- [ ] Decide GUI technology: programmatic `uifigure` app vs App Designer `.mlapp` (plan §9.1)
- [ ] Motor τ, K: lecture-note values or labelled assumed values (plan §12)
- [x] Due date: **Mon Dec 7 2026** (last day of classes)
- [ ] Confirm the submission format on Canvas

## Checkpoint 1: unpowered free response

- [ ] `models/oscar_params.m`: parameter struct with sources and units (Lab 1 config presets plus an illustrative preset)
- [ ] `models/free_msd_rhs.m`: two-state ODE, x1 = x, x2 = ẋ
- [ ] `analysis/simulate_free.m`: ode45 free response from x0, v0
- [ ] Demo presets: underdamped / critically damped / overdamped (handle ζ = 1 cleanly)
- [ ] `analysis/load_lab1_peaks.m`: read the CSV (skip `#` lines), keep raw and offset-corrected peaks, and flag clipping and the D2 conflict
- [ ] `analysis/log_decrement.m`: ωd, δ, ζ0, ωn0, k0 = mωn0², c0 = 2mζ0ωn0. Refuse (with a reason) when there are fewer than 2 valid peaks
- [ ] Lab 1 overlay: peaks-only for now (time series when found). Explain discrepancies and tune equivalent viscous c0
- [ ] Short discussion: why log decrement isn't amplitude-independent with dry friction
- [ ] `tests/test_free_msd.m`: compare against the closed-form solution (underdamped/critical/overdamped)

## Checkpoint 2: engaged motor/cable + step

- [ ] `models/engaged_rhs.m`: m ẍ + c0 ẋ + (k0+kc) x = kc yₘ(t), with yₘ given as a function handle (step / sine / array)
- [ ] `tests/demo_cp2.m` part 1 (S3.3): engaged yₘ step 10 mm + yₘ sine 10 mm at 2 Hz, OSCAR 7 with assumed kc (written; run in MATLAB to produce `cp2_engaged_*.png`)
- [x] Optional flag: Case C cable damping `cm` (labelled extension), including how the ẋ(0+) = cm Y0/m step jump is handled (S3.2: `test_caseC`)
- [x] `models/motor_rhs.m`: τ ω̇ + ω = K u, θ̇ = ω. Time response and FRF on their own. Note that it is not a position servo (S3.4)
- [x] Idealized motor→cart demo. State whether yₘ is prescribed or includes cable-load feedback. No PWM→cart claim (S3.5 `motor_to_ym`, demo_cp2 part 3)
- [x] `analysis/load_lab2_sim.m`: read TA CSVs and keep `data_source` and units
- [x] `analysis/step_metrics.m`: PO, Td, ζ1, ωn1 only when underdamped. Otherwise rise/settling plus "not applicable" (S3.6)
- [x] Apply to TA Part A trial 1 (expect ζ ≈ 0.2236, ωn ≈ 8.94) and trial 2 (overdamped → PO not applicable) (S3.7)
- [x] Δk, Δc between Lab 1 and Lab 2: **not reliably identifiable** with current data (different system), so explain why (S3.8 `delta_kc`)
- [x] Friction in the engaged step and sine: Coulomb stick band vs equivalent viscous, amplitude-dependent gain (S3.9 `test_friction_engaged`, demo_cp2 part 7)
- [ ] `tests/test_engaged.m` (written S3.1, Octave-checked; run in MATLAB), `tests/test_motor.m` (written S3.4, Octave-checked; run in MATLAB)

## Checkpoint 3: FRF, order and identification

- [x] `analysis/frf_theory.m`: H(jω) for the chosen input/output (normalized 2nd order, X/Yₘ with/without cm, X/F)
- [x] `analysis/frf_by_simulation.m`: ode45 sine runs, drop transients, sine-fit amplitude and phase (independent check vs theory) (S4.2)
- [x] `analysis/frf_from_timeseries.m`: sine-fit the TA raw sweep files. Keep the 1.25/1.5/1.75 Hz points summary-only (S4.3)
- [x] `analysis/pointwise_id.m`: a, b, ωn, ζ with the 1−a > 0 guard, the φ = −90° case, and a validity note (not valid for Case C / X/U) (S4.5); S4.6 table and 0.1 % sensitivity curve in demo_cp3 part 1 (MATLAB Nov 25)
- [x] Poles in the s-plane for each linear subsystem (S4.4 `poles_zeros`; s-plane plot `cp3_splane.png` in demo_cp3 part 2, MATLAB Nov 25)
- [x] Likely-order hypothesis with evidence (slope, phase trend, poles) and limits (S4.7 `order_hypothesis`; MATLAB run passed Nov 25 (178/178); demo_cp3 part 2)
- [x] `demo_cp3` closing summary (S4.10, MATLAB Nov 25)
- [x] Lab 2 comparison: TA X/Yₘ vs model. X/U row = "not available — no PWM data" (S4.8; demo_cp3 part 2, `analysis/lab2_xym_points.m`, MATLAB Nov 25)
- [x] `tests/test_frf.m` (sim-vs-theory gain/phase, TA refit) + `tests/test_pointwise.m` (round trip)

## Checkpoint 4: friction, sensors, GUI, validation

- [x] `models/friction_force.m`: equivalent viscous (required) + smooth Coulomb tanh (optional, flagged) (S5.1, plus `coulomb_stick`; `tests/test_friction.m`, MATLAB Nov 25)
- [x] Demo: friction changes cart motion. Viscous vs Coulomb peak decay (exponential vs linear) (S5.2 `tests/demo_cp4.m` part 1, MATLAB Nov 25: decay, phase plane, apparent ζ vs amplitude, Lab 1 overlay)
- [x] `models/accel_rhs.m`: z̈ + 2ζaωa ż + ωa² z = −ẍ, â = −ωa² z. Demo: changes the reading only, cart motion unchanged (S5.3 `tests/test_sensors.m`; S5.6 `tests/test_full_model.m`, MATLAB Nov 25; figure comes with demo_cp4 part 2)
- [x] `models/rc_filter_rhs.m`: RC v̇f + vf = va. Time and frequency comparison, attenuation vs phase lag (model = `models/rc_rhs.m`, verified S5.4 `tests/test_sensors.m`; study S5.7 `tests/demo_cp4.m` part 2 → `cp4_sensor_time.png`, `cp4_sensor_frf.png`, `cp4_sensor_tradeoff.csv`, MATLAB Nov 25)
- [x] `models/full_model_rhs.m`: cart + accelerometer + RC in one ode45 state vector (`models/full_rhs.m`; S5.5 `tests/test_full_model.m`, MATLAB Nov 25)
- [x] (S7.1–S7.3 `validation_table.m`, `adjust_evaluate.m`, `discrepancy_evidence.m`, `demo_validation`; MATLAB run pending) `analysis/validation.m`: adjust on one data set, evaluate on another, compute residuals/RMSE, fill the §9 parameter table (with "not reliably identifiable" where needed)
- [x] (programmatic uifigure `app/OscarTwinApp.m` + `app/tab_*.m`, decided Nov 23; tabs 2–6 MATLAB run pending) App Designer `app/OscarTwin.mlapp`: 2-D animation with engaged/disengaged selector; subsystem picker, parameter editors, friction ON/OFF, input selector, Run; displacement/acceleration readouts; time plots with lab overlays; FRF magnitude/phase with click-to-readout, likely order and validity note; s-plane; import/export with provenance
- [x] End-to-end check: GUI results match the standalone scripts (`tests/test_app_smoke.m`, `verify_all`; MATLAB run pending)

## Report and demo

- [ ] Mathematical report: FBDs (disengaged, engaged), assumptions, state equations, TFs, ID calculations
- [x] (draft `report/VALIDATION_REPORT.md`) Validation report: overlays, §9 table, at least 2 discrepancies explained, friction/sensor/filter effects, limitations
- [x] Experimental record: Lab 1/Lab 2 data labelled with OSCAR ID, config, units, input/output (`data/README.md`)
- [x] AI-use disclosure (syllabus §11): running log `docs/AI_LOG.md`
- [ ] (running order in `docs/APP_GUIDE.md` §4; group rehearses) Demo prep: run each subsystem, explain a selected FRF point, answer questions on the ODEs

## Supporting docs (still-valid ideas carried over from the old plan)

- [ ] `docs/REQUIREMENTS_TRACE.md`: one row per handout requirement → file/function → test → status
- [ ] `docs/DESIGN_LOG.md`: dated decisions and why
- [ ] `docs/KNOWN_GAPS.md`: honest list of what's missing or weak
- [ ] Data-import edge cases: header/comment lines, NaN, non-uniform time, mm vs m, phase wrapping, aliasing
- [ ] Q&A cheat sheet: why X/U ≠ X/F ≠ X/Yₘ, why order can't come from phase alone, what 1−a ≤ 0 means, why log decrement fails with dry friction, why Appendix A values aren't results

## Outdated items from the old (website) plan, dropped

The old repo had no TODO file. Its plan was in `CLAUDE_CODE_PROMPT.md` (not carried over). Items that assumed a website:
- Vite/React/TypeScript/three.js stack and a hand-written TypeScript RK45 solver → replaced by MATLAB ode45
- 3D GLB model, Blender renders, procedural springs, camera presets, view switcher, WebGL fallback → handout only asks for a **simple 2-D animation**
- `docs/APPROVAL.md` for instructor approval of a web app → no longer needed (MATLAB is the native deliverable)
- Sonnet "MATLAB verifier" subagent cross-checking TypeScript → replaced by an independent analytic/sim cross-check in MATLAB
- Vitest/Playwright tests, static-site hosting, PNG/JSON browser export, responsive/accessibility/60 fps targets → not applicable
- Old-plan items still valid: see "Supporting docs" below
