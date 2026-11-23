# TEAM TODO — everything outside the coding (OSCAR 7 Digital Twin, due Mon Dec 7 2026)

Everything the group needs to do besides writing the MATLAB program. Item numbers like **[1.8]** point to the full step-by-step
instructions in `PAPER_WORK_TODO.md` (which also has the symbol sheet everyone must use). Tick items off as they're done.
Everyone must be able to explain every ODE and its states at the demo, so whoever does a derivation should walk the others through it.

> **Already settled from the "mse 281 lab info" folder (Nov 20):**
> - Lab 1 trial order: no real conflict. Both report tables pair the same mass with the same data (600 g → 23.37, 800 g → 20.64, 1200 g → 17.49 rad/s).
> - D2 peaks: use the Fig 9 scope values **38.58 / 22.95 / 14.336 mm, rest 7.6 mm** (confirmed by Vince Nov 23). Corrected ζ rises 0.111 → 0.130 as amplitude falls (dry-friction evidence).
> - The real Lab 2 rig had "excessive friction", so the TA directed using the simulator. The Lab 2 report already contains most Checkpoint 2 numbers, so reuse and cite them.
> - Release displacements for the overlays are in the Lab 1 figure captions (B2, D1 ≈ 30.1 mm; the 800 g and 1200 g small-spring releases ≈ 51 mm, clipped).
> - Still unknown: motor τ and K (see section 1).

---

## 1. Questions for the TA / Prof Golnaraghi (send by Tue Nov 24)

- [ ] Motor τ and K: are there example values in the motor lecture we should use? If not, may we use labelled assumed values (τ ≈ 0.05 s, K ≈ 50 rad/s per unit command)?
- [ ] Confirm the project may use the Lab 2 TA-simulator data, with the simulated X/Yₘ frequency response replacing the PWM X/U row
- [ ] May we also show our Lab 3 RC measurements as validation of the RC-filter block?
- [ ] Is a programmatic MATLAB GUI (uifigure in a `.m` file) acceptable instead of an App Designer `.mlapp`?
- [ ] Submission format (PDF + code zip? Canvas?) and the demo date/time slot
- [ ] Write the answers down and add them to the project folder

## 2. Collect missing data and files (by Wed Nov 25)

- [ ] Ask the group / check laptops and phones for **full-resolution screenshots of the real Lab 2 Simulink scopes** (PWM 40–80 calibration, PWM 50 at 2–6 Hz). The report copies are too small to read the Max/Min/Peak-to-Peak values
- [ ] Find the **raw CSVs behind the X/F force sweep**: `MSE281_simulated_run_18.csv` … `run_25.csv`, `MSE281_simulated_frequency_sweep(1).csv`, `run_4.csv`, `run_5.csv`
- [ ] Find any **Lab 1 raw logs or original scope screenshots** (Oct 1 session), especially the Part D recording
- [ ] Put anything found in `mse 281 lab info/` **without renaming or editing it**

## 3. Lab visit (optional but high value; ask the TA for open-lab access this week)

- [ ] **Weigh the OSCAR 7 cart** (no load) and photograph the reading. This directly checks the cart mass m_extra from the fit in [1.9]
- [ ] **Measure spring stiffness** (small and medium pairs) with a known force and the measured deflection. Not required by the handout, but Lab 1 listed "k not measured" as its main limitation
- [ ] **Record a fresh free-response time series** on OSCAR 7 (1200 g, medium springs, motor disengaged) with Simulink logging. **Save it as CSV/MAT, not a screenshot.**
      Do 2–3 releases at different amplitudes. Record the OSCAR ID, configuration, release displacement, date and sample time. This fills the biggest data gap (the handout asks for a time–displacement overlay)

## 4. Conventions (by Sun Nov 22)

- [ ] [0.1–0.4] Agree on the symbol sheet, sign convention (x and yₘ positive to the right), sketch layout (motor | kc | cart | k0 | wall), units (SI) and data-labelling rules

## 5. Checkpoint 1 derivations and calculations — free response, Lab 1 (by Wed Nov 25)

