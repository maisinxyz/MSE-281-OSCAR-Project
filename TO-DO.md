# What's left to do (due Mon Dec 7)

**The program is finished and passes all 280 tests.** Nothing below is coding.
What's left is the **written report**, the **demo**, and **submitting**.

---

## Where we stand on the marking rubric (100 marks)

| Rubric part | Marks | Program | Still to do (not code) |
|---|---|---|---|
| 1. Modelling and solving the equations | 20 | ✅ done | Write it up: FBD drawings, assumptions, equations |
| 2. Lab 1 / Lab 2 data and step analysis | 20 | ✅ done | Write it up: our hand calculations from the lab data |
| 3. Frequency response (FRF) and identification | 25 | ✅ done | Write it up: transfer functions and what the plots show |
| 4. Friction, accelerometer, RC filter | 15 | ✅ done | Write it up: their equations and what changing them does |
| 5. The MATLAB app | 10 | ✅ done | Click through it once before the demo |
| 6. Validation, report, demo | 10 | ✅ draft written | Proofread the validation report, practise the demo |

So the code is done, and most of the remaining marks depend on **the report explaining the work** and on **us explaining it at the demo**.

---

## 1. The mathematical report (the big one)

Each person takes a section. Every equation is already in the code. Claude can draft the text, but we have to draw the diagrams and check it.
`docs/PAPER_WORK.md` has the step-by-step instructions for each item.

- [ ] **Part 1: Cart on its own (motor disconnected)**
  - [ ] Draw the cart's free-body diagram (FBD).
  - [ ] Write its equation and the two states (position, velocity).
  - [ ] Show the three damping cases: underdamped, critically damped, overdamped.
  - [ ] Do the log-decrement hand calculation from our Lab 1 peaks.
  - [ ] Explain why friction makes the damping ratio ζ change with amplitude.
- [ ] **Part 2: Cart with the motor connected**
  - [ ] Draw the FBD.
  - [ ] Explain why we model the cable as a spring.
  - [ ] Write the equation and the DC motor model.
  - [ ] Do the step-response hand calculation (overshoot → ζ, ωₙ) and say when it doesn't apply.
- [ ] **Part 3: Frequency response**
  - [ ] Write each transfer function with its poles.
  - [ ] Explain the magnitude and phase plots and the "likely order".
  - [ ] Do the ζ/ωₙ-from-one-frequency hand calculation.
  - [ ] Compare with the Lab 2 data.
- [ ] **Part 4: Friction, accelerometer, RC filter**
  - [ ] Write the equation of each.
  - [ ] Explain the RC filter trade-off: less noise but more delay.
  - [ ] Explain why the sensor settings change only the reading, never the cart's motion.
- [ ] **Paste in the figures.** They're already made, in `report/figures/`.
- [ ] **AI-use paragraph:** a short note saying AI helped write the code, based on `docs/AI_LOG.md`.

## 2. The validation report (already drafted)

- [ ] Read `report/VALIDATION_REPORT.md` and fix anything unclear.
- [ ] Add 2–3 screenshots of the app. `verify_all` saves them to `report/figures/app_*.png`.

## 3. Quick admin

- [x] Emailed the TA (Dec 5).
- [x] `verify_all` passed; `report/` figures and screenshots committed (Dec 5).

## 4. Video presentation (NEW — replaces the live demo; announcement Dec 5)

Rules: **5 minutes max**, **every group member speaks**, covers overview → method/modelling → results/demo, clear audio and visuals.
Submitted in its own Canvas box.

- [ ] Agree who says what (plan below) and write each person's lines.
- [ ] Record (Zoom / Teams with screen share works; MATLAB app on screen for the demo part). Aim for 4:30.
- [ ] Watch it back: under 5:00, everyone audible, app text readable. Export as MP4.

| Time | Who | What |
|---|---|---|
| 0:00–0:30 | Person 1 | Intro: OSCAR 7 digital twin in MATLAB; goal = model → solve with ode45 → identify ζ, ωₙ from Lab 1/2 → validate |
| 0:30–1:30 | Person 2 | Modelling: free cart m ẍ + c₀ẋ + k₀x = 0 (states x, ẋ); engaged cart adds k_c(yₘ − x); motor τω̇ + ω = Ku; accelerometer â = −ωₐ²z; RC filter. Each is its own function, integrated with ode45 |
| 1:30–3:15 | Person 3 | Live app demo: underdamped/critical/overdamped buttons → engaged step → friction on → full twin readouts (â, v_f) → Frequency Response: click at ωₙ, read ζ and ωₙ, 1 − a check |
| 3:15–4:15 | Person 4 | Results: Lab 1 ωₙ ≈ 26.6 rad/s, ζ 0.08 raw vs 0.17 corrected; TA step PO 48.6 % → ζ 0.224; X/F pointwise gives 8.944 / 0.2236 at every frequency; X/Yₘ not valid (cable damping zero); X/U not available (no PWM data) |
| 4:15–4:45 | Person 1 | Validation and limits: dry friction makes ζ amplitude-dependent, cm missing from the required model, TA data validate methods not OSCAR 7; wrap up |

(3 people: Person 1 also does the results. 5 people: split the demo in two.)

## 5. Submit on Canvas by 11:59 PM Mon Dec 7 (two separate boxes)

- [ ] **Box 1, project files:** one zip with
  - mathematical report (PDF)
  - validation report (PDF)
  - code: `models/`, `analysis/`, `app/`, `tests/`, `data/`, `report/`, `docs/`, plus `startup_oscar.m`, `verify_all.m`, `run_all_tests.m`
  - **don't include** `mse 281 lab info/` (student numbers), `old-web-repo/` or `video/` (recording helpers, has Python)
- [ ] **Box 2, video:** the MP4 (or a link, if Canvas asks for one)

**Optional, only if there's spare time:** record one real OSCAR 7 release in the lab and save it as a CSV file. That would replace the peaks-only Lab 1 data, our weakest spot.
