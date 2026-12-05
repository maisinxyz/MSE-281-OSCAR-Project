# Short validation report: OSCAR 7 Digital Twin (MSE 281, Fall 2026)

Deliverable 4 (handout §9). Every number here is computed by the project code and can be regenerated with
`verify_all` (or `demo_cp1` … `demo_cp4`, `demo_validation`). Every figure and table is in `report/figures`
and `report/tables` and names its source. The source labels are:

- **REAL OSCAR 7**: our cart, Lab 1 peak readings.
- **TA SIMULATION (not hardware)**: the TA's idealized Lab 2 simulator.
- **MODEL**: ode45 solution of our equations.
- **ASSUMED**: a value we had to choose, not measure.

## 1. What was validated against what

| Model part | Validated against | Result | Figure / table |
|---|---|---|---|
| Free response m ẍ + c0 ẋ + k0 x = 0 (ode45) | closed-form under/critical/overdamped solutions | error < 1e-6 of amplitude | `tests/test_free_msd.m`, `cp1_damping_cases.png` |
| OSCAR 7 parameters (adjusted on Lab 1 B2) | Lab 1 D1, D2 releases (held out) | peak RMSE 1.77 mm (D1), 4.28 mm (D2) | `lab1_overlay_residuals.csv`, `cp1_lab1_overlay.png`, `adjust_evaluate.csv` |
| Force step (Case A) | TA Part A trials 1 and 2 | whole-curve RMSE 2.3e-8 mm and 2.7e-9 mm | `cp2_partA_metrics.csv`, `cp2_lab2_partA.png` |
| Adjusted on trial 1 → evaluated on trial 2 and on the X/F sweep | TA SIMULATION | k = 80 N/m, c = 4 N·s/m; trial 2 RMSE 5e-6 mm; X/F gain error ≤ 0.02 %, phase ≤ 0.005° | `adjust_evaluate.csv` |
| FRF by ode45 sine runs | frf_theory (analytic) for X/Yₘ, Case C, X/F, accelerometer, RC | gain error < 1e-4, phase < 0.05° | `tests/test_frf.m` (the independent FRF check, handout §12) |
| Our sine-fit (least squares) | TA X/Yₘ raw files vs TA summary | max 0.115 % gain, 0.0024° phase | `tests/test_frf.m` |
| Engaged step (ode45) | closed form | error < 1e-6 of the step (the independent time check, handout §12) | `tests/test_engaged.m` |

## 2. Parameter table (handout §9)

From `analysis/validation_table.m` → `report/tables/validation_table.csv`:

| Configuration / method | ωn (rad/s) | ζ | Evidence and limits |
|---|---|---|---|
| Lab 1: disengaged free response, OSCAR 7, 1200 g, medium springs (REAL OSCAR 7) | 26.40–26.58 (ωd 26.18) | raw 0.07–0.08 / offset-corrected 0.13–0.17, amplitude-dependent | peaks only; offset bias; clipped first peaks (41.08 mm) in the small-spring runs; timing ±0.005 s; dry friction |
| Lab 2: engaged step — none recorded; stand-in TA Part A trial 1 force step, c = 4 (TA SIMULATION) | 8.944 | 0.2236 | Case A force step on a two-spring cart, not the motor-engaged OSCAR; PO 48.64 % |
| Lab 2: engaged step — stand-in TA Part A trial 2 force step, c = 20 (TA SIMULATION) | not reliably identifiable: no overshoot (rise 0.442 s, settling 0.795 s only) | not reliably identifiable from PO | a monotonic response does not prove overdamping |
| Ideal normalized 2nd-order FRF (MODEL) | 8.944 at every ω | 0.1118 at every ω | pointwise spread 0 at r = 0.5, 1, 2: exact only for this prototype |
| Lab 2: PWM-to-displacement FRF, X/U | **not available: no PWM data** in the TA simulation adaptation | not available | X/Yₘ (mm/mm) and X/F (mm/N) are different input/output pairs and are not substituted for X/U |
| TA Case C sweep, X/Yₘ, pointwise (TA SIMULATION) | not reliably identifiable: numerator zero (cm s + kc) | not reliably identifiable | estimates drift from ωn 9.05 to 13.4 and ζ 0.043 to 1.55 over 1–6 Hz, which is the zero's signature |
| TA force sweep, X/F, pointwise (TA SIMULATION) | 8.944 (8 points, 8.944–8.945) | 0.2236 (0.223–0.224) | the valid case: X/F × k is the normalized prototype |
| Selected digital-twin model, preset `oscar7_1200g_medium` (MODEL) | 26.58 | 0.173 | adjusted on Lab 1 B2, evaluated on D1 and D2; m 1.3733 kg, k0 970.2 N/m, c0 12.62 N·s/m (equivalent viscous, friction folded in); kc ASSUMED = k0 |

