# Physics notes — equations, parameters and derivations carried over

Gathered from: the project handout (`docs/handout/MSE281_OSCAR_Digital_Twin_Project.pdf`, "HO"), the Lab 2
manual (`docs/handout/MSE281_Lab2_Manual.pdf`, "L2"), and the old web project's prompt and inputs (§4 of
the old `CLAUDE_CODE_PROMPT.md`, plus `docs/legacy/INPUTS.md`).

**Verified 2026-11-20.** All 8 equation images in the handout (pp. 3–5) were extracted, OCR'd (Apple Vision) and
visually checked. The Lab 2 manual pages were rendered and checked the same way. Every equation below matches
the PDFs. The Case C X/Yₘ formula (closed form and sine–cosine solve) also reproduces the TA sweep summary to
within 0.2 % gain and 0.03° phase.

Notation: the handout uses **k_c** for coupling stiffness (and no cable damping). The Lab 2 manual uses
**k_m, c_m**. They are the same physical coupling. In code, use `kc` for the required model and treat `cm`
as the optional Case C extension.

## 1. Free mass–spring–damper (Checkpoint 1, HO §5)

    m ẍ + c0 ẋ + k0 x = 0
    ωn0 = √(k0/m),   ζ0 = c0 / (2√(m k0)),   ωd = ωn √(1−ζ²)
    states: x1 = x, x2 = ẋ   →   ẋ1 = x2,   ẋ2 = −(c0 x2 + k0 x1)/m

- Show underdamped, critically damped (ζ = 1) and overdamped cases.
- Log decrement: δ = (1/n) ln(x_i / x_{i+n}), ζ = δ / √(4π² + δ²). Peaks **must be measured from the rest position**.
- Parameters from Lab 1 (L2 §7): k0 = m ωn0², c0 = 2 m ζ0 ωn0, where m is the **total moving mass**.
- With dry friction, peaks decay linearly rather than exponentially, so log decrement does not give one amplitude-independent ζ (HO §5).

## 2. Engaged coupling (Checkpoint 2, HO §6; L2 §4)

Required model (prescribed motor-side displacement yₘ, no cable damping):

    m ẍ + c0 ẋ + (k0 + kc) x = kc yₘ(t)
    ωn = √((k0+kc)/m),   ζ = c0 / (2√(m(k0+kc)))

Lab 2 Case C (optional extension, needed to reproduce the TA sweep exactly):

    m ẍ + (c0 + cm) ẋ + (k0 + km) x = cm ẏₘ + km yₘ
    k1 = k0 + km,  c1 = c0 + cm,  ωn1 = √(k1/m),  ζ1 = c1/(2 m ωn1)

- For an ideal yₘ step of height Y0 with cm ≠ 0: x(0+) = 0, ẋ(0+) = cm Y0 / m (a velocity jump), x_ss = (km/k1) Y0.
  The standard PO formula is therefore **not exact** for Case C. In ode45, apply the jump as an initial condition or use a smoothed step, and document which.
- Case A (direct force): m ẍ + c ẋ + k x = F(t). Case B (moving base): m ẍ + c(ẋ−ẏ) + k(x−y) = 0. These are alternative idealizations, not interchangeable.
- The prescribed-yₘ model is **not** the equation for OSCAR under a raw PWM command (HO §6). Never claim a quantitative PWM→cart prediction from it.

## 3. DC motor module (HO §6)

    τ ω̇ + ω = K u,    θ̇ = ω       states [ω, θ]

- This is first-order speed with angle by integration. It is **not a position servo**: a sustained command keeps it rotating.
- Show its time response and FRF on its own. If yₘ is derived from θ (e.g. via crank/pulley geometry), state the assumption.
- τ and K are **not known** for OSCAR. Use lecture-note example values or labelled assumed values (IMPLEMENTATION_PLAN §12).
- The TA simulator drives the anchor with a crank, yₘ = A sin θ (max 480 rpm). At steady motor speed ω_ss = K u,
  yₘ is a sinusoid at f = ω_ss/2π. That's the idealized motor→cart link: prescribed, with no cable-load feedback.

## 4. Step-response identification (L2 §6.1, only when the response is underdamped and zero-free second order)

    PO = 100 |x_peak − x_final| / |x_final − x_initial|
    ζ1 = −ln(PO/100) / √(π² + ln²(PO/100))
    ωd1 = 2π / Td,   ωn1 = ωd1 / √(1 − ζ1²)

No overshoot means do not compute ζ from PO. A monotonic response does not prove overdamping.

## 5. Frequency response (Checkpoint 3, HO §7; L2 §9)

Normalized ideal second-order prototype, r = ω/ωn:

    H(jω) = 1 / (1 − r² + j 2ζ r)
    poles: −ζωn ± j ωn √(1−ζ²)   (real poles for ζ ≥ 1)

Case C, X/Yₘ (sine–cosine method, L2 §9):

    |X/Yₘ| = √(km² + (cm ω)²) / √((k1 − mω²)² + (c1 ω)²)
    φ      = atan2(cm ω, km) − atan2(c1 ω, k1 − mω²)

