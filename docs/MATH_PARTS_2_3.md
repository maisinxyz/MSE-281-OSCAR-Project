# Math report: Parts 2 and 3 (to copy out by hand)

This uses the same layout as the Part 1 / Part 4 pages: setup, assumptions, derivation, numbers. Every number was checked
against the project code (`report/tables/`). Items marked **[extra]** are optional.

**Sources:**
- TA cart (Lab 2, **TA simulation, not hardware**): m = 1 kg, k₀ = 40 N/m, c₀ = 0.8 N·s/m, k_c = 40 N/m (engaged).
- Part A cart: m = 1 kg, k = 80 N/m, c = 4 or 20 N·s/m.
- Motor values τ and K, and the crank radius A, are **ASSUMED**: we have no data for them.

---

# Part 2: Motor engaged (compliant coupling), step, DC motor

## 2.1 Sketch and FBD

**Sketch** (motor engaged):
```
 wall ─/\/\/─ k₀ ─┐                      ┌─ cable (spring k_c) ─/\/\/─ motor side
                  │  [  m  ]  ──→ x      │                              ──→ yₘ
 wall ──[ c₀ ]────┘                      
```
- Draw k₀ and c₀ from the wall to the left of the cart.
- Draw the cable as a spring k_c from the right of the cart to the motor/crank point, which moves yₘ.

**FBD of the cart** (+x to the right):
- spring force **k₀x** ← (left)
- damper force **c₀ẋ** ← (left)
- cable force **k_c(yₘ − x)** → (right; it pulls the cart toward the motor point)

## 2.2 Why the cable is a spring (model choice)

- **Case A** (force applied straight to the cart): the motor doesn't push the cart directly, so it doesn't fit.
- **Case B** (moving base, rigid link): this assumes the cart follows the motor exactly, but the cable stretches.
- **Case C** (compliant coupling): the cable stretches, so it acts like a spring **k_c** between the motor point yₘ and the cart.
  This is the closest fit, and it's the required model. Cable damping c_m is left out.
- yₘ is **prescribed**: we set it directly. This is not the PWM equation.
- **Limits:** a taut cable isn't a perfect linear spring. Slack, backlash and motor inertia are ignored.

**Assumptions:**
1. linear springs k₀ and k_c
2. viscous damping c₀ẋ, with no cable damping
3. rigid cart, massless cable
4. the cable stays taut
5. yₘ(t) is prescribed: the cart doesn't slow the motor down
6. horizontal motion

## 2.3 Equation of motion

ΣF = m ẍ:
   −k₀x − c₀ẋ + k_c(yₘ − x) = m ẍ

**m ẍ + c₀ẋ + (k₀ + k_c)x = k_c yₘ(t)**

- input = yₘ (m), output = x (m)

## 2.4 State equations

x₁ = x, x₂ = ẋ

- ẋ₁ = x₂
- ẋ₂ = [k_c yₘ − (k₀ + k_c)x₁ − c₀x₂] / m

**Formulas:**
- ωₙ = √((k₀ + k_c)/m)
- ζ = c₀ / (2√(m(k₀ + k_c)))
- steady state after a step of size Y₀: set ẍ = ẋ = 0, so **x_ss = k_c/(k₀ + k_c) · Y₀**

**Numbers (TA engaged cart):**
- k₀ + k_c = 40 + 40 = 80 N/m
- ωₙ = √(80/1) = **8.944 rad/s**
- ζ = 0.8 / (2√80) = 0.8 / 17.889 = **0.0447**
- ζωₙ = 0.0447(8.944) = 0.40
- ωd = 8.944√(1 − 0.0020) = **8.935 rad/s**
- poles: **s = −0.40 ± j8.935**

**Step yₘ = 10 mm:**
- x_ss = (40/80)(10) = **5 mm**. The cable shares the load with k₀, so the cart only goes halfway.
- PO = e^(−πζ/√(1−ζ²)) = e^(−0.1406) = 0.869, i.e. **86.9 %**
- peak = 5(1.869) = 9.34 mm
- Td = 2π/8.935 = 0.703 s

## 2.5 Sine in yₘ (prescribed)

- Input: yₘ = Y sin ωt.
- Steady state: x = Y·|G| sin(ωt + φ), where G = X/Yₘ (see 3.1).

