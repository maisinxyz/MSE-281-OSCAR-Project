# OSCAR 7 Digital Twin: how to open it and how it works

A one-page guide to opening the app and explaining it in the demo. Everything is MATLAB R2026b. There is no Simulink, website or 3D.

## 1. Open it

In the MATLAB desktop (Command Window):

```matlab
cd('~/Projects/OSCAR Digital Twin')   % the repo folder
startup_oscar                         % puts models/, analysis/, app/, tests/ on the path
app = OscarTwinApp;                   % opens the GUI window
```

The window opens on the **Simulate** tab and immediately plays a first example: OSCAR 7 released from x₀ = 20 mm.

How the Simulate tab is laid out:

- **Header:** ▶ Run, ■ Stop, ↺ Reset and ＋ Keep run.
- **Left column:** collapsible cards (click ▾ / ▸ to open or close them):
  - Examples
  - System: model, cart setup, motor link
  - Input
  - Cart parameters
  - Friction
  - Accelerometer
  - RC filter
  - DC motor

  Cards and fields that don't apply to the chosen model or input are hidden. Hover over any field to see what it does.
- **Right side:**
  - The cart drawing, with a video-style bar: ↻ Replay, a time scrubber you can drag, and 1× / ½× / ¼× speed. Playback is real time at 1×.
  - Value cards in readable units (mm, mm/s, m/s², V, ...).
  - The response plot.

Things to try:

1. **Examples:** click **Underdamped**, **Critical** and **Overdamped** in turn.
2. **Engaged step:**
   - Under System, set Cart setup to *TA cart · motor engaged* and turn the Motor link to **Engaged**.
   - Under Input, choose *Step in motor position yₘ*, set the step size to 10 mm, then press **▶ Run**. The cart rings and settles at 5 mm.
3. **Full twin:** set Model to **Cart + accelerometer + RC filter** and press Run. The â and v_f cards appear.
4. **Other tabs:**
   - Time Response overlays lab data and kept runs.
   - Frequency Response: click the curve to read ωₙ and ζ.
   - s-Plane shows poles and zeros.
   - Identification holds the Lab 1, Lab 2 and §9 tables.
   - Lab Data imports and exports files.

Look at the code itself:

```matlab
edit app/OscarTwinApp.m        % the window and tab 1 (Simulate)
edit app/tab_frf.m             % one file per other tab: tab_time, tab_frf, tab_splane, tab_ident, tab_data
edit analysis/oscar_simulate.m % the one place ode45 is called
edit models/cart_accel.m       % the one place the cart's force balance (m*xdd = ...) is written
```

Check everything in one command. It runs all tests, all demo scripts, and saves a screenshot of every app tab to
`report/figures/app_*.png`:

```matlab
verify_all
```

Run each checkpoint on its own (each subsystem works without the GUI, as the handout requires):
`demo_cp1` (free response), `demo_cp2` (engaged + step + motor), `demo_cp3` (FRF, poles, pointwise, order),
`demo_cp4` (friction, accelerometer, RC), `demo_validation` (§9 table, adjust/evaluate, discrepancies).

## 2. How the app works (system diagram)

```mermaid
flowchart LR
    subgraph GUI["app/  (only CALLS functions: no equations)"]
        T1["Tab 1 Simulate<br/>controls, Run, animation,<br/>value cards"]
        T2["Tab 2 Time Response"]
        T3["Tab 3 Frequency Response"]
        T4["Tab 4 s-Plane"]
        T5["Tab 5 Identification"]
        T6["Tab 6 Lab Data"]
    end
    subgraph MODELS["models/  (the physics)"]
        P["oscar_params<br/>presets + source of every value"]
        RHS["ODE right-hand sides<br/>free / engaged / force cart,<br/>motor, accelerometer, RC, full twin"]
        CA["cart_accel + friction_force<br/>(the force balance)"]
    end
    subgraph ANALYSIS["analysis/  (solve + identify)"]
        MI["make_input<br/>step / sine / array / motor→crank"]
        SIM["oscar_simulate<br/>ode45 (the only solver)"]
        FRF["frf_theory, frf_by_simulation,<br/>frf_from_timeseries"]
        ID["step_metrics, log_decrement,<br/>pointwise_id, order_hypothesis,<br/>poles_zeros, validation_table"]
        LD["loaders: Lab 1 peaks,<br/>TA Lab 2 files, any CSV"]
    end
    DATA[("data/  (never modified)<br/>Lab 1 REAL OSCAR 7<br/>Lab 2 TA SIMULATION")]

    T1 -->|"controls"| P --> SIM
    T1 --> MI --> SIM
    SIM --> RHS --> CA
    SIM -->|"res: t, x, ẋ, ẍ, â, vf, ω, θ"| T1 & T2
    T3 --> FRF & ID
    T4 --> ID
    T5 --> ID & LD
    T6 --> LD --> DATA
    T6 -->|"app.data"| T2
```