With cm = 0 this reduces to km/k1 times the normalized prototype.

Pointwise estimate from one point (ω, M = |H|, φ = ∠H), valid **only for the normalized ideal second-order prototype** (HO §7.3):

    a = cos φ / M,   b = −sin φ / M
    ωn_est = ω / √(1 − a),   ζ_est = b / (2√(1 − a))     require 1 − a > 0
    at φ = −90°: ωn = ω, ζ = 1/(2M)

Not valid for the Case C X/Yₘ (it has a numerator zero), for actuator- or sensor-inclusive FRFs, or for raw X/U.
Low-frequency estimates are numerically sensitive.

Likely-order hypothesis: base it on magnitude slope, phase trend (1st order: 0→−90°, 2nd order: 0→−180°,
more stages: beyond −180°) and pole locations. **Never infer order from phase alone** (zeros, integrators,
friction, bandwidth and input/output choice all affect it).

Measured sweep (L2 §8): X = (x_max − x_min)/2, gain = X/U (mm per PWM count), φ = −360° f Δt. State the sign convention and unwrap.

## 6. Friction (HO §8.1)

- Required: friction ON/OFF plus a magnitude, using **amplitude-averaged equivalent viscous damping** (state how the magnitude maps to c).
- Optional extension (only after everything else works): smooth Coulomb friction, F_f = −Fc tanh(ẋ/ε).
- For reference, the TA simulator uses an exact stick–slip Coulomb model (equal static and kinetic limits) with event handling. It is off in every exported file.
- Friction changes the **true cart motion**.

## 7. Virtual accelerometer (HO §8.2)

    z̈ + 2ζa ωa ż + ωa² z = −ẍ,      output â = −ωa² z

- z is the proof-mass displacement relative to the cart. Take ẍ from the cart model's state derivative, not by differencing.
- ωa and ζa are simulated sensor parameters, not settings of the installed MPU-6050.
- Changing ωa or ζa changes **only the reading**, not the cart motion (a required demonstration, HO §9).

## 8. RC low-pass filter (HO §8.3)

    RC v̇f + vf = va,    ωc = 1/(RC),   fc = ωc / 2π

- Input va = accelerometer output, with a documented scaling to volts.
- This is a virtual analog block, not an RC wired to the MPU-6050's digital I²C output.
- Show the trade-off between attenuation and phase lag in both time and frequency domains.

## 9. Parameter values on record

| Quantity | Value | Status |
|---|---|---|
| Lab 1 ωd / ωn (600 g, small) | 23.27 / 23.37 rad/s | Real, from report. ωd is trustworthy |
| Lab 1 ωd / ωn (800 g, small) | 20.60 / 20.64 rad/s | Real, from report |
| Lab 1 ωd / ωn (1200 g, small) | 17.45 / 17.49 rad/s | Real, from report |
| Lab 1 ωd (1200 g, medium; B2, D1, D2) | 26.18 rad/s | Real, consistent across 3 releases |
| Lab 1 ζ as reported | 0.051 – 0.092 | **Biased low** (raw peaks, offset not removed) |
| Lab 1 ζ, offset removed | ≈ 0.10 – 0.17 | Indicative, from the old INPUTS table. Recompute from `data/lab1` |
| k (small springs) ≈ 420 N/m, m_extra ≈ 0.175 kg | 3-point fit of 1/ωn² vs load | **Estimate, not measurement.** Also depends on the unresolved trial-order conflict |
| k (medium springs) ≈ 950 N/m | From ωn with the above m_extra | **Estimate**, inherits the same assumptions |
| Default twin config (old project's choice) | 1200 g load, medium springs | Student may change |
| TA sim, Part A | m 1 kg, k 80 N/m total, c 4 / 20, F0 4 N | Simulation ground truth |
| TA sim, Part B | m 1, k0 40, km 40, c0 0.8, cm 1.2, A 10 mm | Simulation ground truth |
| Handout Appendix A (ωn 125.7, ζ 0.06, m 1, k0 400, c 8, kc 800, ωa 800, ζa 0.02, R 10 kΩ, C 1 µF, fc 15.9 Hz) | – | **Illustrative only.** Never present these as OSCAR values or results |
| Motor τ, K; cable kc for real OSCAR; PWM→force/displacement scale | – | **Unknown.** Not reliably identifiable from current data |

## 10. Planned model–experiment discrepancies to discuss (from old INPUTS §4)

1. Cable damping cm is omitted in the required model, so the phase won't match the TA Case C sweep.
2. The real OSCAR has dry friction (amplitude-dependent ζ in Lab 1), while the TA simulation has none.
3. The parameter sets differ (real k ≈ 420–950 N/m vs simulation 80 N/m), so the TA data validates the *identification method*, not the OSCAR model.

Suggested adjust/evaluate split: Lab 1, adjust on B2 and evaluate on D1/D2. TA sim, adjust on Part A trial 1 and
evaluate on trial 2 and the Part B sweep.
