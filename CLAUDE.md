# OSCAR Digital Twin — MSE 281 (SFU, Fall 2026)

## Project summary

A MATLAB digital twin of the group's assigned **OSCAR V2** cart-and-rail mass–spring–damper rig, built as a
**programmatic MATLAB uifigure app** (decided Nov 23) with **ode45-based** solvers. The handout's pipeline is: physical system → model →
solution → response → identification → validation, using the group's own Lab 1 and Lab 2 data. Due **Mon Dec 7 2026**
(last day of classes). The project is worth 10 % of the course.

This replaces an earlier website attempt (`old-web-repo/`, reference only). **No Simulink, no website, no 3D/Blender.**

**Starting a session / "do the next step": `git pull`, then read `TO-DO.md` (what is left), then `docs/IMPLEMENTATION_PLAN.md` §0 (Session handoff) first; §0.7 explains how to work on Vince's Mac (local MATLAB via `matlab -batch`, subagent workflow, git order, lessons learned). It says what is done, what Vince must still run in MATLAB, and the exact next step.** **The remaining work is in `TO-DO.md` (the only to-do list). The step-by-step build plan is `docs/IMPLEMENTATION_PLAN.md`; derivation steps for the mathematical report are in `docs/PAPER_WORK.md`** (Vince writes the code). Confirmed facts: **OSCAR 7**. The **TA simulator data is the
intended Lab 2 dataset** (X/U is replaced by simulated X/Yₘ). No Lab 1 time series exists. Per-disk mass is irrelevant.

Authoritative sources, in priority order:
1. `docs/handout/MSE281_OSCAR_Digital_Twin_Project.pdf`: the project handout. **It wins any disagreement.**
2. `docs/handout/MSE281_Lab2_Manual.pdf`: Cases A/B/C, step identification, and the sine–cosine FRF.
3. `docs/handout/MSE281_Syllabus.pdf`: deadlines and the AI-use rules (§11).
4. `docs/PHYSICS_NOTES.md`: the extracted equations and parameter values with their status.
5. `data/README.md`: provenance, units and columns of every data file.

## The 4 checkpoints (handout §4–§8)

1. **Unpowered OSCAR (free response).** Disengaged FBD, m ẍ + c0 ẋ + k0 x = 0 with states x1 = x, x2 = ẋ, ode45 integration,
   underdamped/critical/overdamped demos, Lab 1 identification (ωd, log decrement, ζ0, ωn0), Lab 1 overlay, and why
   log decrement isn't amplitude-independent with dry friction.
2. **Engaged motor/cable + step.** Engaged FBD, compliant coupling m ẍ + c0 ẋ + (k0+kc) x = kc yₘ (no cable damping
   in the required model), prescribed yₘ step and sine, a separate first-order DC motor module (τ ω̇ + ω = K u, θ̇ = ω)
   with its own time response and FRF, an idealized motor+cart demo, Lab 2 step import, and step identification only where valid.
3. **FRF, order and identification.** Theoretical FRFs for the correct input/output pair, magnitude and phase, s-plane poles,
   a likely-order hypothesis with stated limits, pointwise ζ/ωn from a selected frequency (with the 1−a > 0 check), and the Lab 2 comparison.
4. **Full digital twin.** Friction ON/OFF + magnitude (equivalent viscous required, smooth Coulomb optional), virtual
   2nd-order accelerometer (â = −ωa² z), RC low-pass after the accelerometer, and the uifigure GUI (2-D animation,
   engaged/disengaged selector, controls, digital readouts, time plots with lab overlays, FRF + readout, s-plane, import/export),
   plus validation and a short report.

## Hard rules

1. **MATLAB only.** No Simulink, web stack, 3D assets or Python in deliverables.
2. **Integrate with `ode45`.** Never use `step()`, `impulse()`, `lsim()`, `initial()` or similar in place of integrating
   the state equations. Analytic/Control Toolbox results are allowed only as clearly labelled **cross-checks**
   (the handout §12 requires independently verifying one time simulation and one FRF).
3. **Math lives in separate `.m` functions**, one subsystem per function, readable and well commented. Every function
   documents its states, inputs, outputs and units. The team must be able to explain every ODE and its states in the demo.
4. **Each subsystem runs on its own** (its own test/demo script) **before the GUI is assembled.**
5. **The GUI only calls those functions.** No equations, ODEs or identification logic inside the `.mlapp`.
6. **Preserve data units and provenance.** Never modify files in `data/`. Convert units in one documented place.
   Label every plot/table source as "REAL OSCAR V2", "TA SIMULATION (not hardware)", "MODEL" or "ILLUSTRATIVE".
   **Lab 2 data is from the TA's idealized simulation HTML, not hardware.**
7. **Never invent identification results.** When the data doesn't support a number, write **"not reliably identifiable"**
   and give the reason (no overshoot, no resonance peak, too few peaks, 1−a ≤ 0, no PWM data, …). No resonance is a valid result.
8. **Do not equate X/U with X/F or X/Yₘ.** X/U = PWM→displacement (mm per PWM count), X/F = force→displacement,
   X/Yₘ = motor-side displacement→cart (mm/mm). Name the input in every variable, label and table row. Never overlay
   them as if they shared units or gains. The ideal pointwise ζ/ωn formulas apply only to the normalized second-order prototype.
9. **Handout Appendix A numbers are illustrative.** Never present them as OSCAR parameters or results.
10. **Lab 1 ζ caveats.** Reported ζ came from raw peaks (offset not removed). Show the offset-corrected value next to it and
    flag clipped first peaks (41.08 mm) and the D2 conflict (see `data/README.md`).
11. **AI disclosure** (syllabus §11): keep a running note of what AI generated, so the report can state it.

## Folder structure

```
OSCAR Digital Twin/
├── CLAUDE.md            this file
├── TO-DO.md             everything still to do before submission (the only to-do list)
├── docs/
│   ├── handout/         project handout, Lab 2 manual, syllabus (PDFs)
│   ├── reference/       TA_lab2_simulator.html (provenance of the Lab 2 data; not project code)
│   ├── IMPLEMENTATION_PLAN.md  build plan + session handoff (history; code comments cite its S-steps)
│   ├── PAPER_WORK.md    derivation steps, symbol sheet, check values, demo Q&A for the report
│   ├── legacy/          INPUTS.md, DATA_MANIFEST.md from the web attempt (notes; web parts outdated)
│   └── PHYSICS_NOTES.md equations, parameter values and their status
├── data/                raw data, unchanged (see data/README.md)
│   ├── lab1/            real OSCAR V2, peak readings only
│   └── lab2/            TA idealized simulation (NOT hardware)
├── models/              params, ODE right-hand sides: free MSD, engaged coupling, motor, friction,
│                        accelerometer, RC filter, full model
├── analysis/            data loaders, log decrement, step metrics, FRF (sim + data), pointwise ID, validation
├── tests/               standalone run/verification script per subsystem
├── app/                 GUI (programmatic uifigure classdef OscarTwinApp.m; calls models/ and analysis/ only)
├── report/              figures and write-up material
└── old-web-repo/        clone of the web attempt (reference only, do not build on it)
```

## Conventions

- SI units inside all model code. Data loaders convert (mm → m, etc.) and keep the original units in metadata.
- One parameter function builds the `params` struct, and each value records its source: handout / Lab 1 measured /
  estimated / TA-simulation truth / illustrative / assumed.
- Use the handout's notation (`kc`) for the required coupling. Lab 2 Case C `cm` is an optional, clearly labelled extension.
- MATLAB R2026b is installed locally.