Δk and Δc (engaged minus disengaged) for OSCAR 7: **not reliably identifiable**. No engaged OSCAR 7 data exists, and the
Lab 2 data come from a different, simulated cart (`cp2_delta_k_c.csv`).

## 3. Overlays

- **`val_overlays.png`:**
  - (a) Lab 1 peaks B2, D1, D2 against the model.
  - (b) TA step trials 1 and 2 against the model.
  - (c) TA X/F and X/Yₘ against theory, on separate axes because they are different input/output pairs.
- **`cp3_lab2_XYm.png`, `cp3_lab2_XF.png`:** FRF data against the required model and the Case C [extension] theory.
- **`cp2_lab2_partA.png`, `cp1_lab1_overlay.png`:** time-domain overlays.

### The digital twin app

**Simulate tab:** the TA engaged cart (full twin: cart + accelerometer + RC filter) after a 10 mm yₘ step. It shows the 2-D animation,
the engaged/disengaged switch, the readouts with units (x, ẋ, ẍ, â, v_f) and the ode45 position trace.

![Simulate tab](figures/app_1_digital_twin.png)

**Frequency Response tab:** X/Yₘ theory (required model, cm = 0) with the TA Case C sweep points. The selected point at
ωₙ = 8.944 rad/s gives φ = −90°, 1 − a = 1 > 0, so ωₙ = 8.944 rad/s and ζ = 1/(2M) = 0.0447, as expected for the
prototype. Note how the data phase levels off near −130° instead of going to −180°: that is the cable damping (cm) the
required model leaves out (discrepancy 2).

![Frequency Response tab](figures/app_3_frequency_response.png)

**Identification tab:** Lab 1 ζ and ωₙ per run, raw and offset-corrected, with the clipped runs highlighted. The §9 table
is at the bottom.

![Identification tab](figures/app_5_system_identification.png)

## 4. Effects of friction, sensor and filter

- **Friction** (`cp4_friction_decay.png`, `cp4_friction_phase_plane.png`, `cp4_friction_zeta_vs_amplitude.png`,
  `cp2_friction_step_sine.png`):
  - **Decay:** Coulomb friction makes the peaks fall linearly, 4Fc/k per cycle (0.04 m in the lecture example). Viscous
    damping makes them fall geometrically.
  - **Rest position:** the cart stops inside the band ±Fc/k, not at zero. In the engaged step it stops 0.215 mm from
    x_ss = 5 mm, inside ±0.625 mm (Fc = 0.05 N ASSUMED).
  - **Sine gain:** depends on amplitude (0.74 / 0.92 / 0.96 at 2 / 5 / 10 mm), while a linear viscous damper gives
    0.83 at every amplitude.
- **Accelerometer** (`cp4_sensor_time.png`, `cp4_sensor_frf.png`, `cp4_sensor_reading_only.png`):
  - **Reading only:** â follows ẍ, with ringing at ωa when ζa is small. The cart trace is identical with or without the
    sensor, so the sensor changes the reading, not the motion.
- **RC filter** (`cp4_sensor_tradeoff.csv`): a larger RC removes more noise but adds more lag.

  | τ = RC | attenuation at 50 Hz | lag at the TA cart frequency |
  |---|---|---|
  | 10 ms | −10.4 dB | 10.0 ms |
  | 30 ms | −19.5 dB | 29.3 ms |
  | 100 ms | −29.9 dB | 81.6 ms |