**Example at 1 Hz** (ω = 6.283 rad/s, Y = 10 mm):
- (k₀ + k_c) − mω² = 80 − 39.48 = 40.52
- c₀ω = 0.8(6.283) = 5.027
- |G| = 40 / √(40.52² + 5.027²) = 40 / 40.83 = **0.980 mm/mm**
- φ = −tan⁻¹(5.027 / 40.52) = **−7.07°**
- So x = 9.80 sin(ωt − 7.07°) mm.

## 2.6 DC motor module (separate subsystem)

**Derivation** (armature inductance L neglected):
- armature circuit: u = R i + K_b ω
- rotor: J ω̇ + b ω = K_t i
- Substitute i = (u − K_b ω)/R:
   J ω̇ + (b + K_t K_b/R) ω = (K_t/R) u

**τ ω̇ + ω = K u**, where:
- τ = J / (b + K_t K_b/R)
- K = K_t / (bR + K_t K_b)

**Angle:** θ̇ = ω. **States:** θ and ω.

**Values (ASSUMED):** τ = 0.05 s, K = 50 rad/s per unit command.

**Step u = 1:**
- ω(t) = Ku(1 − e^(−t/τ)) = 50(1 − e^(−20t))
  - at t = τ = 0.05 s: ω = 0.632(50) = 31.6 rad/s
  - ω_ss = 50 rad/s (≈ 477 rpm)
- θ(t) = Ku[t − τ(1 − e^(−t/τ))]: after the start-up, **θ keeps ramping**.
  This is not a position servo, because the pole at s = 0 is an integrator.

**Transfer functions:**
- Ω/U = K/(τs + 1): pole at −1/τ = **−20 rad/s**
- Θ/U = K/(s(τs + 1)): poles at **0 and −20**

**FRF of Ω/U:**
- |Ω/U| = K/√(1 + (ωτ)²)
- φ = −tan⁻¹(ωτ)
- Corner at ω = 1/τ = 20 rad/s (3.18 Hz): |Ω/U| = 50/√2 = 35.4, φ = −45°.
- High-frequency slope −20 dB/dec. The phase goes from 0° to −90°.

**Idealized motor + cart link:**
- crank: yₘ = A sin θ (A = 10 mm, ASSUMED)
- At steady speed ω_ss = Ku, yₘ is a sine at frequency ω_ss/2π, which then drives the cart through 2.3.
- Assumption: no cable-load feedback on the motor. So this does **not** predict PWM → cart (X/U).

## 2.7 Step identification by hand: TA Part A trial 1 (Lab 2, TA SIMULATION)

**Setup:** force step F₀ = 4 N at t = 1 s on m = 1 kg, k = 80 N/m, c = 4 N·s/m. This is Case A.
- EOM: m ẍ + c ẋ + k x = F(t)
- x_static = F₀/k = 4/80 = 50 mm

**Formulas** (valid only when the system is underdamped, second order with no zero, and starts from rest):
- **ζ = −ln(PO) / √(π² + ln²(PO))**
- **ωd = 2π/Td**
- **ωₙ = ωd / √(1 − ζ²)**

**From the data:** PO = 48.64 %, Td = 0.721 s.

ζ:
- ln(0.4864) = −0.7207 → ln² = 0.5194
- π² + 0.5194 = 9.8696 + 0.5194 = 10.389 → √10.389 = 3.2232
- ζ = 0.7207 / 3.2232 = **0.2236**

ωₙ:
- ωd = 2π / 0.721 = **8.718 rad/s**
- √(1 − ζ²) = √(1 − 0.0500) = 0.9747
- ωₙ = 8.718 / 0.9747 = **8.944 rad/s**

**Check against the parameters:**
- ωₙ = √(80/1) = 8.944 ✓
- ζ = 4/(2√80) = 0.2236 ✓
- peak time tp = π/ωd = 0.360 s after the step (t = 1.360 s)
- peak = 50(1 + 0.4864) = **74.3 mm**

**Other metrics:** rise time (10–90 %) = 0.137 s, settling time (2 %) = 1.89 s.

## 2.8 Trial 2 (c = 20): when identification doesn't apply