- [ ] [1.1–1.2] Sketch of disengaged OSCAR 7; cart FBD; list of assumptions
- [ ] [1.3–1.5] EOM, two-state equations, matrix A, ωn0 / ζ0 / ωd / c_crit, characteristic roots, s-plane sketch of the three damping cases
- [ ] [1.6] Closed-form free responses (under / critical / over) with x0 and v0 (the program's tests compare against these)
- [ ] [1.7] Derive log decrement and ζ(δ); explain why peaks must be measured from rest
- [ ] [1.8] Lab 1 table for all runs, raw and offset-corrected (D2 with Fig 9 values, both peak pairs); flag the clipped 41.08 mm peaks
- [ ] [1.9] Least-squares fit of 1/ωn² vs load mass → k_small and m_extra; then k0 (medium) and c0 for each configuration
- [ ] [1.10] c0 values giving ζ = 0.2 / 1 / 2 for the default preset (1200 g, medium)
- [ ] [1.11] Dry-friction derivation: constant 4Fc/k amplitude drop per cycle; c_eq = 4Fc/(πωX); B2/D1/D2 evidence
- [ ] [1.12] Paragraph on why the Lab 1 report's ζ values are biased low

## 6. Checkpoint 2 derivations and calculations — engaged, step, motor (by Fri Nov 27)

- [ ] [2.1–2.2] Engaged sketch; Case A/B/C choice paragraph (include the real-rig friction observation)
- [ ] [2.3–2.4] Required model m ẍ + c0 ẋ + (k0+kc)x = kc yₘ: FBD, state equations, ωn, ζ, x_ss; name the input and output
- [ ] [2.5] Case C extension: velocity jump ẋ(0+) = cm Y0/m, verify the manual's closed-form step response, explain why PO isn't exact
- [ ] [2.6–2.7] TA Part A by hand (cite the Lab 2 report: PO 48.639 %, ζ 0.2236, ωn 8.941; trial 2 PO not applicable, ζ = 1.118); rise/settling definitions
- [ ] [2.8] DC motor model from the motor lecture: τ, K in terms of J, b, R, Kt, Kb; TFs; step responses; Bode sketch; why it's not a position servo
- [ ] [2.10] Motor → crank → cart link (yₘ = A sin θ), "prescribed, no feedback" assumption
- [ ] [2.11] Δk, Δc paragraph (simulator settings, not OSCAR 7 measurements)

## 7. Checkpoint 3 derivations and calculations — FRF, order, identification (by Mon Nov 30; worth 25/100)

- [ ] [3.1] Every transfer function (X/F, X/Yₘ, Case C X/Yₘ, normalized, motor, accelerometer, RC), with poles, zeros, DC gain and high-frequency slope
- [ ] [3.2] Normalized FRF magnitude and phase; −90° at r = 1; resonance-peak formula
- [ ] [3.3] Sine–cosine derivation for Case C; hand check at 1.5 Hz (gain 1.997, −99.3°); verify the theoretical peak at 1.407 Hz (gain 2.33)
- [ ] [3.4] Derive the pointwise formulas and the 1 − a > 0 condition
- [ ] [3.5] Pointwise by hand at r = 0.5, 1, 1.5 on the ideal prototype (all → 8.944 rad/s, 0.1118)
- [ ] [3.6] Pointwise on TA Case C data at 1 Hz and 2 Hz; show the estimates disagree and explain the numerator zero
- [ ] [3.7] Likely-order table for each FRF (Case C phase bottoms at −143°, recovers to −128°, so you can't infer order from phase alone)
- [ ] [3.8] Least-squares setup Φθ = y for θ = [k1, c1, km, cm] (expect ≈ [80, 2.0, 40, 1.2])
- [ ] [3.9] s-plane sketches for every subsystem
- [ ] [3.10] Lab 2 comparison paragraph: X/Yₘ in mm/mm, not X/U
- [ ] Optional: compare the X/F force sweep in the Lab 2 measurement sheet (`.docx`) with 1/(ms² + cs + k)

## 8. Checkpoint 4 derivations and calculations — friction, accelerometer, RC (by Wed Dec 2)

- [ ] [4.1] Friction models: equivalent viscous (required) and smooth Coulomb tanh (why smooth)
- [ ] [4.2–4.4] Accelerometer FBD, z-equation, TF Â/Ẍ, DC gain 1, gain 1/(2ζa) at ωa, numbers at the OSCAR 7 and TA frequencies
- [ ] [4.5] RC filter: KVL, TF, fc, attenuation and lag at the cart frequency and at 50 Hz
- [ ] [4.6–4.7] Full 5-state vector and the one-way-coupling argument (sensor settings can't change cart motion)
- [ ] Optional: compare the RC model with the Lab 3 RC sweep (985.5 Ω, 100 nF)

## 9. Cross-checking with the program (ongoing)

- [ ] Fill the "hand value" column of the check-values table at the bottom of `PAPER_WORK_TODO.md` as each checkpoint is finished
- [ ] Review any mismatches against the program's values. One of the two has a bug; find which

## 10. Validation and report (Dec 2 – Dec 4)

- [ ] [V.1] §9 parameter table: hand values vs program values, with "not reliably identifiable" where a method doesn't apply
- [ ] [V.2] At least two model–experiment discrepancies:
  1. Dry friction (Lab 1 amplitude-dependent ζ; D2 rising ζ; Lab 2 real rig "too much friction")
  2. cm omitted from the required model
  3. OSCAR 7 vs TA-simulation parameter worlds
- [ ] [V.3] Adjust/evaluate statement (Lab 1: B2 → D1/D2; TA: Part A trial 1 → trial 2 + sweep)
- [ ] [V.4] Assemble the mathematical report and the short validation report (outline in `PAPER_WORK_TODO.md`), including GUI screenshots and generated figures
- [ ] Experimental record: confirm `data/README.md` labels every file with OSCAR ID, configuration, units and input/output
- [ ] AI-use statement (syllabus §11)

## 11. Demo prep and submission (Dec 5 – Dec 7)

- [ ] [V.5] Rehearse: everyone answers the Q&A list without notes, explains every ODE and its states, and explains one selected FRF point
- [ ] Practice running each subsystem and the full twin in the GUI
- [ ] **Mon Dec 7: submit**

## Deadlines at a glance

| Date | Due |
|---|---|
| Sun Nov 22 | Conventions agreed |
| Tue Nov 24 | TA questions sent; lab visit (if possible) |
| Wed Nov 25 | Checkpoint 1 paper work; missing files collected |
| Fri Nov 27 | Checkpoint 2 paper work |
| Mon Nov 30 | Checkpoint 3 paper work |
| Wed Dec 2 | Checkpoint 4 paper work |
| Fri Dec 4 | Report drafted, check-values table filled |
| Sat–Sun Dec 5–6 | Demo rehearsal |
| **Mon Dec 7** | **Submit** |