- **One change that moves the cart, one that changes only the reading** (handout §9, `cp4_sensor_reading_only.png`):
  friction Fc 0 → 0.05 N changes the cart trace by 33 % of its peak; accelerometer ωa 800 → 300 rad/s changes â by 82 %
  and R ×10 changes vf by 76 %, while the cart trace moves by less than 3e-12 of its peak (round-off).

## 4b. Lab 2 frequency response: what the data show (handout §7.4)

- **Pair and units:** the TA sweep is X/Yₘ (input yₘ, output x, mm/mm) and the force sweep is X/F (mm/N). Neither is X/U
  (mm per PWM count), and they are never drawn on one gain axis (`cp3_lab2_XYm.png`, `cp3_lab2_XF.png`).
- **Phase trend:** X/Yₘ phase goes from −6.6° at 1 Hz, crosses −90° between 1.25 and 1.5 Hz, then levels off near −128° to
  −143° up to 6 Hz instead of approaching −180°. That recovery is the signature of the numerator zero from cable damping
  cm (zero at −kc/cm = −33.3 rad/s), so phase alone does not fix the model order.
- **Resonant region:** the measured gain peaks near 1.5 Hz (2.00 mm/mm; Case C theory peak 2.33 at 1.41 Hz). The sweep step
  is 0.25 Hz near the peak, so the true peak height and frequency are only bracketed, not measured.
- **Motor dynamics:** the simulator prescribes yₘ directly, so no motor lag appears in these data. On the real OSCAR a PWM
  command passes through the motor (first-order speed pole, plus an integrator to angle) before yₘ, which would add phase lag
  and an unknown PWM-to-yₘ gain. That is why X/U cannot be predicted from our yₘ model.
- **Friction:** every TA file has dry friction off. The real Lab 2 rig had "excessive friction" (our Lab 2 report), which
  would lower and flatten any resonance and make the gain amplitude-dependent (`cp2_friction_step_sine.png`). No resonance
  peak would be a legitimate result there.
- **Measurement limits:** 1.25, 1.5 and 1.75 Hz are summary-only (no raw file, so they cannot be re-fitted); the data span
  only 0.78 decades, too little to measure a high-frequency slope; the simulator has no sensor noise.

## 5. Discrepancies and limitations

From `analysis/discrepancy_evidence.m` → `report/tables/discrepancies.csv`:

1. **Dry friction on OSCAR 7.** The offset-corrected ζ rises as the amplitude falls: 0.111 at 31 mm, 0.128 at 15.6 mm,
   0.173 at 12.3 mm. A single viscous c0 cannot reproduce this. It is why the D1/D2 peak errors (1.8–5.1 mm) are larger
   than B2's, which is in-sample.
2. **Cable damping cm left out of the required model.** Against the TA Case C sweep the required model's phase is off by
   up to 50.5° at 6 Hz, and the gain ratio data/theory ranges 0.58–1.51. The Case C [extension] model removes this misfit.
3. **Two parameter worlds.** OSCAR 7 has k0 = 970 N/m and ωn = 26.6 rad/s. The TA cart has 80 N/m and 8.94 rad/s. The TA
   data validate our *methods* (identification, FRF, pointwise), not OSCAR 7's engaged behaviour.
4. **Measurement quality (Lab 1).**
   - Offset bias: raw ζ is 1.5–2.2 × lower than offset-corrected ζ.
   - Clipped first peaks at 41.08 mm.
   - The D2 table/figure conflict (Fig 9 value used).
   - ±0.005 s timing, which moves ωd for B2 between 25.65 and 26.74 rad/s.
5. **Real Lab 2 hardware.** The real OSCAR run in Lab 2 showed excessive friction, so the TA directed the class to the
   simulator. Our engaged-system validation is therefore against an idealized simulation, not OSCAR 7 hardware.
6. **Assumed values.** kc for OSCAR 7, the motor τ and K, and the friction force Fc are ASSUMED and labelled as such
   everywhere. The accelerometer and RC values are ILLUSTRATIVE.

## 6. How to reproduce

```matlab
startup_oscar; verify_all     % all tests, all demos, all figures/tables, app screenshots
```

AI use: see `docs/AI_LOG.md` (which file AI generated, which model, and how each was checked).
