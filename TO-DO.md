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

- [ ] **Email the TA today.** Ask them to confirm:
  - that using the TA simulator data for Lab 2 is OK. The real rig had too much friction, so we have no PWM data.
  - that Lab 1 peak readings are OK in place of a full recording.
  - what to submit, and when our demo slot is.
- [ ] **Vince:** run `verify_all` once more, then commit the `report/` folder so the figures and screenshots are in the repo.

## 4. Demo practice (Dec 5–6)

- [ ] Everyone can explain every equation and what its states are, without notes. **The handout requires this.**
- [ ] Practise the app run-through in `docs/APP_GUIDE.md` §4:
  - run each part
  - show the full twin
  - click one point on the frequency plot and explain the numbers
- [ ] Know the usual questions. The answers are in `docs/PAPER_WORK.md` V.5:
  - why the different frequency-response types can't be compared
  - why phase alone can't tell you the order
  - why friction breaks the log decrement

## 5. Submit (Mon Dec 7)

- [ ] Mathematical report
- [ ] Validation report
- [ ] Code zip: the `models/`, `analysis/`, `app/`, `tests/`, `data/` and `report/` folders, plus the three `.m` files at the top
- [ ] **Don't include** `mse 281 lab info/` (it has student numbers) or `old-web-repo/`

**Optional, only if there's spare time:** record one real OSCAR 7 release in the lab and save it as a CSV file. That would replace the peaks-only Lab 1 data, our weakest spot.