- The response rises with **no overshoot**: rise time 0.442 s, settling time 0.795 s.
- PO, Td, ζ and ωₙ: **not reliably identifiable** from this step, because there's no overshoot to measure.
- A response with no overshoot doesn't prove the system is overdamped. A noisy or nearly critical response can look the same.
- For reference, the simulator's parameter gives ζ = 20/17.889 = 1.118. That is a known setting, not an identified value.

## 2.9 Δk and Δc (engaged minus disengaged)

**Not reliably identifiable for OSCAR 7.**
- Lab 1 is our real cart, disengaged, with peak readings only. There is no engaged OSCAR 7 data.
- Lab 2 is a TA simulation of a different cart (k 80 N/m vs OSCAR 7's 964 N/m).
- So subtracting the two numbers doesn't mean anything.

## 2.10 [extra] Case C: adding cable damping c_m

- EOM: m ẍ + (c₀ + c_m)ẋ + (k₀ + k_c)x = c_m ẏₘ + k_c yₘ
- With the TA values: c_m = 1.2, so c₁ = 2.0 and k₁ = 80.
- An ideal step in yₘ makes ẏₘ an impulse, so the velocity jumps: ẋ(0⁺) = c_m Y₀/m.
  That's why the normal PO formula is no longer exact.

---

# Part 3: Frequency response, order, identification

## 3.1 Transfer functions

Laplace transform with zero initial conditions, then put s = jω.

| Pair (units) | Transfer function | Poles / zeros (TA numbers) | DC gain | High-frequency slope |
|---|---|---|---|---|
| **X/F** (m/N) | 1/(ms² + cs + k) | −2 ± j8.718 (c = 4) | 1/k = 12.5 mm/N | −40 dB/dec |
| **X/Yₘ** (m/m), required | k_c/(ms² + c₀s + k₀ + k_c) | −0.40 ± j8.935, no zeros | k_c/(k₀ + k_c) = 0.5 | −40 dB/dec |
| **Ω/U** | K/(τs + 1) | −20 | K = 50 | −20 dB/dec |
| **Θ/U** | K/(s(τs + 1)) | 0, −20 | ∞ (integrator) | −40 dB/dec |
| Â/Ẍ (accelerometer) | ωₐ²/(s² + 2ζₐωₐs + ωₐ²) | −16 ± j799.8 | 1 | −40 dB/dec |
| V_f/V_a (RC) | 1/(RCs + 1) | −100 | 1 | −20 dB/dec |
| [extra] X/Yₘ Case C | (c_m s + k_c)/(ms² + c₁s + k₁) | poles −1 ± j8.888, **zero −33.3** | 0.5 | −20 dB/dec |

- **X/U (PWM → x, mm per PWM count): not available.** The TA simulation has no PWM data. X/Yₘ and X/F are different
  input/output pairs, so they can't stand in for it.

**Derivation, X/Yₘ (required):**
- Laplace of 2.3: (ms² + c₀s + k₀ + k_c) X = k_c Yₘ, so X/Yₘ = k_c/(ms² + c₀s + k₀ + k_c).
- Poles: roots of ms² + c₀s + (k₀ + k_c) = 0, i.e. s = −ζωₙ ± jωd = −0.40 ± j8.935.

## 3.2 Normalized FRF, magnitude and phase

X/F = 1/(ms² + cs + k). Multiply by k (that is, divide x by x_static = F/k):

   **H = kX/F = 1/(s²/ωₙ² + 2ζs/ωₙ + 1)**

Put s = jω and r = ω/ωₙ:

   **H = 1/(1 − r² + j2ζr)**

- **|H| = 1/√((1 − r²)² + (2ζr)²)**
- **φ = −tan⁻¹(2ζr / (1 − r²))**. Use atan2, so φ runs from 0° to −180°.

**Key points:**
- r → 0: |H| → 1, φ → 0°
- r = 1: φ = **−90°**, |H| = **1/(2ζ)**
- r → ∞: |H| → 1/r², which is −40 dB/dec, and φ → −180°
- resonance peak at r = √(1 − 2ζ²), height M_peak = 1/(2ζ√(1 − ζ²)). It only exists if ζ < 0.707.

**Numbers:**
- TA X/F (ζ = 0.2236): peak at r = √(1 − 0.1) = 0.949 (1.35 Hz), with M_peak = 1/(2(0.2236)(0.9747)) = **2.29**
- TA X/Yₘ required (ζ = 0.0447): sharp peak, |H| at r = 1 is 1/(2·0.0447) = 11.2, so X/Yₘ = 0.5 × 11.2 = 5.6 mm/mm

## 3.3 Likely order (with limits)

| FRF | Poles / zeros | High-frequency slope | Phase | Hypothesis |
|---|---|---|---|---|
| X/F, X/Yₘ (model) | 2 / 0 | −40 dB/dec | 0 → −180° | second order plausible |
| Ω/U, V_f/V_a | 1 / 0 | −20 dB/dec | 0 → −90° | first order |
| Θ/U | 2 (one at 0) / 0 | −40 dB/dec | −90 → −180° | integrator + first order |
| X/Yₘ Case C | 2 / 1 | −20 dB/dec | dips to −144°, recovers to −90° | 2 poles + 1 zero |

**Limits:**
- Slope rule: high-frequency slope = −20 × (number of poles − number of zeros) dB/dec. A zero hides a pole.
- The TA X/Yₘ data's phase only reaches about −143° at 3 Hz and recovers to −128° at 6 Hz.
  That does **not** mean the system is first order: the zero from cable damping does this.
  The handout says not to infer order from phase alone.
- The data span 1–6 Hz, only 0.78 decades, which is too short to measure a high-frequency slope.

## 3.4 Pointwise ζ, ωₙ from one frequency: derivation

Invert the normalized FRF:
- 1/H = (1 − r²) + j(2ζr)
- With H = M e^{jφ}: 1/H = (1/M)e^{−jφ} = (cos φ)/M − j(sin φ)/M

Match the real and imaginary parts:
- **a = cos φ / M = 1 − r²**
- **b = −sin φ / M = 2ζr**

Then:
- r² = 1 − a, so r = √(1 − a)
- **ωₙ = ω / √(1 − a)**
- **ζ = b / (2√(1 − a))**

**Conditions:**
- Requires **1 − a > 0**, otherwise the square root is imaginary and the point is invalid.
- Special case φ = −90°: a = 0, so ωₙ = ω and ζ = 1/(2M).
- Valid only for the normalized second-order prototype: no zero, correct gain normalization, ideal linear system.

## 3.5 Pointwise check on the ideal model (X/F, ωₙ 8.944, ζ 0.2236)

**r = 0.5** (ω = 4.472 rad/s):
- 1 − r² = 0.75, 2ζr = 0.2236
- M = 1/√(0.5625 + 0.0500) = 1/0.7826 = 1.2778
- φ = −tan⁻¹(0.2236/0.75) = −16.60°
- a = cos(−16.60°)/M = 0.9583/1.2778 = 0.7500, so 1 − a = 0.25 > 0 ✓
- b = 0.2857/1.2778 = 0.2236
- ωₙ = 4.472/0.5 = **8.944**, ζ = 0.2236/(2 · 0.5) = **0.2236**

**r = 1** (ω = 8.944 rad/s):
- M = 1/(2 · 0.2236) = 2.236, φ = −90°
- a = 0, so 1 − a = 1
- ωₙ = **8.944**, ζ = 1/(2 · 2.236) = **0.2236**

**r = 1.5** (ω = 13.416 rad/s):
- 1 − r² = −1.25, 2ζr = 0.6708
- M = 1/√(1.5625 + 0.4500) = 1/1.4186 = 0.7049
- φ = −(180° − 28.22°) = −151.78°
- a = cos φ/M = −0.8811/0.7049 = −1.25, so 1 − a = 2.25 > 0 ✓
- b = 0.4729/0.7049 = 0.6708
- ωₙ = 13.416/1.5 = **8.944**, ζ = 0.6708/(2 · 1.5) = **0.2236**

**Result:** all three frequencies give the same ωₙ and ζ. For an ideal linear second-order system, a and b come straight from
1 − r² and 2ζr, so every frequency returns the same answer.

## 3.6 Pointwise on Lab 2 data (TA SIMULATION)

### X/F force sweep (valid case)

The TA X/F gain is in mm/N. Normalize it with M = |X/F| × k.

**1 Hz** (ω = 6.283 rad/s): gain 20.972 mm/N, φ = −31.81°
- M = 0.020972 × 80 = 1.678
- a = cos(31.81°)/M = 0.8498/1.678 = 0.5065, so **1 − a = 0.4935 > 0 ✓**
- b = sin(31.81°)/M = 0.5271/1.678 = 0.3141
- ωₙ = 6.283/√0.4935 = 6.283/0.7025 = **8.944 rad/s**
- ζ = 0.3141/(2 × 0.7025) = **0.2236**

**2 Hz** (ω = 12.566 rad/s): M = 0.8628, φ = −147.17°
- a = −0.8403/0.8628 = −0.9739, so **1 − a = 1.9739 > 0 ✓**
- b = 0.5422/0.8628 = 0.6284
- ωₙ = 12.566/1.4049 = **8.944 rad/s**
- ζ = 0.6284/(2 × 1.4049) = **0.2236**

**Result:** the same values at every frequency (8.944 / 0.2236 at all 8 points), matching the step result in 2.7.
The method is valid here because X/F × k is exactly the normalized prototype.

### X/Yₘ motor sweep (not valid)

Assume the required model and normalize by k_c/(k₀ + k_c) = 0.5:

| f (Hz) | ωₙ estimate | ζ estimate |
|---|---|---|
| 1 | 9.05 | 0.043 |
| 2 | 9.50 | 0.226 |
| 6 | 13.4 | 1.55 |

- The estimates **drift** with frequency.
- Reason: the simulator includes cable damping (Case C), which adds a **zero** at −k_c/c_m = −33.3 rad/s. The data aren't
  the normalized prototype.
- Conclusion: ζ and ωₙ are **not reliably identifiable** from X/Yₘ with the pointwise formulas.

## 3.7 s-plane (sketch the poles; × = pole, ○ = zero)

| System | Poles |
|---|---|
| OSCAR 7 disengaged (Part 1) | −4.58 ± j26.2 |
| TA Part A (c = 4) | −2.0 ± j8.718 |
| TA engaged, required | −0.40 ± j8.935 (close to the jω axis, so lightly damped) |
| Motor | 0 and −20 |
| RC filter | −100 |
| Accelerometer | −16 ± j800 (far left, so fast; it barely affects the cart-frequency readings) |
| [extra] Case C | poles −1.0 ± j8.888, zero −33.3 |

All poles are in the left half-plane, so every system is stable. The motor's pole at 0 is marginal, because θ ramps.

## 3.8 Lab 2 comparison paragraph (write in sentences)

- **Data and units:** the TA X/Yₘ sweep (mm/mm, 1–6 Hz) is a **TA simulation, not hardware**.
- **Gain:** it peaks near **1.5 Hz at about 2.0 mm/mm**. The sweep step is 0.25 Hz, so the true peak is only bracketed.
- **Phase:** it goes from −6.6° at 1 Hz, crosses −90° between 1.25 and 1.5 Hz, then levels off at −128° to −143°
  instead of reaching −180°.
  - This is the cable-damping zero, so the required model (no c_m) misses the phase by up to about 50° at 6 Hz.
  - The Case C model fits.
- **X/F sweep:** it matches the model to within 0.02 % in gain, and gives a consistent ζ = 0.2236 and ωₙ = 8.944.
- **Motor:** the simulator prescribes yₘ, so no motor lag appears.
- **Friction:** dry friction was off in the simulator. The real Lab 2 rig had too much friction, which would flatten the
  resonance peak.
- **X/U:** not available (no PWM data).
- **Plots:** X/Yₘ, X/F and X/U are never plotted on one gain axis, because their units and inputs differ.

## 3.9 [extra] Sine–cosine check, Case C at 1.5 Hz

Values: ω = 9.425 rad/s, k₁ = 80, c₁ = 2.0, k_c = 40, c_m = 1.2.
- k₁ − mω² = 80 − 88.83 = −8.83
- c₁ω = 18.85
- c_m ω = 11.31

Gain:
- |X/Yₘ| = √(40² + 11.31²) / √(8.83² + 18.85²) = 41.57 / 20.82 = **1.997**
- The TA data give 2.001.

Phase:
- φ = tan⁻¹(11.31/40) − atan2(18.85, −8.83) = 15.79° − 115.10° = **−99.3°**
- The TA data give −99.33°.
