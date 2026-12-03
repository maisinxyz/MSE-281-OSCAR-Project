# PAPER WORK — derivation guide for the mathematical report (OSCAR 7 Digital Twin, MSE 281)

**For:** the group's paper derivations and report. Vince is writing the MATLAB program.
**Project due:** **Mon Dec 7 2026** (last day of classes).
**Why this matters:** "FBDs, governing equations, model assumptions, state equations, transfer functions and identification
calculations" make up deliverable #1 (the mathematical report). They are also what the TA will quiz *every* member on in the demo:
"the team must explain each differential equation and the corresponding integration states" (handout §12).

Everything here matches what the program implements (see `IMPLEMENTATION_PLAN.md`). **Use the symbols, signs and units in
Part 0 exactly**, so your derivations and the code can be checked against each other line by line.

Sources you'll need (all in `docs/handout/`):
- Project handout `MSE281_OSCAR_Digital_Twin_Project.pdf` (§5–§9)
- Lab 2 manual `MSE281_Lab2_Manual.pdf` (§4, §6, §7, §9)
- Data: `data/lab1/lab1_peaks_transcribed.csv` (our real OSCAR 7 peaks) and `data/lab2/` (the TA simulation). Read `data/README.md` first.
- Equation summary already checked against the PDFs: `docs/PHYSICS_NOTES.md`

---

## How to hand work back

- Neat handwritten pages (scanned to PDF) or LaTeX/Word. Save into `report/paper/` named `CPx_item_name.pdf` (e.g. `CP1_1.2_EOM.pdf`).
- Every numerical item has a row in the **check-values table at the bottom**. Fill in your hand-calculated number. Vince compares it with the
  program's output. A disagreement means either the code or the derivation has a bug, and that's exactly the "independent verification"
  the handout requires (§12), so keep the table honest.
- If a calculation can't be done (method doesn't apply, data insufficient), write **"not reliably identifiable"** and the reason.
  Never fill in a number to make the table look complete.

## Overall checklist

What is still left to do overall is in **`TO-DO.md`** (repo root, the only to-do list). This file is the step-by-step guide for the derivations.
Have someone other than the author check each checkpoint's derivations. That's also how everyone gets ready for the demo questions.

## Deadlines

| Date | Paper due |
|---|---|
| **Sun Nov 22** | Part 0 conventions agreed |
| **Wed Nov 25** | CP1 complete (the trial-order issue is resolved, so 1.8–1.9 are unblocked) |
| **Fri Nov 27** | CP2 complete |
| **Mon Nov 30** | CP3 complete |
| **Wed Dec 2** | CP4 complete |
| **Fri Dec 4** | Report sections drafted, check-values table filled, validation discussion written |
| **Sat Dec 5 – Sun Dec 6** | Demo rehearsal: everyone explains every ODE |
| **Mon Dec 7** | Submit |

---

## Part 0 — Conventions (everyone; do this first)

- [ ] **0.1 Agree and copy this symbol sheet into the report appendix.** The program uses exactly these names.

