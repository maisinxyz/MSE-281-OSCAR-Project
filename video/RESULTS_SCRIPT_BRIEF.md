# Brief for an AI: write the "Results" part of our project video

**Paste this whole file into an AI and ask:**
*"Using this brief, write my spoken script for the Results section, plus what should be on screen for each line."*

---

## 1. The task

- **Course:** MSE 281 (SFU, Fall 2026).
- **Project:** a MATLAB "digital twin" of our lab's OSCAR 7 cart-and-spring rig.
- **Video:** at most 5:00 long, and every group member speaks. The sections are:

  | Time | Section | Who |
  |---|---|---|
  | 0:00–0:30 | Intro | someone else |
  | 0:30–1:30 | Modelling | someone else |
  | 1:30–3:15 | App demo | Vince, screen recording of the app |
  | 3:15–4:15 | **Results** | **me** (this brief) |
  | 4:15–4:45 | Validation, limits, wrap-up | someone else |

- **What to write:** about **60 seconds** of speech, roughly **140–160 words** at a calm pace.
- **Opening:** start with a short hand-off from the demo, for example "So what did we actually find?".
- **Closing:** end with a hand-off to the validation/limits speaker.
- **Tone:** plain, spoken, student voice. Short sentences, no jargon dumps. Read numbers aloud naturally, e.g. "about twenty-six and a half radians per second".
- **Output format:** a two-column table, **"Say"** | **"On screen"**, with rough timestamps. Then a plain read-aloud version.
- **Figures:** only use those listed in section 4.

## 2. Background the listener already has (don't re-explain)

- **The cart:** a mass on springs with damping, m ẍ + c ẋ + k x = 0.
- **ζ (zeta):** the damping ratio.
- **ωₙ:** the natural frequency in rad/s.
- **Our data:**
  - **Lab 1:** our real OSCAR 7, but we only have peak readings, not full recordings.
  - **Lab 2:** the TA's idealized **simulator**, not hardware. The real rig had too much friction, so the class used the simulator.
- **Tools:** everything is solved with ode45 in MATLAB.

## 3. The results (all numbers are from our code; use them exactly)

### A. Lab 1: real OSCAR 7, free release (1200 g, medium springs)

- **Method:**
  - The damped frequency ωd comes from the time between peaks.
  - ζ comes from the **log decrement**, ln(peak₁ / peak₂), and from those two we get ωₙ.
- **Results:**
  - **ωₙ ≈ 26.4–26.6 rad/s** (ωd ≈ 26.2 rad/s), consistent across runs B2, D1, D2.
  - **ζ:**
    - About **0.07–0.08** from the raw peaks.
    - About **0.12–0.17** after removing the rest-position offset. The raw peaks were measured from the wrong zero, which makes ζ look too small.
    - For run B2: ζ is 0.080 raw and **0.173 corrected**.
- **ζ changes with amplitude:**
  - Corrected ζ rises as swings get smaller: **0.111 at 31 mm → 0.128 at 15.6 mm → 0.173 at 12.3 mm**.
  - That is the fingerprint of **dry (Coulomb) friction**, so a single damping number can't describe the real cart exactly.
- **Model check:**
  - We tuned the model on run B2: m = 1.37 kg, k = 970 N/m, c = 12.6 N·s/m.
  - Then we tested it on runs D1 and D2, which it had never seen.
  - Peak error was **1.8 mm (D1)** and **4.3 mm (D2)**, RMS. Most of that error is from the friction effect above.
- **Honest caveats** (mention one briefly at most):
  - Some small-spring runs had their first peak clipped at the sensor limit (41.08 mm).
  - Peak timing is only ±0.005 s.

### B. Lab 2 step response (TA simulator, force step, trial 1, c = 4 N·s/m)

- **Overshoot:** **48.6 %**, which gives **ζ = 0.224** and **ωₙ = 8.94 rad/s**.
- **Model fit:** our model matches the simulator curve almost exactly; the error is effectively zero (RMSE about 10⁻⁸ mm).
- **Trial 2 (c = 20):** **no overshoot**, so ζ and ωₙ are "**not reliably identifiable**" from the step. This is the honest result: a smooth curve doesn't prove it's overdamped.

### C. Frequency response (sine sweeps, TA simulator)

- **The pointwise method:** pick one frequency, read the gain and phase, and solve for ζ and ωₙ. This only works if the system really is the ideal second-order shape.
- **Force sweep, X/F (force → cart position):**
  - It gives **ωₙ = 8.944 rad/s and ζ = 0.224 at every frequency** from 1 to 6 Hz.
  - That matches the step result, so the method works when the model fits.
- **Motor sweep, X/Yₘ (motor position → cart position):**
  - The estimates **drift**: ωₙ from 9.0 to 13.4 rad/s, and ζ from 0.04 to 1.55.
  - The reason is that the simulator includes **cable damping**, which adds a "zero" to the transfer function. The phase levels off around −130° instead of going to −180°.
  - So here ζ/ωₙ are **not reliably identifiable** with the simple formula.
  - Adding the cable damping (Case C, our extension) fixes the fit.
- **X/U (PWM command → position):** **not available**. The simulator gives no PWM data, and we didn't substitute a different input for it.

### D. Friction and sensors (optional, one line if time)

- **Friction:** the cart stops slightly off target, 0.2 mm from 5 mm.
- **Sensors:** changing the accelerometer or RC filter changes **only the reading**, never the cart's motion.

### E. The key message (the closing idea of my section)

- **The methods were checked:**
  - Step identification and the FRF method agree (ζ 0.224, ωₙ 8.94).
  - Both match the simulator.
  - The real OSCAR 7 gives ωₙ ≈ 26.6 rad/s.
- **Where we say "not reliably identifiable":** where the data can't support a number (no overshoot, cable-damping zero, no PWM data).
- **The real cart's limit:** its damping isn't one constant, because of dry friction.

## 4. Figures available for "On screen" (in `report/figures/`)

| File | Shows | Source label |
|---|---|---|
| `cp1_lab1_overlay.png` | Lab 1 peaks vs model | REAL OSCAR 7 + MODEL |
| `cp4_friction_zeta_vs_amplitude.png` | ζ rising as amplitude falls | REAL OSCAR 7 + MODEL |
| `cp2_lab2_partA.png` | Step response, data vs model, trials 1 and 2 | TA SIMULATION + MODEL |
| `cp3_lab2_XF.png` | X/F FRF, data points on the theory curve | TA SIMULATION + MODEL |
| `cp3_lab2_XYm.png` | X/Yₘ FRF, required model vs Case C, phase levelling off | TA SIMULATION + MODEL |
| `val_overlays.png` | All overlays in one figure | mixed (labelled) |
| `app_5_system_identification.png` | App's identification table | app screenshot |

There is also a summary table in `report/tables/validation_table.csv` (ωₙ and ζ for every method). Keep it on screen for at most 3 s, since it's dense.

## 5. Rules the script must follow (marking-relevant)

1. **Call Lab 2 the "TA simulation"**, not hardware. Lab 1 is the real OSCAR 7.
2. **Never mix X/F, X/Yₘ and X/U.** They are different inputs with different units: mm/N, mm/mm, and mm per PWM count.
3. **Don't invent numbers.** Where the brief says "not reliably identifiable", say that and give the reason.
4. **Don't quote the handout's Appendix A example numbers** as our results.
5. **Stay within about 60 s.** If it runs long, cut section D first, then the caveats.