The same chain in words, for the demo:

1. **Parameters.** `oscar_params(preset)` builds one struct `p` (m, k0, c0, kc, friction, accelerometer, RC and motor values).
   Every value carries its source: REAL OSCAR 7 (Lab 1), TA SIMULATION, ASSUMED or ILLUSTRATIVE. The banner at the top of
   tab 1 shows which values were not measured.
2. **Input.** `make_input` builds the forcing: a free release, a ym or F step or sine, an imported array, or a motor
   command passed through the crank (`motor_to_ym`).
3. **Solve.** `oscar_simulate(p, in, tspan, opts)` picks the right-hand side for the chosen subsystem and integrates it
   with **ode45**. Integration is split at step onsets, and the stick/slip event loop runs when Coulomb friction is on. The
   result `res` holds t, x, ẋ, ẍ, â, vf, ω and θ on a uniform grid.

   | Subsystem | States | Equation |
   |---|---|---|
   | Cart, disengaged | [x, ẋ] | m ẍ + c0 ẋ + k0 x = 0 (+ friction) |
   | Cart, engaged | [x, ẋ] | m ẍ + c0 ẋ + (k0+kc) x = kc yₘ(t) |
   | Motor | [ω, θ] | τ ω̇ + ω = K u, θ̇ = ω |
   | Accelerometer | [z, ż] | z̈ + 2ζa ωa ż + ωa² z = −ẍ, â = −ωa² z |
   | RC filter | vf | RC v̇f + vf = va (va = â) |
   | Full twin | [x, ẋ, z, ż, vf] | cart → accelerometer → RC. The sensor only reads the cart; it never pushes back on it |
4. **Show.** Tab 1 animates the cart from `res.x` and updates the readouts. The other tabs each call `api.update()` after
   every Run and redraw from the same `res`:
   - **Time Response:** x(t) against imported data and held runs, plus the RMSE.
   - **Frequency Response:** `frf_theory` curves. Clicking a point runs `pointwise_id` (a, b, 1−a check → ωn, ζ) and
     `order_hypothesis`.
   - **s-Plane:** `poles_zeros`.
   - **System Identification:** Lab 1 log decrement, TA step metrics, pointwise tables and the §9 `validation_table`.
   - **Experimental Data:** loads files in `data/` with their source labels and exports results with a provenance header.
5. **Rules the code keeps.**
   - X/U (PWM to cart) is never available because there is no PWM data. X/F and X/Yₘ are never plotted on the same axis.
   - Where the data cannot support a number, the app shows "not reliably identifiable" and the reason.

## 3. Folder map

| Folder | What is in it |
|---|---|
| `app/` | `OscarTwinApp.m` (window + Simulate tab), `draw_oscar.m` (2-D cart drawing), `tab_*.m` (tabs 2–6), `ui_style.m` / `ui_section.m` / `fmt_qty.m` (shared look, collapsible cards, readable units) |
| `models/` | parameters and every ODE right-hand side, one subsystem per file |
| `analysis/` | ode45 driver, inputs, FRF tools, identification, loaders, validation tables |
| `tests/` | `test_*.m` (automatic checks, `run_all_tests`) and `demo_cp1..4.m`, `demo_validation.m` |
| `report/` | figures and tables made by the demo scripts, and the short validation report |
| `data/` | raw Lab 1 (real OSCAR 7) and Lab 2 (TA simulation) files, never modified |
| `docs/` | handout PDFs, physics notes, AI log, design log, this guide |

## 4. Demo running order (~10 min, handout §10.5)

1. `demo_cp1`: free response, damping cases, Lab 1 identification and overlay, dry-friction note.
2. `demo_cp2`: engaged step and sine, motor module on its own, motor → crank → cart, TA step metrics.
3. `demo_cp3`: FRFs, pointwise table (constant on the ideal model), TA X/F (valid) against X/Yₘ (drifts: zero), s-plane, order hypothesis.
4. `demo_cp4`: friction decay and phase plane, accelerometer (changes the reading, not the cart), RC trade-off.
5. GUI, `app = OscarTwinApp;`:
   - Engaged step with friction ON on `ta_engaged_required`.
   - Switch to Full twin and change ζa: â rings and the cart does not change.
   - Frequency Response, X/F: click a point and explain a = cos φ / M, b = −sin φ / M, the 1−a > 0 check, ωn = ω/√(1−a)
     and ζ = b/(2√(1−a)).
   - Switch to X/Yₘ Case C and show "not reliably identifiable".
   - s-Plane: Case C poles −1 ± 8.888j and the zero at −33.3.
6. `demo_validation`: the §9 table, adjust/evaluate, discrepancies.