| Symbol | Meaning | Units | GUI field |
|---|---|---|---|
| x | Cart displacement from static equilibrium, **positive to the right** | m (plots in mm) | — |
| m | Total moving mass = load mass + cart's own mass m_extra | kg | Mass m |
| k0, c0 | Disengaged spring stiffness (both springs combined) and equivalent viscous damping | N/m, N·s/m | Spring k0, Damping c0 |
| kc | Motor/cable coupling stiffness (handout's required model) | N/m | Cable kc |
| cm | Coupling damping (Lab 2 Case C **extension only**; the manual calls the stiffness km) | N·s/m | Cable damping cm |
| yₘ | Motor-side displacement, **same positive direction as x** | m | input |
| F | Direct force on the cart (Case A only) | N | input |
| c_f / Fc | Friction magnitude: equivalent viscous c_f (required) / Coulomb level Fc (optional) | N·s/m / N | Friction |
| τ, K, u, ω, θ | Motor time constant, gain, command (0–1), speed, angle | s, rad/s per unit, –, rad/s, rad | Motor |
| A | Crank stroke amplitude, yₘ = A sin θ | m | Amplitude |
| z, ωa, ζa, â | Accelerometer proof-mass displacement relative to the cart, natural frequency, damping, output | m, rad/s, –, m/s² | Accelerometer |
| R, C, va, vf | RC filter resistance, capacitance, input, output | Ω, F, V, V | RC Filter |

- [ ] **0.2 Layout used in every sketch** (matches the program's animation and the handout Appendix A): **motor on the left → coupling kc →
  cart m → spring k0 → wall on the right.** Disengaged: the kc link is removed. Since x and yₘ point the same way, the sign of every equation is
  independent of which side the motor is on. Say so in one sentence.
- [ ] **0.3 Units rule:** derive in SI. Data in mm gets converted (÷1000) *before* computing k or c. Write the units of every result.
- [ ] **0.4 Labelling rule:** any number from the TA files is labelled "TA simulation". Any number from Lab 1 is labelled "OSCAR 7 (Lab 1 peaks)".
  Handout Appendix A numbers are "illustrative", never results.

---

## Checkpoint 1 — Unpowered OSCAR, free response

The program will: integrate the 2-state free model with ode45, show underdamped/critical/overdamped demos, identify ζ0/ωn0 from the Lab 1 peaks
(raw **and** offset-corrected), fit k and m_extra, and overlay the measured peaks on the simulated curve.

- [ ] **1.1 Sketch** OSCAR 7 with the motor/cable disengaged: rail, cart, both springs, wall anchors, the x arrow and the equilibrium position.
- [ ] **1.2 FBD of the cart.** Horizontal: spring −k0·x, viscous −c0·ẋ. Vertical: weight and normal force (they cancel). Note that real dry friction exists but is lumped into c0 here.
  List the assumptions: rigid cart, linear springs, massless springs (or lumped into m_extra), horizontal rail, viscous damping.
- [ ] **1.3 Derive the EOM** with Newton's 2nd law: m ẍ + c0 ẋ + k0 x = 0.
- [ ] **1.4 State equations.** With x1 = x, x2 = ẋ:
  ẋ1 = x2, ẋ2 = −(k0/m)x1 − (c0/m)x2. Also write the matrix form ẋ = A x with A = [0 1; −k0/m −c0/m].
  *(This is exactly what `free_msd_rhs.m` computes. In the demo you'll be asked "what are your states?")*
- [ ] **1.5 Parameters:** derive ωn0 = √(k0/m), ζ0 = c0/(2√(m k0)), c_crit = 2√(m k0), ωd = ωn√(1−ζ²).
  Characteristic equation m s² + c0 s + k0 = 0 → poles s = −ζωn ± jωd. Sketch the poles for ζ < 1, ζ = 1, ζ > 1.
- [ ] **1.6 Closed-form free responses** for initial conditions x(0) = x0, ẋ(0) = v0, for all three cases (underdamped, critically damped, overdamped).
  *The program's tests compare ode45 against these formulas, so get the constants right.*
- [ ] **1.7 Log decrement:** derive δ = (1/n) ln(x_i / x_{i+n}) from the envelope e^(−ζωn t), then ζ = δ / √(4π² + δ²). State why the
  peaks must be measured **from the rest level**, not the sensor zero.
- [ ] **1.8 Lab 1 hand calculations** for all 6 rows of `lab1_peaks_transcribed.csv`. Table columns: trial, load (kg), springs, Td = t2 − t1,
  ωd = 2π/Td, δ_raw, ζ_raw, then x − rest for both peaks, δ_corr, ζ_corr, ωn = ωd/√(1−ζ²).
  Flag rows with x1 = 41.08 mm (likely sensor clipping).
  **D2:** use the Fig 9 scope-trace peaks **38.58, 22.95, 14.336 mm with rest 7.6 mm** (the CSV row's 50.00/36.32 from Appendix 4 is not supported by the trace).
  Compute both consecutive pairs: corrected ζ ≈ 0.111 then ≈ 0.130. ζ rising as amplitude falls is dry-friction evidence for 1.11.
  Release displacements (for the simulated overlays) are in the Lab 1 figure captions: B2 ≈ 30.1 mm, D1 ≈ 30.1 mm; 800 g and 1200 g small ≈ 51 mm (clipped).
  Worked example to check yourself against (B2): ωd = 26.18 rad/s, ζ_raw = 0.080, ζ_corr ≈ 0.173.
- [ ] **1.9 Find k and m_extra.** The mass↔data pairing is consistent in the Lab 1 report: 600 g → 23.37, 800 g → 20.64, 1200 g → 17.49 rad/s. Only the trial *labels* differ between Table 1 and Appendix 5. For the small springs,
  1/ωn² = m_load/k + m_extra/k is a straight line in m_load. Do a least-squares line through the 3 points by hand or calculator
  → slope = 1/k, intercept = m_extra/k. Then for the medium springs: k0 = (1.2 + m_extra)·ωn². Then c0 = 2 m ζ0 ωn0 for each config,
  using **both** ζ_raw and ζ_corr. Expected ballpark: k_small ≈ 420 N/m, m_extra ≈ 0.17 kg, k_medium ≈ 950 N/m.
- [ ] **1.10 Demo presets.** With the OSCAR 7 default (1200 g, medium springs, m and k0 from 1.9), compute c0 giving ζ = 0.2, 1.0 and 2.0.
  The program's damping-demo buttons use these values.
- [ ] **1.11 Dry-friction argument** (handout §5 asks for it explicitly).
  (a) With Coulomb friction Fc and no viscous damping, show the amplitude drops by a **constant 4Fc/k0 per cycle** (linear decay, not exponential).
  (b) Hence log decrement gives a different ζ for each pair of peaks.
  (c) Derive the amplitude-dependent equivalent viscous damping c_eq = 4Fc/(π ω X) by equating energy lost per cycle.
  (d) Comment: do B2, D1 and D2 (same config, different release amplitude) give different ζ? What does that suggest?
- [ ] **1.12 Short paragraph:** why the Lab 1 report's ζ values are biased low (peaks measured from sensor zero), and what we did about it.

---

## Checkpoint 2 — Engaged motor/cable, step, motor module

The program will: integrate the engaged model with a prescribed yₘ (step or sine), optionally add cm (the "Case C extension"), run a separate
DC-motor model, link motor→crank→cart, and compute step metrics on the TA Part A files.

- [ ] **2.1 Sketch** the engaged configuration separately (motor, crank/cable, kc, cart, k0, wall). Mark yₘ and x.
- [ ] **2.2 Model choice paragraph:** compare the Lab 2 manual's Case A (direct force), Case B (moving base) and Case C (compliant coupling).
  Argue which best represents OSCAR's motor and why (the plan uses **Case C**). Note: "a taut cable is not necessarily a linear spring;
  motor inertia, slack and backlash may matter."
- [ ] **2.3 FBD + EOM, required model (no cable damping):** coupling force kc(yₘ − x) →
  **m ẍ + c0 ẋ + (k0 + kc) x = kc yₘ(t)**. Name the input (yₘ, in m) and the output (x, in m). State: "prescribed yₘ, taut linear
  coupling; not the PWM equation."
- [ ] **2.4 State equations** for 2.3 (states x1 = x, x2 = ẋ), plus ωn = √((k0+kc)/m), ζ = c0/(2√(m(k0+kc))), and the step steady state
  x_ss = kc/(k0+kc)·Y0.
- [ ] **2.5 Case C extension:** m ẍ + (c0+cm) ẋ + (k0+km) x = cm ẏₘ + km yₘ. Define k1 = k0 + km, c1 = c0 + cm.
  (a) Derive the velocity jump ẋ(0+) = cm Y0/m for an ideal step (integrate the EOM across t = 0).
  (b) Verify the manual's closed-form step response x(t) = x_ss + e^(−ζ1ωn1 t)[−x_ss cos ωd1 t + ((cm Y0/m − ζ1ωn1 x_ss)/ωd1) sin ωd1 t].
  (c) Explain why the standard PO formula is no longer exact.
- [ ] **2.6 TA Part A by hand.** This is a *direct force step* (Case A) on a two-spring cart: m = 1 kg, k = 40 + 40 = 80 N/m, F0 = 4 N at t = 1 s.
  Trial 1 (c = 4): x_static = F0/k, ωn, ζ, ωd, Td, peak time tp = π/ωd after onset, PO = 100·e^(−ζπ/√(1−ζ²)), x_peak.
  Check against the manifest: x_static 50 mm, PO 48.64 %, Td 0.721 s, peak 74.32 mm at t = 1.360 s.
  **Our Lab 2 report (`mse 281 lab info/MSE 281 Lab 2 report.pdf`) already did most of these. Reuse and cite them, but be able to re-derive them.**
  Trial 2 (c = 20): ζ = 1.118 → overdamped → **PO, ζ1, ωd1 "not applicable"**. State the rise-time (10–90 %) and settling (2 %) definitions.
  Expected: rise ≈ 0.137 s (trial 1) and 0.442 s (trial 2), settling ≈ 1.89 s and 0.79 s after onset.
- [ ] **2.7 Read a step response the textbook way:** write out the PO→ζ1 and Td→ωd1→ωn1 formulas (manual §6.1) and list *when they may
  be used* (underdamped, zero-free second order, starting from rest).
- [ ] **2.8 DC motor module** (use the motor lecture). From the armature circuit + rotor equations with inductance neglected, show the speed model
  τ ω̇ + ω = K u, and express τ and K in terms of the motor constants (J, b, R, Kt, Kb). Add θ̇ = ω.
  Transfer functions: Ω/U = K/(τs+1), Θ/U = K/(s(τs+1)).
  Step responses: ω(t) = Ku(1 − e^(−t/τ)), θ(t) = Ku[t − τ(1 − e^(−t/τ))].
  Bode sketch (corner at 1/τ). **Explain why this is not a position servo** (the pole at s = 0 makes θ ramp).
- [ ] **2.9 Pick τ and K:** find example values in the motor lecture notes, cite the slide, and send them to Vince. If there are none, justify
  "assumed" values (plan suggests τ ≈ 0.05 s; K ≈ 50 rad/s per unit command ≈ 480 rpm max, the TA simulator's crank limit).
- [ ] **2.10 Motor → crank → cart link:** yₘ = A sin θ. At steady speed ω_ss = K u, yₘ is a sinusoid of frequency ω_ss/2π. State the assumption:
  **yₘ is prescribed, with no cable-load feedback on the motor**, and that this does *not* give a quantitative PWM→cart prediction.
- [ ] **2.11 Δk, Δc paragraph** (manual §7): explain why engaged-minus-disengaged stiffness and damping are **not reliably identifiable** for
  OSCAR 7. Lab 1 is our real cart, Lab 2 is the TA simulation of a different cart (k = 80 N/m), so the difference is meaningless.

---

## Checkpoint 3 — FRF, order, frequency-domain identification — worth 25/100

The program will: plot magnitude and phase for each input/output pair, plot poles and zeros, let you click a point to get ωn/ζ estimates with a validity
note, give a likely-order hypothesis, process the TA sweep files, and fit km, cm, k1, c1 by linear least squares.

- [ ] **3.1 Transfer functions** (zero initial conditions) for every I/O pair the program offers, each with poles, zeros, DC gain and high-frequency slope:
  - X/F = 1/(m s² + c s + k)   (Case A, TA Part A)
  - X/Yₘ = kc/(m s² + c0 s + k0 + kc)   (required engaged model)
  - X/Yₘ (Case C) = (cm s + km)/(m s² + c1 s + k1)   (note the **zero** at s = −km/cm)
  - Normalized: H = 1/(1 − r² + j2ζr), r = ω/ωn (derive from X/F by dividing by the static deflection)
  - Ω/U and Θ/U (motor, from 2.8); Â/Ẍ (from 4.3); Vf/Va (from 4.5)
- [ ] **3.2 Normalized FRF:** derive |H| and ∠H. Show φ = −90° at r = 1 and |H(r=1)| = 1/(2ζ). Resonance peak at r = √(1−2ζ²) with
  M_peak = 1/(2ζ√(1−ζ²)) (exists only if ζ < 0.707).
- [ ] **3.3 Sine–cosine method for Case C** (manual §9): substitute x_p = A sin ωt + B cos ωt, match coefficients to get the 2×2 system,
  solve for A and B, then X = √(A²+B²), φ = atan2(B, A). Show it equals the closed form
  X/Yₘ = √(km² + (cm ω)²)/√((k1 − mω²)² + (c1 ω)²).
  **Hand check at 1.5 Hz** with the TA values (m 1, k0 40, km 40, c0 0.8, cm 1.2): you should get gain ≈ 1.997 and φ ≈ −99.3°
  (the TA data gives 2.001 / −99.33°).
- [ ] **3.4 Derive the pointwise formulas:** from 1/H = (1−r²) + j2ζr and 1/H = (cos φ − j sin φ)/M, get a = cos φ/M = 1 − r² and
  b = −sin φ/M = 2ζr, which gives ωn = ω/√(1−a), ζ = b/(2√(1−a)). Explain the **1 − a > 0** requirement and the φ = −90° special case.
- [ ] **3.5 Pointwise by hand on the ideal model:** for the TA engaged ideal prototype (ωn = 8.944 rad/s, ζ = 0.1118), compute M and φ at
  r = 0.5, r = 1 and r = 1.5, then recover ωn and ζ from each. They must all agree. Write a sentence on why they're constant for an ideal linear second-order system.
- [ ] **3.6 Pointwise on Case C data (shows the limitation):** apply the formulas to the TA summary rows at 1 Hz and 2 Hz.
  Show the estimates disagree, and explain why (Case C has a numerator zero, so it is not the normalized prototype). This is the "validity note" the program prints.
- [ ] **3.7 Likely-order hypothesis table** for each FRF: magnitude slope at high frequency (−20 dB/dec per excess pole), phase trend, poles. Then the
  hypothesis and its limitations. Key observation: the TA Case C phase bottoms out near −143° at 3 Hz and recovers to −128° at 6 Hz because of the zero.
  So "phase never reaches −180°" does **not** mean first order. Handout §7.2: "do not infer an exact model order from phase alone."
- [ ] **3.8 Least-squares identification setup:** starting from H(jω)(k1 − mω² + j c1 ω) = km + j cm ω with m = 1 known, split into real and imaginary parts.
  Write the over-determined linear system **Φ θ = y** for the unknowns θ = [k1, c1, km, cm] across the 9 sweep frequencies. Vince's code solves it.
  Expected recovery ≈ [80, 2.0, 40, 1.2]. Then ωn1 = √(k1/m), ζ1 = c1/(2 m ωn1).
- [ ] **3.9 s-plane sketches:** OSCAR 7 disengaged (from CP1), TA engaged (−ζωn ± jωd; Case C zero at −km/cm = −33.3), motor (poles at 0 and −1/τ),
  accelerometer, RC (−1/RC).
- [ ] **3.10 Lab 2 comparison paragraph:** what the TA X/Yₘ sweep shows (interior peak near 1.5 Hz, phase passing −90° between 1.25 and 1.5 Hz).
  Why we report **X/Yₘ in mm/mm, not X/U** (no PWM in the TA adaptation). Why X/Yₘ, X/F and X/U must never be overlaid as if they had the same gain.

---

## Checkpoint 4 — Friction, accelerometer, RC filter

The program will: add friction (equivalent viscous, plus an optional smooth Coulomb), integrate the accelerometer and RC as extra states driven by the
true cart acceleration, and show that sensor/filter settings change only the reading.

- [ ] **4.1 Friction models:**
  - Required: equivalent viscous, total damping c0 + c_f when friction is ON.
  - Optional: smooth Coulomb F = −Fc·tanh(ẋ/ε). Explain why it's smoothed (ode45 needs a continuous right-hand side; the true sign function jumps at ẋ = 0).
- [ ] **4.2 Accelerometer FBD:** proof mass on a spring/damper inside the cart, with z measured *relative to the cart*. Derive
  z̈ + 2ζa ωa ż + ωa² z = −ẍ, and the output â = −ωa² z.
- [ ] **4.3 Accelerometer TF:** Â/Ẍ = ωa²/(s² + 2ζa ωa s + ωa²). Show the DC gain is 1 (reads true acceleration at low frequency), and that
  |Â/Ẍ| = 1/(2ζa) at ω = ωa. With the plan's defaults (ωa = 800 rad/s, ζa = 0.02, the handout's illustrative values), compute the gain and phase
  error at the OSCAR 7 frequency (≈ 26 rad/s) and the TA frequency (≈ 8.9 rad/s). Then repeat for ζa = 0.7. Comment on ringing vs bandwidth.
- [ ] **4.4 Note** (handout §8.2): ωa and ζa are *simulated sensor parameters*, not settings of OSCAR's MPU-6050.
- [ ] **4.5 RC filter:** circuit, KVL → RC v̇f + vf = va, TF 1/(RCs+1), ωc = 1/RC, fc = ωc/2π, −3 dB at fc, phase −atan(ωRC).
  For R = 10 kΩ, C = 1 µF (fc = 15.9 Hz) compute attenuation and phase lag at the cart frequency and at 50 Hz.
  Explain the trade-off: lower fc gives more noise attenuation but more lag. Note it's a *virtual analog block*, not wired to the MPU-6050's digital output.
- [ ] **4.6 Full-twin state vector:** [x, ẋ, z, ż, vf]. Write all 5 first-order equations, with ẍ computed from the cart equation and fed into the accelerometer
  (va = g_sens·â, g_sens = 1 V per m/s²).
- [ ] **4.7 "What changes the cart vs the reading":** using the equations in 4.6, argue that the sensor and filter states never feed back into the cart
  equations. So changing ωa, ζa, R or C cannot change x(t), while changing friction does. The program demonstrates this (handout §9 requires it).

---

## Validation, report, demo (everyone, Dec 2–6)

- [ ] **V.1 §9 parameter table:** fill the ωn, ζ and evidence/limitations columns from your hand calculations. Vince's program fills the same table, so compare.
  Rows: Lab 1 free (OSCAR 7) · TA step trial 1 · TA step trial 2 (PO **not applicable**) · ideal normalized FRF · TA X/Yₘ FRF (replaces PWM X/U) · selected twin model.
- [ ] **V.2 At least two model–experiment discrepancies**, explained physically:
  1. Dry friction on OSCAR 7: amplitude-dependent ζ, while the model is viscous.
  2. cm omitted from the required model, so the phase misfits the TA Case C sweep.
  3. OSCAR 7 and the TA cart are different systems (k ≈ 420–950 vs 80 N/m).
- [ ] **V.3 Adjust/evaluate statement:** Lab 1, adjust on B2 and evaluate on D1. TA, adjust on Part A trial 1 and evaluate on trial 2 and the sweep. Explain why using different data for the two steps matters.
- [ ] **V.4 Report assembly:**
  1. System and assumptions
  2. FBDs and equations
  3. State equations and TFs
  4. Lab 1 identification
  5. Step analysis
  6. FRF and order
  7. Friction/sensor/filter
  8. Interface (Vince supplies screenshots)
  9. Validation table and discrepancies
  10. Limitations
  11. **AI-use statement** (syllabus §11: say which tools did what)
- [ ] **V.5 Demo Q&A prep:** each person must be able to answer, without notes:
  - What are the states of each ODE?
  - Why ode45 and not `step()`?
  - Why is ζ from the raw peaks too low?
  - Why does log decrement fail with dry friction?
  - Why is X/U ≠ X/F ≠ X/Yₘ?
  - Derive the pointwise formula at one FRF point.
  - What does 1 − a ≤ 0 mean?
  - Why can't model order come from phase alone?
  - Why doesn't changing ωa change the cart motion?
  - Why are the Appendix A numbers not our results?

---

## Check-values table (fill in; Vince compares with program output)

| # | Quantity | Expected / hint | Your hand value | Program value | Match? |
|---|---|---|---|---|---|
| 1.8a | B2 ωd (rad/s) | 26.18 | | | |
| 1.8b | B2 ζ_raw / ζ_corr | 0.080 / 0.173 | | | |
| 1.8c | D1 ζ_raw / ζ_corr | 0.071 / 0.128 | | | |
| 1.8d | D2 (Fig 9) ζ_corr, pair 1–2 / pair 2–3 | 0.111 / 0.130 | | | |
| 1.9a | k_small (N/m), m_extra (kg) | ≈ 420, ≈ 0.17 (weighing the cart checks m_extra) | | | |
| 1.9b | k0 medium (N/m) | ≈ 950 | | | |
| 1.10 | c0 for ζ = 0.2 / 1 / 2 (OSCAR 7 default) | from 1.9 | | | |
| 2.6a | TA trial 1: ωn, ζ | 8.944, 0.2236 | | | |
| 2.6b | TA trial 1: PO, Td, x_peak | 48.64 %, 0.721 s, 74.32 mm | | | |
| 2.6c | TA trial 2: PO | not applicable | | | |
| 3.3 | Case C at 1.5 Hz: gain, phase | 1.997, −99.3° | | | |
| 3.3b | Case C theoretical peak | 1.407 Hz, gain 2.33 | | | |
| 3.5 | Pointwise at r = 0.5, 1, 1.5 | all → 8.944, 0.1118 | | | |
| 3.6 | Pointwise on TA data at 1 Hz vs 2 Hz | disagree (explain) | | | |
| 3.8 | LS estimates k1, c1, km, cm | ≈ 80, 2.0, 40, 1.2 | | | |
| 4.3 | Accelerometer gain at ω = ωa (ζa = 0.02) | 1/(2ζa) = 25 | | | |
| 4.5 | RC fc for 10 kΩ, 1 µF | 15.9 Hz | | | |
