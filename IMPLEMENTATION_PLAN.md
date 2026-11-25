# IMPLEMENTATION PLAN — MSE 281 OSCAR 7 Digital Twin (MATLAB)

**Version 2, rewritten 2026-11-23.** Due **Mon Dec 7 2026** (confirmed). Replaces the Nov 20 draft.
**Who does what:** Vince builds the program (with Claude). The group does the paper work in `PAPER_WORK_TODO.md` / `TEAM_TODO.md`.
**Sources:** project handout (wins any disagreement), Lab 2 manual, syllabus, Lab 1/2/3 reports, Lab 2 measurement sheet (.docx),
TA simulator HTML, every file in `data/`. Equations are in `docs/PHYSICS_NOTES.md` (verified against the PDFs).

---

## How to use this plan

Work through the phases **in order**. Each step has the same shape:

- **Build:** the file(s) to write and what goes in them
- **Verify:** the test or check that must pass before moving on
- **Rubric:** which mark component it earns (handout §11)

Tags: **[REQ]** = required by the handout. **[EXT]** = optional extension. The handout says extensions may be shown
"only after all required elements work", so never start an [EXT] step while a [REQ] step is unfinished.

A step is **done** only when its Verify passes and the AI log line is written (S0.4).

---

## 0. SESSION HANDOFF — where we left off (read this first)

> **For Claude:** when Vince says "do the next step" (or similar), it means: do the step named under **0.3 NEXT STEP**
> below, following **0.5 Per-step procedure**, then **rewrite this §0** so it points at the step after that.
> Read 0.1–0.4 for context first. Do not redo finished steps. Do not start an [EXT] step while any [REQ] step is unfinished.

**Last updated:** Wed Nov 25 2026, late (local session on Vince's Mac, stopped because Vince had to turn the computer off).
**Branch: `main`.** Commit and push every step directly to `main`; no feature branches or PRs unless Vince asks.
**Start of every session:** `git pull`, read this §0 (0.1–0.4), **0.7** (how to work on the Mac) and **0.8** (subagent playbook).
**MATLAB runs locally:** `/Applications/MATLAB_R2026b.app/bin/matlab -batch "startup_oscar; run_all_tests"` from the repo root
(the MATLAB MCP tool reports "no valid MATLAB environments"; batch mode is the way). **`uifigure` works in batch mode** when built
with `'Visible','off'`, and `exportapp(fig, file.png)` takes a screenshot Claude can view with Read — so GUI tabs can be built,
tested and looked at headlessly. Vince still opens the app once per milestone to see the animation and click around.

### 0.1 Status by step

| Step | Status | Where to check |
|---|---|---|
| Phase 0 (S0.1–S0.5), Phase 1 (S1.1–S1.4) | **done**, MATLAB-verified (Nov 23) | `docs/AI_LOG.md`, `tests/test_params/inputs/simulate/loaders.m` |
| Phase 2 / CP1 (S2.1–S2.9 [REQ]) | **done**, MATLAB-verified (Nov 23) | `tests/demo_cp1.m`, `report/figures/cp1_*.png`, `report/tables/*.csv` |
| S2.7 [EXT] mixed-damping split | **deferred** (REQ-first rule) | DESIGN_LOG S2.7 ruling |
| Phase 3 / CP2 (S3.1–S3.10, incl. S3.2 [EXT]) | **done**, MATLAB-verified Nov 25; cp2 figures committed (`cb23643`) | `tests/demo_cp2.m` parts 1–7, `report/figures/cp2_*.png`, `report/tables/cp2_*.csv` |
| S5.1 friction (eqviscous, coulomb_stick, coulomb_tanh) | **done**, MATLAB-verified Nov 25 | `tests/test_friction.m` (14), `models/friction_events.m` |
| S4.1–S4.5 FRF theory/sim/sine fit, poles_zeros, pointwise_id | **done**, MATLAB-verified Nov 25 | `tests/test_frf.m`, `test_poles_zeros.m`, `test_pointwise.m` |
| S4.7 `order_hypothesis` | **done**, MATLAB-verified Nov 25 (178/178) | `analysis/order_hypothesis.m`, `tests/test_order_hypothesis.m` (11) |
| S4.6 + S4.8 + S4.10 `demo_cp3` (parts 1–2 + closing summary) | **done**, MATLAB-verified Nov 25 (182/182); figures eye-checked by Vince Nov 25 | `tests/demo_cp3.m`; new `analysis/lab2_xym_points.m` + `tests/test_lab2_xym_points.m` (4); `report/figures/cp3_*.png` (5), `report/tables/cp3_*.csv` (3) |
| S4.9 [EXT] LS identification | todo, only after all [REQ] (REQ-first rule) | plan §9 |
| S5.2 friction study `demo_cp4` part 1 | **done**, MATLAB-verified Nov 25 (182/182) (Sonnet subagent, reviewed); figures viewed by Claude; **Vince eye check pending** | `tests/demo_cp4.m` part 1, `report/figures/cp4_friction_*.png` (4), `report/tables/cp4_friction_peaks.csv` |
| S5.3–S5.6 sensor, RC, full-twin and reading-only tests | **done**, MATLAB-verified Nov 25 (195/195) (Haiku + Sonnet subagents, reviewed; 3 mutation checks caught) | `tests/test_sensors.m` (7), `tests/test_full_model.m` (6) |
| S5.7 + S5.8 sensor/filter study, `demo_cp4` finished | **done**, MATLAB-verified Nov 25 (195/195) (Sonnet subagent, reviewed); figures viewed by Claude; **Vince eye check pending** | `tests/demo_cp4.m` part 2 + summary, `report/figures/cp4_sensor_*.png` (3), `report/tables/cp4_sensor_tradeoff.csv` |
| **Phase 5 / CP4 models + studies** | **complete** (S5.1–S5.8) | |
| S6.1–S6.3 GUI core (`OscarTwinApp` + Digital Twin tab + `draw_oscar`) | **done**, MATLAB-verified Nov 25 (`test_app_core` 7/7, headless); committed `cc56997`; **Vince has not opened it yet** | `app/OscarTwinApp.m`, `app/draw_oscar.m`, `tests/test_app_core.m` |
| S6.4–S6.8 tabs 2–6 | **drafted by 5 parallel subagents, stopped mid-work, UNREVIEWED**, parked in `wip/gui_tabs/` (not on the path) | `wip/gui_tabs/README.md` (state of each draft) |
| S6.9 → S8 | todo | §0.3 below; plan §11 onward |

Schedule check: Phases 4 and 5 (planned Nov 26–29) were finished on Wed Nov 25, so we are ~4 days ahead; the GUI (planned Nov 30) can start now.

### 0.2 Waiting on Vince

1. **Open the app once** (MATLAB desktop): `cd '~/Projects/OSCAR Digital Twin'; startup_oscar; app = OscarTwinApp;`
   Try: Damping demos → "Underdamped" (cart animates, readouts change, trace on the right); Preset `ta_engaged_required`, Motor/cable
   = Engaged, Input "Step ym", Run (cart steps toward 5 mm and rings); Subsystem "Full twin", Run (â and vf readouts fill in).
   Tabs 2–6 show a placeholder line ("This tab is built in plan step S6.x") — expected until the drafts in `wip/gui_tabs/` are reviewed.
   Report anything that looks wrong (layout, animation speed, a control that errors).
2. **Eye check the seven cp4 figures** (still pending): `report/figures/cp4_friction_*.png` (4) and `cp4_sensor_*.png` (3); what each
   should show is listed in the previous §0.2 text kept in git history (`git show 3dc493e:IMPLEMENTATION_PLAN.md`, §0.2) and in short:
   friction decay straight (Coulomb) vs curved (viscous); phase-plane Coulomb ends stuck at the ±10 mm band; apparent ζ flat for viscous,
   rising for Coulomb; Lab 1 overlay verdict "not reliably identifiable: too few peaks"; sensor time plots ring only for ζa = 0.02;
   reading-only cart traces identical; FRF markers on the lines.
3. `run_all_tests` expected **202/202** (25 test files: 195 + `test_app_core` 7). **Not yet confirmed in one full run:** the last full run was
   still going when the session stopped (it was slower than usual, > 8 min). First thing next session: run it and note the time; if it is
   very slow, check for orphaned MATLAB batch processes (`pgrep -fl MATLAB`). The `wip/` drafts are not counted.

### 0.3 NEXT STEP: review and land GUI tabs 2–6 from `wip/gui_tabs/` (S6.4–S6.8), then S6.9 smoke test [REQ]

State: five subagents were drafting the tab plug-ins in parallel and were **stopped mid-work** (see `wip/gui_tabs/README.md` for each
draft's last state). The core app defines the plug-in contract (header of `app/OscarTwinApp.m`):
`api = tab_<name>(app, parentTab)` builds into the uitab and returns a struct with `api.update` (no-arg function handle), called by
`app.refreshTabs()` after every Run / Reset / Hold / addData. A missing or crashing plug-in shows a placeholder (the app still opens).
Public app state: `app.p, app.in, app.res, app.opts, app.subsystem, app.held, app.data, app.presetName, app.lastError`;
methods `run, stop, reset, holdCurrent, clearHeld, addData(ds), setStatus(msg), refreshTabs, buildParams`.
**Dataset contract** (`app.data{i}`, made by the Data tab, read by the Time tab and by the Digital Twin's "Imported array" input):
`name, label (source_label), t_s, x_m, input (SI), input_signal ('ym'|'F'|'u'|'xdd'|'va'|''), units (original), file, io, config,
rows, notes, kind ('timeseries'|'peaks'|'frf_summary')`.

Order (each one: move in, test, review, screenshot, commit — **one commit per tab**, never all at once):
1. **s-Plane** (`tab_splane`, Haiku draft, simplest) → 2. **System Identification** (`tab_ident`, reported 10/10 passing) →
3. **Frequency Response** (`tab_frf`; S6.5 verify: click at ωn on the normalized prototype gives φ = −90°, ζ = 1/(2M)) →
4. **Experimental Data** (`tab_data`; must produce the dataset contract; exports must never write into `data/`) →
5. **Time Response** (`tab_time`; was failing one test; depends on the Data tab's datasets).
For each: `git mv wip/gui_tabs/tab_X.m app/ && git mv wip/gui_tabs/test_tab_X.m tests/`, run its test, then review per §0.8
"Reviewing subagent output". If a draft is broken beyond a quick fix, re-dispatch it with the brief template in §0.8 (the drafts
can be given to the new subagent as a starting point). The two independent ones (s-Plane, Ident, FRF) can be fixed by parallel
subagents; Data and Time touch the same contract, so do Data before Time.
6. **S6.9** `tests/smoke_app.m` → actually make it a `tests/test_app_smoke.m` (headless works): build hidden, run every subsystem ×
   input, select an FRF point, load every dataset, export to a temp folder, close; assert GUI numbers equal the demo scripts' numbers
   (e.g. TA X/F pointwise 8.944 / 0.2236; Case C poles −1 ± 8.888j; engaged step x(end) 5.000 mm).
7. **S6.10** manual click-through with Vince (10 min checklist in plan §11.3), ticked in `docs/REQUIREMENTS_TRACE.md`.
Also still open in the core: AI_LOG rows for `app/OscarTwinApp.m`, `app/draw_oscar.m`, `tests/test_app_core.m` are written (see AI_LOG);
DESIGN_LOG ruling "numeric fields with Limits instead of slider+field pairs" is recorded.
**Verify:** `run_all_tests` all green after every tab; `exportapp` screenshot of each tab viewed; Vince opens the app at the end of S6.8.

### 0.4 After the GUI

Phase 7 validation (plan §12: S7.1 `analysis/validation_table.m` = the handout §9 parameter table with "not reliably identifiable"
cells; S7.2 adjust on one dataset / evaluate on another; S7.3 ≥ 2 discrepancies explained; S7.4 final figures/tables; S7.5 cross-check),
then Phase 8 (S8.1 hand-vs-program check, S8.2 group report with Vince's figures, S8.2b short validation report, S8.3 demo script,
S8.4 submission Mon Dec 7). The Ident tab's §9 table and the Data tab's "§9 CSV" export switch on once S7.1 exists.
Schedule: GUI was planned Nov 30 – Dec 2; we are ~4 days ahead. S4.9 / S2.7 [EXT] only after all [REQ] work.

### 0.5 Per-step procedure (what every step must leave behind)

1. Test first (`tests/test_*.m`, `functiontests` style); watch it fail; write the function; make it pass.
2. A mutation check where cheap (change a coefficient by 1e-4 and confirm tests fail; restore it).
3. Every new `.m` in models/analysis uses the §4.5 header template (states, inputs, outputs, units, source).
4. `docs/AI_LOG.md`: one row per file (date · file · what AI generated · how it was checked · blank human-check column).
   If verified without MATLAB, write **"Still to do: run in MATLAB"**.
5. `docs/DESIGN_LOG.md`: any deviation from the plan as "**Sx.y — Ruling:** … — cost if wrong: …".
6. Update `docs/REQUIREMENTS_TRACE.md` status and tick/annotate `TODO.md`.
7. Commit as `Sx.y: <summary>` and push to `main` (commit first, then `git pull --rebase`, then `git push`).
8. **Rewrite this §0**: move the step to its new status in 0.1, set 0.3 to the next step with the same level of detail,
   update 0.2 with anything Vince must run on the Mac.

### 0.6 Verifying without MATLAB (cloud sessions only; not needed on the Mac)

Cloud containers have no MATLAB. What worked on Nov 24:
- `apt-get install -y --no-install-recommends octave` (Octave 8.4, a few minutes). Python + numpy/matplotlib for preview plots.
- Throwaway shims **in the session scratchpad, never committed** (they are not project code): (a) `ode45.m` that wraps a renamed
  copy of Octave's `ode45` (`oct_ode45.m`, copy `/usr/share/octave/8.4.0/m/ode/private/` next to it) and returns a MATLAB-style
  `sol` with `stats.nsteps`; (b) `deval.m` that re-integrates to the requested times; (c) a tiny runner that executes each
  `test*` local function with a test-case object implementing `verifyEqual/LessThan/True/Error/...`; (d) `griddedInterpolant` (precompute `spline()`/`ppval` for 'spline' — calling `interp1(...,'spline')` per RHS call
  refits the whole spline and makes a 20 s cart run take > 20 min), no-op stand-ins for
  `theme`, `tiledlayout`, `nexttile`, `subtitle`, `yline`, `exportgraphics` to run demo logic; (e) a stub `identify_oscar7` (or an `oscar_params` wrapper) with
  hand-typed OSCAR 7 values (m 1.3733 kg, k0 970.2 N/m, c0 = 2·0.173·√(m·k0) ≈ 12.63 N·s/m, kc = k0) because Octave has no
  `readtable`, so `identify_oscar7`/Lab 1/Lab 2 loaders cannot run there.
- Octave results are evidence, not proof: every step checked this way stays "needs a MATLAB run" until Vince runs it.

### 0.7 Working locally on Vince's Mac (from Nov 26) + lessons from Nov 23–25

**Environment.** Repo at `~/Projects/OSCAR Digital Twin` (path has a space: quote it). GitHub `maisinxyz/MSE-281-OSCAR-Project`, branch `main`.
MATLAB R2026b is installed; Claude can run it headless with `matlab -batch "startup_oscar; <command>"` from the repo root
(slow to start, ~20–40 s; figures are written with `Visible off` + `exportgraphics`, so batch mode works). Claude can view the
PNGs it writes with its Read tool, but **Vince still does the final eye check** of every new figure.
**Do not** move the repo into iCloud-synced folders (`~/Documents`, `~/Desktop` with iCloud Drive): iCloud created `… 2` duplicates
inside `.git` and broke git on Nov 25. **Never commit** `mse 281 lab info/` (student numbers; git-ignored) and never modify `data/`.

**How the work was done Nov 23–25 (keep doing this).**
- One plan step at a time, following 0.5. Test first; mutation check; header template; AI_LOG + DESIGN_LOG; commit `Sx.y: …`.
- Vince asked (Nov 25) to use **subagents** to speed things up: Sonnet for larger steps, Haiku for small ones. Subagents only write
  the files of their step and **never commit**; the lead session reviews the diff, re-runs the tests, writes AI_LOG (naming the
  model that wrote each file) and DESIGN_LOG rulings, then commits. Do not commit while a subagent is still writing (half-done code
  on `main` breaks `run_all_tests` for Vince).
- Results that only ran in Octave are marked "needs a MATLAB run" until MATLAB passes; with local MATLAB, run it before committing.
- When giving Vince commands: keep **terminal** (git) and **MATLAB** commands in separate blocks (pasting `%` comments into zsh failed).
- Git order that works: commit → `git pull --rebase` → `git push` (pushing before pulling was rejected twice).
- Eye-check feedback so far was about layout (legends covering curves → `headroom`/fixed ylim; long subtitles; colours must
  mean the same model in every panel). Pin colours explicitly when one figure has several panels.

**Where the context lives.** `CLAUDE.md` (rules), this §0 (state + next step), §8–§9 (step specs), `docs/AI_LOG.md` (what AI wrote,
how it was checked, per file), `docs/DESIGN_LOG.md` (every ruling/deviation with "cost if wrong"), `docs/PHYSICS_NOTES.md`,
`data/README.md`, `TODO.md`, `PAPER_WORK_TODO.md`/`TEAM_TODO.md` (group mates' derivations). Key rulings to know: D8 motor τ, K
ASSUMED; D9 OSCAR 7 c0 already contains friction (friction ON only on the TA cart, Fc ASSUMED 0.05 N); kc for OSCAR 7 ASSUMED = k0;
Lab 2 data is the TA simulation, not hardware; X/U is never available (no PWM data).


### 0.8 Subagent playbook (how the Nov 25 session ran; reuse it)

**Roles.** The *lead* session (the one Vince talks to, Opus) owns the plan, the architecture, every review, MATLAB verification,
the logs, `IMPLEMENTATION_PLAN.md` §0 and all git commits. *Subagents* (Agent tool) write files for one well-bounded step:
**Sonnet** for larger pieces (demo scripts, GUI tabs, multi-test files), **Haiku** for small/mechanical ones (one test file,
bookkeeping docs). Vince asked for Sonnet + Haiku subagents (Nov 25).

**When to use one.** A step whose output is one or two new files with a clear contract (a demo part, a test file, a GUI tab
plug-in, doc bookkeeping). Not for: architecture/shared core files (`OscarTwinApp.m`, `oscar_simulate.m`, presets), §0 rewrites,
or anything that needs the conversation's context to judge. Run independent subagents **in parallel** (one message, several Agent
calls, `run_in_background: true`); dependent ones in sequence.

**Brief template** (every brief so far followed this; copy and fill):
1. *Context line:* "MATLAB R2026b project at /Users/vincee_ong/Projects/OSCAR Digital Twin (MSE 281 OSCAR digital twin), plan step Sx.y."
2. *Write scope:* exactly which files it may create/edit; "Do NOT edit any other file (never models/, analysis/, data/, or other
   agents' files — others run in parallel); do not commit or touch git; if something is missing, STOP and report instead of editing
   outside scope." (Parallel agents must never run mutation checks on shared model files: the lead does those afterwards.)
3. *Read first:* `CLAUDE.md` (name the rules that matter: ode45 only via `oscar_simulate`; no equations in app/demo; `source_label`
   on every plot; rule 7 "not reliably identifiable"; rule 8 never mix X/F, X/Ym, X/U), the plan section, the style template file
   (`tests/demo_cp3.m`, `tests/test_frf.m`, `tests/test_app_core.m`), and the exact analysis functions to call.
4. *Spec:* numbered items with the expected numbers where known (lets the lead check quickly).
5. *Verify commands:* `cd "<repo>" && /Applications/MATLAB_R2026b.app/bin/matlab -batch "startup_oscar; r = runtests('tests/test_X.m'); disp(table(r))"`,
   then `r = run_all_tests; fprintf('PASS %d / %d\n', nnz([r.Passed]), numel(r))`; figures/screenshots to the session scratchpad
   (`exportgraphics` for figures, `exportapp(app.UIFigure, file)` for the GUI, built with `OscarTwinApp('Visible','off')`), and
   "view every PNG with Read and fix layout (legends over data, clipped labels)".
6. *Reply format:* files written; key printed numbers; what each figure shows; rulings each with "cost if wrong"; what was not done.

**Reviewing subagent output (lead, every time).**
- `git status` / `git diff`: only the allowed files changed; revert byte-only PNG re-renders (`git checkout -- report/figures/x.png`).
- Read the code for rule violations (grep `ode45`, `log(`, `sqrt(` in demos/app; source labels; units in labels; I/O pairs named).
- Hand-check 1–2 key numbers (e.g. RC lag = atan(ωRC)/ω, Coulomb drop 4Fc/k).
- View every new figure/screenshot yourself; fix small layout issues directly (e.g. legend into `DisplayName`, tighter `ylim`).
- **Mutation checks** (lead only, after parallel agents are done): break the model briefly (e.g. ζa ×1.01, RC τ ×1.01, sensor fed
  back into the cart), confirm the new tests fail, restore with `git checkout -- models/...`, confirm `git status models/` is clean.
- Run `run_all_tests` in MATLAB batch yourself before committing.
- Log: `docs/AI_LOG.md` row per file (date · file · what AI generated, naming the model · how checked · blank human column);
  `docs/DESIGN_LOG.md` for every ruling the subagent reported ("Sx.y — Rulings (<model> subagent, reviewed): … — cost if wrong: …");
  `docs/REQUIREMENTS_TRACE.md`, `TODO.md`. Bookkeeping across these four files can itself go to a Haiku subagent (it did on Nov 25),
  but the lead writes §0.
- Commit `Sx.y: <summary>` with the attribution line, `git pull --rebase`, `git push`. Never commit while a subagent is still writing.

**Stopping mid-work** (as on Nov 25): `TaskStop` each agent, `pkill -f "MATLAB_R2026b.app.*-batch"` for orphaned batch MATLABs,
move unreviewed files somewhere neither the path nor `run_all_tests` sees (`wip/`), commit them there with a README describing each
draft's last state, and rewrite §0 so the next session can resume.

**Lessons so far.** Subagents reliably follow a numbered spec with target numbers; they over-reach on scope unless the write scope is
explicit (one marked the s-plane trace row done unasked: harmless, but check); BSD `sed` on macOS trips them (prefer Python or Edit);
parallel MATLAB batch runs work but each takes ~30 s to start; a Haiku agent finished a 7-test file in ~6 min, Sonnet a demo part in ~5–10 min.
---

## Contents

0. **Session handoff — where we left off / next step**
1. What we're building and how it's marked
2. Decisions (all settled)
3. Ground rules
4. Architecture (folders, contracts, state vectors, labels)
5. Phase 0 — Setup
6. Phase 1 — Shared infrastructure (params, inputs, simulator, loaders)
7. Phase 2 — Checkpoint 1: unpowered OSCAR, free response
8. Phase 3 — Checkpoint 2: engaged motor/cable, step, motor module, friction in the step
9. Phase 4 — Checkpoint 3: FRF, order, pointwise identification, Lab 2 comparison
10. Phase 5 — Checkpoint 4: friction, accelerometer, RC filter, full twin
11. Phase 6 — The GUI (programmatic uifigure app)
12. Phase 7 — Validation, figures, tables
13. Phase 8 — Report, demo, submission
14. Rubric checklist (every mark → step)
15. Schedule Nov 23 – Dec 7 and cut order
16. Still open (questions for you / the TA)
17. Fill-in register (blanks for values the group brings back)

---

## 1. What we're building and how it's marked

A MATLAB digital twin of **OSCAR 7**: readable `.m` functions that integrate the state equations with `ode45`, identify ωn and ζ by
several methods, add friction, a virtual accelerometer and an RC filter, wrap everything in a GUI, and compare honestly with our
Lab 1 (real OSCAR 7 peaks) and Lab 2 (TA idealized simulation) data.

> PHYSICAL SYSTEM → MODEL → SOLUTION → RESPONSE → IDENTIFICATION → VALIDATION

Success (handout §12): *"an understandable, physically grounded, experimentally evaluated digital twin — not the most visually
complex interface or the closest numerical fit obtained without justification."*

| Rubric component (handout §11) | Marks | Where in this plan |
|---|---|---|
| Physical modelling and numerical solution | 20 | Phases 1–3, 5 |
| Lab 1/2 data and time-domain identification | 20 | Phases 2–3, 7 |
| FRF, likely order and parameter identification | **25** | Phase 4 |
| Friction, accelerometer and RC filter | 15 | Phases 3 (S3.9), 5 |
| MATLAB digital twin interface | 10 | Phase 6 |
| Validation, technical report and demonstration | 10 | Phases 7–8 |

**Five deliverables (handout §10):** (1) mathematical report, (2) MATLAB code and interface, (3) experimental record,
(4) short validation report, (5) live demo.

---

## 2. Decisions (all settled)

| # | Decision | Source |
|---|---|---|
| D1 | MATLAB only, `ode45`. No Simulink (handout §2 allows "ode45 … or equivalent Simulink"). | You, handout §2 |
| D2 | OSCAR ID = **7**. | You |
| D3 | Lab 2 data = the TA idealized simulator. The simulator's own note: *"Replace PWM-to-displacement results with the selected physical input."* So the §9 row "Lab 2: PWM-to-displacement FRF" becomes **"Lab 2 (TA sim): X/Yₘ FRF"**, and X/U is reported as **not available (no PWM data)**. | You, TA simulator |
| D4 | No Lab 1 time series exists. The Lab 1 overlay is the simulated x(t) with the measured peak points on it. | You |
| D5 | Per-disk mass is irrelevant. Use the recorded load masses; identify the cart's own mass m_extra from the 1/ωn² fit. | You |
| D6 | **D2 peaks = Fig 9 trace values** 38.58 / 22.95 / 14.336 mm, rest 7.6 mm. The CSV row (50.00/36.32) is kept only as a flagged alternative. | You, Nov 23 |
| D7 | **GUI = programmatic `uifigure` app** in a classdef `.m` file (handout §8.4 allows "App Designer or programmatic GUI"). | You, Nov 23 |
| D8 | **Motor τ = 0.05 s, K = 50 rad/s per unit command**, labelled ASSUMED, adjustable by slider. | You, Nov 23 |
| D9 | **Friction is not double-counted.** OSCAR has no damper, so Lab 1's equivalent c is friction. Presets either use c0 = equivalent viscous with friction OFF, or c0 = viscous part with friction ON = dry part (S2.7, S5.1). | Review, Nov 23 |
| D10 | The TA **X/F force sweep** from the Lab 2 measurement sheet is added as a dataset (summary only). It is the one dataset where the pointwise formulas are valid. | Review, Nov 23 |
| D11 | Due **Mon Dec 7** (confirmed; the syllabus's "Nov 27, confirm on Canvas" is superseded). | You, Nov 23 |

---

## 3. Ground rules (each one protects marks)

1. **Integrate with ode45.** Never use `step`, `impulse`, `lsim`, `initial` as the result. Analytic or Control Toolbox answers appear only as labelled **CROSS-CHECK** plots.
2. **One subsystem = one readable, commented function.** Header documents states, inputs, outputs, units (template in §4.5).
3. **Each subsystem runs on its own** (demo script + test) before the GUI uses it.
4. **The GUI contains no physics.** It collects parameters, calls functions and plots.
5. **Never invent results.** When a method doesn't apply, the output is `"not reliably identifiable: <reason>"`.
6. **X/F, X/Yₘ and X/U are different.** The input is named in every variable, title, axis label and table row. Never overlay them on one axis as if they shared units.
7. **Label every curve with its source** (§4.6).
8. **Appendix A numbers are illustrative** and only appear as a preset labelled ILLUSTRATIVE.
9. **Never modify `data/`.** New files (transcriptions) are added with provenance, never edits.
10. **AI log** (syllabus §11, handout §12): one line per generated file in `docs/AI_LOG.md`.

---

## 4. Architecture

### 4.1 Folders

```
OSCAR Digital Twin/
├── startup_oscar.m          adds models/ analysis/ app/ tests/ to the path
├── run_all_tests.m          runs every test, prints a pass/fail summary
├── models/                  physics only: params and ODE right-hand sides (no plotting, no file I/O)
├── analysis/                simulation driver, inputs, loaders, identification, FRF, validation
├── app/                     OscarTwinApp.m + plotting/drawing helpers (no physics)
├── tests/                   matlab.unittest test classes + demo_cp1..cp4 scripts + smoke_app.m
├── report/figures/          PNGs generated by report/make_figures.m
├── report/tables/           CSVs generated by report/make_tables.m
├── report/paper/            the group's scanned/typed derivations
├── data/                    raw data, read-only
└── docs/                    handout, physics notes, AI_LOG.md, DESIGN_LOG.md, REQUIREMENTS_TRACE.md
```

### 4.2 Function contract (the only interface between math and GUI)

| File | Purpose | Signature |
|---|---|---|
| `models/oscar_params.m` | Named preset → params struct (value, units, source per field) | `p = oscar_params(name)` and `p = oscar_params(name, 'm', 1.5, ...)` |
| `models/free_msd_rhs.m` | CP1 free MSD | `dx = free_msd_rhs(t, x, p)` |
| `models/engaged_rhs.m` | CP2 compliant coupling (kc; cm if extension on) | `dx = engaged_rhs(t, x, p, in)` |
| `models/force_msd_rhs.m` | Case A direct force (TA Part A, X/F sweep) | `dx = force_msd_rhs(t, x, p, in)` |
| `models/motor_rhs.m` | DC motor [ω; θ] | `dx = motor_rhs(t, x, p, in)` |
| `models/friction_force.m` | Equivalent viscous / Coulomb (sign with stick, or tanh) | `[F, c_eq] = friction_force(v, p, sgn)` |
| `models/friction_events.m` | ode45 `Events` for `coulomb_stick`: fires when ẋ = 0 | `[val, term, dir] = friction_events(t, X, p, in)` |
| `analysis/identify_oscar7.m` | Runs the Lab 1 identification once (cached) and returns m_extra, k_small, k0, c0, Fc for the OSCAR 7 presets | `id7 = identify_oscar7()` |
| `models/accel_rhs.m` | Accelerometer [z; ż] driven by ẍ | `dz = accel_rhs(z, xdd, p)` |
| `models/rc_rhs.m` | RC filter vf driven by va | `dvf = rc_rhs(vf, va, p)` |
| `models/cart_accel.m` | ẍ of the cart for any configuration (shared by all cart RHSs) | `xdd = cart_accel(t, x, xd, p, in)` |
| `models/full_rhs.m` | Cart + accelerometer + RC, 5 states | `dX = full_rhs(t, X, p, in)` |
| `analysis/make_input.m` | Input struct: free / step / sine / motor-crank / array | `in = make_input(kind, ...)` |
| `analysis/oscar_simulate.m` | **The single entry point.** Picks RHS, splits at discontinuities, runs ode45, returns result | `res = oscar_simulate(p, in, tspan, opts)` |
| `analysis/motor_to_ym.m` | Runs the motor model, returns a prescribed yₘ(t) through the crank | `[in_ym, mres] = motor_to_ym(p, u_in, tspan)` |
| `analysis/unit_conv.m` | **The one place units are converted** (mm↔m, deg↔rad, Hz↔rad/s) | `y = unit_conv(x, 'mm', 'm')` |
| `analysis/source_label.m` | The standard source strings (§4.6) | `s = source_label('TA_SIM')` |
| `analysis/load_lab1_peaks.m` | Lab 1 CSV → struct with raw + corrected peaks, flags, D2 Fig 9 values | `L1 = load_lab1_peaks()` |
| `analysis/load_lab2_sim.m` | TA raw CSV → struct (t, input, x, ẋ, ẍ, params, provenance) | `L2 = load_lab2_sim(file)` |
| `analysis/load_lab2_summary.m` | TA X/Yₘ sweep summary (skips duplicate header) and X/F transcription | `S = load_lab2_summary(which)` |
| `analysis/load_any_csv.m` | Generic user import with column/unit mapping | `D = load_any_csv(file, map)` |
| `analysis/find_peaks_simple.m` | Peak picking on a simulated trace (no toolbox needed) | `[tp, xp] = find_peaks_simple(t, x)` |
| `analysis/log_decrement.m` | ωd, δ, ζ, ωn, k, c + validity | `id = log_decrement(tp, xp, m)` |
| `analysis/fit_k_mextra.m` | 1/ωn² vs load → k, m_extra, with uncertainty band | `fk = fit_k_mextra(L1)` |
| `analysis/fit_mixed_damping.m` | [EXT] viscous + Coulomb split from peak pairs | `md = fit_mixed_damping(pairs, k0, m)` |
| `analysis/step_metrics.m` | PO, Td, ζ1, ωn1, rise, settling, or "not applicable" | `sm = step_metrics(t, x, t_step, opts)` |
| `analysis/frf_theory.m` | H(jω) for a named I/O pair + DC gain + units | `F = frf_theory(p, w, ioType)` |
| `analysis/frf_by_simulation.m` | ode45 sine runs → gain/phase (independent of the TF) | `F = frf_by_simulation(p, ioType, f_list)` |
| `analysis/frf_from_timeseries.m` | Least-squares sine/cosine fit of input and output | `[G, phi_deg, fit] = frf_from_timeseries(t, u, y, f)` |
| `analysis/pointwise_id.m` | a, b → ωn, ζ with normalization, 1−a guard and validity note | `pid = pointwise_id(w, H, H0, ioType)` |
| `analysis/poles_zeros.m` | Poles/zeros of the selected linear subsystem from its polynomials (`roots`) | `pz = poles_zeros(p, subsystem)` |
| `analysis/order_hypothesis.m` | Slope + phase trend + poles → hypothesis, evidence, limitations | `h = order_hypothesis(w, H, pz)` |
| `analysis/ls_fit_caseC.m` | [EXT] Linear LS for k1, c1, km, cm from the sweep | `fit = ls_fit_caseC(w, H, m)` |
| `analysis/compare_model_data.m` | Residuals/RMSE between a simulation and a dataset | `cmp = compare_model_data(res, D)` |
| `analysis/validation_table.m` | Builds the §9 table | `T = validation_table(results)` |
| `analysis/export_results.m` | CSV with provenance header + params JSON + PNG | `export_results(folder, res, p, fig)` |
| `app/OscarTwinApp.m` | The GUI | `app = OscarTwinApp();` |
| `app/draw_oscar.m` | 2-D drawing, update-in-place | `h = draw_oscar(ax, x, ym, engaged, h, scale)` |
| `app/plot_*.m` | `plot_time`, `plot_accel`, `plot_frf`, `plot_splane` (plotting only) | — |

Naming rule: these names are final. `TODO.md` uses some older names; this table wins.

### 4.3 State vectors (memorise for the demo)

| Subsystem | States | Equations |
|---|---|---|
| Free MSD | x1 = x, x2 = ẋ | ẋ1 = x2; ẋ2 = −(c0·x2 + k0·x1 + F_fric)/m |
| Engaged (required) | x1 = x, x2 = ẋ | ẋ2 = (kc·yₘ(t) − c0·x2 − (k0+kc)·x1 − F_fric)/m |
| Engaged, Case C [EXT] | x1 = x, x2 = ẋ | ẋ2 = (km·yₘ + cm·ẏₘ − (c0+cm)·x2 − (k0+km)·x1 − F_fric)/m |
| Direct force (Case A) | x1 = x, x2 = ẋ | ẋ2 = (F(t) − c·x2 − k·x1)/m |
| Motor | x1 = ω, x2 = θ | ω̇ = (K·u(t) − ω)/τ; θ̇ = ω |
| Accelerometer | z1 = z, z2 = ż | ż2 = −ẍ − 2ζa·ωa·z2 − ωa²·z1; output â = −ωa²·z1 |
| RC filter | vf | v̇f = (va − vf)/(RC), va = g_s·â (+ optional disturbance tone) |
| **Full twin** | X = [x, ẋ, z, ż, vf] | ẍ computed **inside** the RHS by `cart_accel` and fed to the accelerometer (no numerical differentiation). Sensor states never feed back into ẍ. |

### 4.4 Structs

- **`p`** (params): `p.m, p.k0, p.c0, p.kc, p.cm, p.caseC` (logical), `p.engaged` (logical),
  `p.fric.on, p.fric.model ('eqviscous'|'coulomb_stick'|'coulomb_tanh'), p.fric.Fc, p.fric.Xref, p.fric.eps`,
  `p.acc.wa, p.acc.za, p.rc.R, p.rc.C, p.sens.g, p.sens.dist_amp, p.sens.dist_f`,
  `p.mot.tau, p.mot.K, p.mot.A`, plus `p.src.<field>` = source string and `p.units.<field>`, and `p.label` (banner source).
- **`in`** (input): `in.kind`, `in.ym(t), in.dym(t)` or `in.F(t)` or `in.u(t)`, `in.t_breaks` (discontinuity times), `in.desc`.
- **`res`** (result): `res.t` (uniform grid), `res.X`, `res.x, res.xd, res.xdd, res.ahat, res.vf`, `res.ym`, `res.nsteps`,
  `res.p, res.in`, `res.label`, `res.solver = 'ode45'`, `res.opts`.

### 4.5 Function header template (every `.m` in models/ and analysis/)

```matlab
function dx = free_msd_rhs(t, x, p)
%FREE_MSD_RHS  Checkpoint 1: disengaged OSCAR, m*xdd + c0*xd + k0*x = 0 (+ friction).
%   States:  x(1) = cart displacement x  [m]   (positive right, from static equilibrium)
%            x(2) = cart velocity xdot   [m/s]
%   Inputs:  t [s] (unused, autonomous), p = params struct from oscar_params
%   Output:  dx = [xdot; xddot]  [m/s; m/s^2]
%   Source:  handout §5; PHYSICS_NOTES §1.
```

### 4.6 Source labels (exact strings, from `source_label.m`)

`REAL OSCAR 7 (Lab 1 peaks)` · `TA SIMULATION (not hardware)` · `MODEL` · `MODEL (assumed parameters)` · `CROSS-CHECK (analytic)` · `ILLUSTRATIVE (Appendix A)`.

### 4.7 Numerical settings (inside `oscar_simulate`)

- `odeset('RelTol',1e-8,'AbsTol',1e-10)` default; editable under "Advanced".
- **Split at every time in `in.t_breaks`** (step onsets). Integrate each segment separately and restart from the last state.
- Case C ideal yₘ step with cm ≠ 0: at the restart set ẋ(0+) = ẋ(0−) + cm·Y0/m (manual §6.2). Documented in the header.
- Sine inputs: `MaxStep ≤ 1/(20 f)`. `coulomb_tanh`: `MaxStep ≤ ε/(10·v_typ)` so tanh is resolved.
- `coulomb_stick`: integrate with `sol = ode45(..., odeset('Events', @friction_events))` in a loop. At each event (ẋ = 0):
  if |spring + coupling + applied force| ≤ Fc the cart is **stuck** (hold x constant; for a free response stop; for a forced input
  advance until the applied force exceeds Fc, found with an event on the force), else flip the friction sign and restart.
  Segments are stitched before `deval`-style resampling onto the uniform grid.
- Output on a uniform grid via `deval` (fixed dt, default 1 ms) so plots, animation and data comparison line up.
- Record `res.nsteps`. The accelerometer (ωa = 800 rad/s) makes ode45 take far more steps than the cart alone: a demo talking point (stiffness).

---

## 5. Phase 0 — Setup (Mon Nov 23)

**S0.1 Folders and path.** Create the folders in §4.1. Write `startup_oscar.m` (addpath of models, analysis, app, tests).
*Verify:* `startup_oscar; which oscar_params` finds the file after S1.1.

**S0.2 MATLAB runner.** Restart Claude Code so the MATLAB MCP server (now at `~/Documents/MATLAB/matlab-mcp-server`) connects.
Fallback that always works: `/Applications/MATLAB_R2026b.app/bin/matlab -batch "startup_oscar; run_all_tests"`.
*Verify:* `ver` prints R2026b; note which toolboxes exist (Control System Toolbox is only for the optional CROSS-CHECK; nothing else may depend on a toolbox).

**S0.3 Test runner.** `run_all_tests.m`: `results = runtests('tests'); table(results)`; exits non-zero on failure under `-batch`.

**S0.4 Logs.** Create `docs/AI_LOG.md` (date · file · what AI generated · what a human checked), `docs/DESIGN_LOG.md`
(dated decisions D1–D11), `docs/REQUIREMENTS_TRACE.md` (copy of §14 with a status column). *Rubric:* report/AI disclosure.

**S0.5 Privacy.** `mse 281 lab info/` holds student numbers: never commit or upload it (the old web repo was public).

---

## 6. Phase 1 — Shared infrastructure (Mon Nov 23 – Tue Nov 24)

**S1.1 `oscar_params.m` [REQ].** Presets (every value carries `src` and `units`):

| Preset | m (kg) | k0 (N/m) | c0 (N·s/m) | kc / km | cm | Source label |
|---|---|---|---|---|---|---|
| `oscar7_1200g_medium` (**default**) | 1.2 + m_extra (≈1.374) | from fit (≈948) | equivalent viscous from corrected ζ (B2) | kc: slider, ASSUMED (default = k0), "not identifiable" | 0 | REAL OSCAR 7 (Lab 1) / assumed kc |
| `oscar7_1200g_medium_dry` [EXT] | same | same | viscous part from S2.7 | same | 0 | friction ON, Fc from S2.7 |
| `oscar7_600g_small`, `_800g_small`, `_1200g_small` | load + m_extra | k_small (≈419) | from corrected ζ | – | – | REAL OSCAR 7 (Lab 1) |
| `demo_underdamped` / `_critical` / `_overdamped` | as default | as default | c for ζ = 0.2 / 1 / 2 (≈14.4 / 72.2 / 144.4) | – | – | MODEL |
| `ta_partA_c4`, `ta_partA_c20` | 1 | 80 (40+40) | 4 / 20 | – | – | TA SIMULATION |
| `ta_engaged_required` | 1 | 40 | 0.8 | kc = 40 | 0 | TA SIMULATION (required model) |
| `ta_caseC` [EXT] | 1 | 40 | 0.8 | km = 40 | 1.2 | TA SIMULATION |
| `illustrative_appendixA` | 1 | 400 | 8 | 800 | 0 | ILLUSTRATIVE (Appendix A) |

Defaults also include: `acc.wa = 800 rad/s, acc.za = 0.02` (illustrative sensor values, labelled), `rc.R = 10 kΩ, rc.C = 1 µF`,
`sens.g = 1 V per m/s²`, `mot.tau = 0.05 s, mot.K = 50 rad/s, mot.A = 10 mm` (ASSUMED), `fric.on = false`.
OSCAR 7 values are **computed** by `identify_oscar7` (which calls `fit_k_mextra`, `log_decrement`, `fit_mixed_damping`), not typed in,
so they always match the data. Build order: in S1.1 write the TA, demo and illustrative presets; the OSCAR 7 presets are switched on in
**S2.9** once the identification functions exist (until then they error with "run Phase 2 first"). If a value from the fill-in register (§17)
is provided (e.g. the weighed cart mass), `identify_oscar7` uses it and records the source as "measured".
*Verify:* `tests/test_params.m` — every numeric field has a non-empty `src` and `units`; overrides work; unknown preset errors clearly.

**S1.2 `make_input.m` [REQ].** Kinds: `'free'` (x0, v0), `'step_ym'` (Y0, t_s), `'step_F'` (F0, t_s), `'sine_ym'` (A, f),
`'sine_F'` (Fa, f), `'motor_crank'` (u(t) step level, t_s → via `motor_to_ym`), `'array'` (t, y from data, interpolated with
`griddedInterpolant`, linear). Every kind fills `t_breaks` and a human-readable `desc` ("yₘ step 10 mm at 1 s").
*Verify:* `test_inputs.m` — values and derivatives at sample times, breaks listed.

**S1.3 `cart_accel.m` + `oscar_simulate.m` [REQ].** `cart_accel` is the only place the cart's force balance is written
(free / engaged / Case C / direct force, plus friction). The `*_rhs` functions call it, so the full twin and the 2-state models can never disagree.
`oscar_simulate` chooses the RHS from `p.engaged`, `in.kind` and `opts.subsystem` (`'cart' | 'motor' | 'accel_only' | 'rc_only' | 'full'`), applies §4.7 and fills `res`.
*Verify:* runs without error for each subsystem (full tests come in each phase).

**S1.4 Loaders [REQ].**
- `load_lab1_peaks`: skip `#` lines; keep raw x1, x2, t1, t2, rest; compute corrected peaks (x − rest); flags `clipped` (x1 = 41.08),
  `rest_approx`; **D2 = Fig 9 values** (3 peaks: 38.58 @ ≈12.47 s, 22.95 @ ≈12.71 s, 14.336 @ 12.9568 s, rest 7.6; Td = 0.23725 s mean) with the CSV values kept in `L1.D2_alt` flagged "Appendix 4 only, rejected". Also store the caption periods (B2 0.2405 s, D1 0.2420 s) and the ±0.005 s timing resolution.
- `load_lab2_sim`: read with `readtable` (quoted header), keep `data_source`, convert to SI in `unit_conv`, expose input by its true name (`F_N` or `ym_m`), keep the TA's true ẍ column as `xdd_true_TA`.
- `load_lab2_summary('XYm')`: skip the duplicated header + 1 Hz row; mark 1.25/1.5/1.75 Hz `summary_only = true`.
- **New file (D10):** create `data/lab2/partB_force_sweep_XF/xf_sweep_summary_transcribed.csv` with provenance comment lines
  (source: `MSE281_Lab2_Completed_Measurements(1).docx`, Part C; m 1, k 80, c 4, Fa 1 N; raw runs 18–25 not available) and rows:

  | f (Hz) | X/Fa (mm/N) | delay (s) | phase (°) |
  |---|---|---|---|
  | 1 | 20.972 | 0.08836 | −31.81 |
  | 1.25 | 27.499 | 0.13280 | −59.76 |
  | 1.5 | 25.827 | 0.19107 | −103.18 |
  | 2 | 10.785 | 0.20441 | −147.17 |
  | 3 | 3.503 | 0.15249 | −164.68 |
  | 4 | 1.783 | 0.11783 | −169.67 |
  | 5 | 1.092 | 0.09562 | −172.11 |
  | 6 | 0.741 | 0.08036 | −173.59 |

  Add a row for it in `data/README.md` "Adding a new file" style. `load_lab2_summary('XF')` reads it.
- `load_any_csv`: generic import for the GUI (user picks time column, signal column, units, source label, input/output names).
*Verify:* `tests/test_loaders.m` — row counts (11038 / 9020 for Part A; 9 summary rows after de-duplication), units in SI, flags set, D2 uses Fig 9, X/F file has 8 rows.

---

## 7. Phase 2 — Checkpoint 1: unpowered OSCAR, free response (Tue Nov 24)

Handout §5 evidence: **FBD, ODE states, MATLAB run, Lab 1 overlay.**

**S2.1 `free_msd_rhs.m` [REQ].** As §4.3 (friction term = 0 unless `p.fric.on`).

**S2.2 Three damping demos [REQ].** `demo_cp1.m` part 1: same m, k0 with ζ = 0.2, 1, 2 from x0 = 30 mm; one figure, three curves, labelled MODEL.
*Verify:* `tests/test_free_msd.m`
- ode45 vs closed form (under / critical exactly ζ = 1 / over): max error < 1e-6 of x0.
- c0 = 0: energy ½kx² + ½mẋ² constant to < 1e-6 relative.
- Round trip: simulate ζ = 0.1, pick peaks with `find_peaks_simple`, `log_decrement` returns ζ within 1e-3.

**S2.3 `log_decrement.m` [REQ].** Inputs: peak times and **offset-corrected** amplitudes (n ≥ 2), m. Outputs: Td, ωd, δ (n-cycle form), ζ = δ/√(4π²+δ²), ωn, k = mωn², c = 2mζωn, plus `valid`/`reason`.
Refuses with "not reliably identifiable: fewer than 2 peaks" / "non-decaying peaks" / "first peak clipped" (warning, still computes, flags it).
*Verify:* hand values: B2 ζ_raw 0.080 / ζ_corr 0.173, ωd 26.18; D1 0.071 / 0.128; D2 pair 1 0.111, pair 2 0.130; overdamped trace → refusal.

**S2.4 `fit_k_mextra.m` [REQ].** Least-squares line 1/ωn² = m_load/k + m_extra/k over the 3 small-spring runs. Outputs k ≈ 419 N/m,
m_extra ≈ 0.174 kg **and an uncertainty band** from perturbing each Td by ±0.005 s (expect k 390–455 N/m, m_extra 0.11–0.27 kg) and from the three two-point fits (0.12 / 0.17 / 0.22 kg).
State the assumptions: same springs, massless springs, clipped first peaks make t1 ambiguous. Then k0_medium = (1.2 + m_extra)·ωn² ≈ 948 N/m with the propagated band.
*Verify:* values above; band printed.

**S2.5 Lab 1 identification table [REQ].** `demo_cp1.m` part 2 prints and saves `report/tables/lab1_identification.csv`:
trial, load, springs, Td, ωd, δ_raw, ζ_raw, δ_corr, ζ_corr, ωn, k, c (raw and corrected), flags. Label REAL OSCAR 7 (Lab 1 peaks).

**S2.6 Lab 1 overlay + adjust/evaluate [REQ].**
- Initial condition = **the first measured peak** (x = x1 − rest, ẋ = 0 at t = t1). Do **not** start from the release: release-to-first-peak is ≈0.32 s in Figs 7–8 while Td ≈ 0.24 s, so the hand release wasn't clean.
- **Adjust** on B2: c0 from B2's corrected δ. **Evaluate** on D1 and D2 (same configuration, different amplitude): simulate from each run's first peak and compute peak residuals (mm) and ζ disagreement.
- Plot: simulated curve (MODEL) + measured corrected peaks (red markers, REAL OSCAR 7) + a second curve using the raw-peak ζ (to show the bias) + a dashed line at the ≈41 mm sensor ceiling.
*Verify:* figure saved; residual table in `report/tables/lab1_overlay_residuals.csv`.

**S2.7 Dry-friction evidence [REQ] + split [EXT].**
- [REQ] Show corrected ζ rising as amplitude falls, across all 1200 g medium runs: first-peak amplitude 31.0 mm → ζ 0.111 (D2 pair 1),
  15.6 mm → 0.128 (D1), 15.4 mm → 0.130 (D2 pair 2), 12.4 mm → 0.173 (B2). Plot ζ_corr vs amplitude and explain: Coulomb removes a constant ≈4Fc/k0 of amplitude per cycle, so the ratio between peaks depends on amplitude. Equivalent viscous c_eq = 4Fc/(π ω X).
- [EXT] `fit_mixed_damping.m`: per-cycle model X₂ ≈ r·X₁ − d (linear in r, d) on the corrected pairs B2, D1, D2(1–2), D2(2–3). Expected: r ≈ 0.58, d ≈ 2.5 mm → ζ_viscous ≈ 0.09 (c0 ≈ 6.3 N·s/m), Fc ≈ k0·d/4 ≈ 0.6 N (D2 alone: ≈0.4 N). Label **indicative** (4 points, approximation valid for light damping). This gives the `_dry` preset its c0 and Fc.
*Verify:* numbers above within rounding; residuals reported, not hidden.

**S2.8 Demo script.** `tests/demo_cp1.m` runs S2.2 → S2.7 end-to-end and saves figures to `report/figures/cp1_*.png`.

**S2.9 `identify_oscar7.m` + OSCAR 7 presets [REQ].** Wrap S2.3–S2.7 into one cached function returning m_extra, k_small, k0_medium,
c0 (equivalent viscous, from B2 corrected ζ ≈ 0.173 → c0 ≈ 12.6 N·s/m), and [EXT] c0_viscous and Fc. Switch on the OSCAR 7 presets in `oscar_params`.
*Verify:* `test_params.m` now also checks the OSCAR 7 presets against the S2.4 values.

*Rubric:* Modelling 20 (FBD on paper, states, ode45, three responses), Data/time-domain ID 20 (log decrement, applicability flags, overlay).

---

## 8. Phase 3 — Checkpoint 2: engaged motor/cable, step, motor module (Wed Nov 25)

Handout §6 evidence: **engaged FBD, assumptions, step comparison.**

**S3.1 `engaged_rhs.m` [REQ].** Required model m ẍ + c0 ẋ + (k0+kc) x = kc yₘ (no cable damping). Header states:
"input = yₘ(t) [m], output = x [m]; prescribed yₘ, taut linear coupling; this is **not** the PWM equation."
*Verify:* `tests/test_engaged.m` — yₘ step vs closed form (< 1e-6), steady state kc/(k0+kc)·Y0, sine steady-state amplitude vs |H|.

**S3.2 Case C extension [EXT].** `p.caseC = true` adds cm·(ẏₘ − ẋ). Step handled by the ẋ(0+) = cm·Y0/m jump (§4.7).
*Verify:* vs manual §6.2 closed form x(t) (< 1e-6); shows the first peak differs from the cm = 0 prediction (why PO isn't exact).

**S3.3 Engaged step and sine demos [REQ].** `demo_cp2.m` part 1: OSCAR 7 default with an ASSUMED kc: yₘ step 10 mm and yₘ sine 10 mm at 2 Hz.
Plot yₘ (input) and x (output) on separate labelled axes. Title states input/output names.

**S3.4 `motor_rhs.m` [REQ].** τ ω̇ + ω = K u, θ̇ = ω, ASSUMED τ, K.
- Time response: voltage step u = 0.2 → ω(t) = Ku(1 − e^(−t/τ)), θ(t) ramps.
- FRF of Ω/U (corner at 1/τ = 20 rad/s, phase 0 → −90°) and Θ/U (integrator, −90° → −180°), each by theory **and** by `frf_by_simulation`.
- Text output: "not a position servo: the pole at s = 0 makes θ ramp under a sustained command."
*Verify:* `tests/test_motor.m` — ω and θ vs closed forms; FRF sim vs theory.

**S3.5 Motor → cart idealized demo [REQ].** `motor_to_ym`: simulate the motor, then yₘ(t) = A·sin θ(t) (the TA simulator's crank), passed to the cart as a **prescribed** input. Two cases side by side:
- (a) **Motor-position step**: prescribed yₘ step → cart settles at kc/(k0+kc)·Y0.
- (b) **PWM/voltage step** u → θ keeps rotating → crank makes yₘ a sine at f = Ku/2π → cart oscillates (choose u so f is near the TA engaged fn ≈ 1.42 Hz to show resonance).
- Banner text: "Actuator displacement is prescribed; no cable-load feedback on the motor. No quantitative PWM→cart prediction is claimed."

**S3.6 `step_metrics.m` [REQ].** Inputs t, x, step time (from the input column), options. Outputs x_initial, x_final, peak, PO, tp, Td (from successive peaks), ζ1, ωd1, ωn1, rise (10–90 %, defined), settling (±2 %, defined), and `applicable` + `reason`.
Rules (manual §6.1): PO only if a peak exceeds x_final by more than a noise threshold (0.5 % of the step); Td only if two peaks exist; otherwise
"not applicable: no overshoot (monotonic). A monotonic response does not prove overdamping."
*Verify:* TA trial 1 → PO 48.639 %, ζ 0.2236 ± 0.002, Td 0.721 s, ωn 8.94 ± 0.02, rise 0.137 s, settling 1.891 s. Trial 2 → PO "not applicable", rise 0.442 s, settling 0.795 s.

**S3.7 Lab 2 step import and comparison [REQ].** `demo_cp2.m` part 2: load both Part A files, plot F(t) and x(t) (TA SIMULATION) with the Case A model run (MODEL). Metrics table side by side.
Then "compare trial simulations" for the monotonic trial 2: overlay model runs with c = 10, 20, 30 and show which matches (RMSE), and state why a single ζ is not identifiable from PO.
Label clearly: "Part A is a direct-force step (Case A) on a two-spring cart, not the motor-engaged OSCAR."
*Verify:* model vs TA RMSE < 0.1 mm for both trials.

**S3.8 Δk, Δc [REQ].** Text output and table row: "not reliably identifiable for OSCAR 7: Lab 1 is our cart, Lab 2 is a TA simulation of a different cart (k 80 vs ≈948 N/m)." TA's own Case C values (Δk = 40, Δc = 1.2) quoted as simulator settings.

**S3.9 Friction in the engaged step and sine [REQ — CP2 row "examine damping and friction", §8.1 "step behaviour"].**
Using `friction_force` from S5.1 (build S5.1 first if needed; it's small):
- yₘ step with friction OFF / equivalent viscous / Coulomb (`coulomb_stick`): Coulomb leaves the cart stuck short of x_ss (within a band ≈ ±Fc/(k0+kc)); viscous doesn't.
- yₘ sine at two amplitudes (2 mm and 10 mm): with Coulomb the gain changes with amplitude; with viscous it doesn't.
*Verify:* the Coulomb final offset is inside the predicted band; viscous gain identical at both amplitudes.

**S3.10 Demo script.** `tests/demo_cp2.m` saves `report/figures/cp2_*.png`.

*Rubric:* Modelling 20 (engaged FBD, assumptions), Data/time-domain 20 (step import, applicability checks), Friction 15.

---

## 9. Phase 4 — Checkpoint 3: FRF, order and identification (Thu Nov 26 – Fri Nov 27) — 25 marks

Handout §7 evidence: **plots, s-plane, selected-frequency readout, Lab 2 comparison.**

**S4.1 `frf_theory.m` [REQ].** ioTypes and their DC gains (returned as `F.H0`) and units:

| ioType | H(s) | DC gain H0 | Units |
|---|---|---|---|
| `'X/F'` | 1/(m s² + c s + k) | 1/k | m/N (shown mm/N) |
| `'X/Ym'` (required) | kc/(m s² + c0 s + k0 + kc) | kc/(k0+kc) | m/m |
| `'X/Ym_caseC'` [EXT] | (cm s + km)/(m s² + c1 s + k1) | km/k1 | m/m |
| `'normalized'` | 1/(1 − r² + j2ζr) | 1 | – |
| `'Omega/U'`, `'Theta/U'` | K/(τs+1), K/(s(τs+1)) | K, ∞ (integrator) | rad/s per unit, rad per unit |
| `'Ahat/Xdd'` | ωa²/(s² + 2ζa ωa s + ωa²) | 1 | – |
| `'Vf/Va'` | 1/(RCs + 1) | 1 | – |
| `'Vf/Xdd'` (sensor chain) | product of the two above × g_s | g_s | V per m/s² |

**S4.2 `frf_by_simulation.m` [REQ — the independent FRF verification, handout §12].** For each f: ode45 with a sine input, discard ≥ 5 s (or ≥ 10 time constants), fit the last 5 cycles with `frf_from_timeseries`.
*Verify:* `tests/test_frf.m` — sim vs theory: gain within 1e-4 relative, phase within 0.05°, for X/Ym, X/F, Omega/U, Ahat/Xdd, Vf/Va.

**S4.3 `frf_from_timeseries.m` [REQ].** Linear least squares of input and output onto [sin ωt, cos ωt, 1] → amplitude, phase (output relative to input, negative = lag), residual. Same method as the TA.
*Verify:* on the TA raw files 1–6 Hz, reproduces the summary within 0.5 % gain and 0.5°.

**S4.4 `poles_zeros.m` + s-plane [REQ].** Poles via `roots` of the characteristic polynomial for: free OSCAR 7, engaged required, Case C (+ zero at −km/cm = −33.3), Case A, motor (0, −1/τ), accelerometer, RC (−1/RC). Each pole reports ωn = |s| and ζ = −Re(s)/|s|.
*Verify:* matches −ζωn ± jωd for known cases.

**S4.5 `pointwise_id.m` [REQ].** Steps inside:
1. **Normalize:** M = |H|/H0 (handout: "normalized magnitude"). φ = ∠H in degrees, unwrapped.
2. a = cos φ / M, b = −sin φ / M.
3. If 1 − a ≤ 0 → "not reliably identifiable: 1 − a ≤ 0".
4. ωn = ω/√(1 − a), ζ = b/(2√(1 − a)); at φ = −90°: ωn = ω, ζ = 1/(2M).
5. Validity note by ioType: valid for `'normalized'` and `'X/F'` (= k·X/F is the prototype); valid for `'X/Ym'` required model (cm = 0 → prototype × DC gain);
   **not valid** for `'X/Ym_caseC'` (numerator zero), sensor- or actuator-inclusive FRFs, and X/U. Low-frequency warning when 1 − a < 0.05 ("numerically sensitive").
*Verify:* `tests/test_pointwise.m` — round trip at r = 0.25 … 2 recovers ωn, ζ within 1e-9; φ = −90° case; 1−a ≤ 0 refusal; sensitivity demo (0.1 % magnitude error → estimate error vs r, larger at low r).

**S4.6 Pointwise at several frequencies [REQ].** `demo_cp3.m` part 1: table of ωn_est, ζ_est at r = 0.25, 0.5, 0.75, 1, 1.25, 1.5, 2 for (a) the ideal TA engaged prototype — all equal 8.944 / 0.1118 — and (b) the sensitivity curve. Sentence: constant because an ideal linear 2nd-order system has one ωn and ζ at every frequency.

**S4.7 `order_hypothesis.m` [REQ].** Evidence: high-frequency magnitude slope (dB/dec, fitted over the top decade), phase range (start, minimum, end), pole and zero count from S4.4.
Output: hypothesis ("two-pole model plausible") + evidence lines + limitations (zeros, integrators, friction, bandwidth, I/O choice).
Must handle Case C correctly: slope −20 dB/dec and phase that dips to −144° (at ≈2.45 Hz) and **recovers toward −90°** → "two poles and one zero; don't infer order from phase alone." Applied to every FRF in S4.1.

**S4.8 Lab 2 comparison [REQ].** `demo_cp3.m` part 2:
- **X/Yₘ (TA Case C):** raw 1–6 Hz fitted (S4.3) + 1.25/1.5/1.75 Hz summary-only points, mm/mm. Overlay required model (cm = 0) **and** Case C [EXT] theory. Discuss: peak near 1.41 Hz (gain 2.33), phase crossing −90° between 1.25 and 1.5 Hz, the cm-omission phase mismatch.
- **X/F (TA force sweep, D10):** mm/N, overlay 1/(ms²+cs+k). Apply pointwise to the **data points** (valid here after ×k) → ωn ≈ 8.94, ζ ≈ 0.224 at every point. Then apply pointwise to the X/Yₘ data → estimates drift (1 Hz ≈ 9.0 / 0.04; 2 Hz ≈ 9.5 / 0.23) → show why: numerator zero.
- **X/U row:** "not available: no PWM data in the TA simulation adaptation." Never plot X/U, X/F and X/Yₘ on one magnitude axis.

**S4.9 Linear least-squares identification [EXT].** `ls_fit_caseC.m`: H(jω)(k1 − mω² + jc1ω) = km + jcmω, split real/imag, solve Φθ = y for θ = [k1, c1, km, cm] with m = 1 (TA truth). Expect ≈ [80, 2.0, 40, 1.2] → ωn1 8.944, ζ1 0.1118. Label "linear LS, not automatic nonlinear fitting; possible only because the TA sim gives yₘ."

**S4.10 Demo script.** `tests/demo_cp3.m` saves `report/figures/cp3_*.png` and `report/tables/pointwise_*.csv`.

*Rubric:* FRF/order/ID 25 (correct I/O FRFs, magnitude + phase, poles, pointwise, experimental comparison).

---

## 10. Phase 5 — Checkpoint 4: friction, accelerometer, RC filter, full twin (Sat Nov 28 – Sun Nov 29)

**S5.1 `friction_force.m` [REQ].**
- ON/OFF: `p.fric.on`. Magnitude control: **Fc in newtons** (matches the Appendix A poster's "Friction Fc (N)").
- Required model `'eqviscous'`: c_eq = 4·Fc/(π·ω·X_ref), the amplitude-averaged equivalent viscous damping (derived in the report by equating energy lost per cycle). Defaults, computed in `oscar_simulate` (never in the GUI):
  free response → ω = ωn, X_ref = |x0|; step → ω = ωn, X_ref = |x_ss| = kc/(k0+kc)·|Y0| (or F0/k); sine → ω = forcing ω, X_ref = |H(jω)|·A from the friction-free model.
  X_ref is user-editable. Total damping c0 + c_eq. Return c_eq so the GUI shows it.
- Optional `'coulomb'` [EXT], **two implementations**, both integrated with ode45:
  - `'coulomb_stick'` (preferred, matches the Week 3 friction lecture, `docs/Friction.pdf`): m ẍ + c ẋ + k x + Fc·sign(ẋ) = 0
    integrated **piecewise** — constant ±Fc on each interval, an ode45 `Events` function stops at ẋ = 0, then the cart either
    reverses (|net spring/applied force| > Fc) or **sticks** (stays put until the applied force exceeds Fc). This reproduces the lecture's
    "final value is not zero due to friction" and the 4Fc/k amplitude loss per cycle exactly.
  - `'coulomb_tanh'`: F = Fc·tanh(ẋ/ε), ε = 1 mm/s — the handout's "smooth Coulomb approximation". Simpler, but it creeps instead of sticking; the header says so.
- Lecture-note check: slide 7's example (m 1, k 50, Fc 0.5, x0 0.25 m) loses 0.04 m per cycle and stops off-centre;
  slide 8 adds c = 0.5 (mixed envelope). Both become test cases. **Note for the group:** slide 3's wording of sign(ẋ) and slide 6's
  sign of Fc contradict slide 4; use slide 4 (velocity positive → m ẍ + k x = −Fc).
- **No double counting (D9):** OSCAR 7 presets either use c0 = Lab 1 equivalent viscous with friction OFF, or the `_dry` preset (c0 viscous part, Fc from S2.7) with friction ON. The GUI shows a warning if friction is ON with the plain preset.
*Verify:* `tests/test_friction.m` — reproduce the lecture example: `coulomb_stick` with m 1, k 50, Fc 0.5, x0 0.25 → peak drop 0.0400 m per cycle (< 1e-6) and a non-zero final rest position inside ±Fc/k; tanh version within its tolerance; eqviscous decay exponential; Fc = 0 equals OFF.

**S5.2 Friction study [REQ].** `demo_cp4.m` part 1, mirroring the lecture's figures: (a) free decay at two release amplitudes, viscous vs Coulomb vs mixed (lecture slide 8) with the peak-amplitude-vs-peak-number plot (straight line = Coulomb, curve = viscous); (b) **phase-plane plot** (x vs ẋ): ellipse spiral for viscous, polygon-like spiral for Coulomb (lecture learning objective); (c) step behaviour (reuse S3.9); (d) effect of input amplitude. Then overlay OSCAR 7's corrected peaks on the same peak-vs-number axes: is the real decay closer to linear or exponential? One sentence each.

**S5.3 `accel_rhs.m` [REQ].** z̈ + 2ζa ωa ż + ωa² z = −ẍ, â = −ωa² z. Header: "simulated sensor parameters, not MPU-6050 settings".
*Verify:* `tests/test_sensors.m` — sine ẍ well below ωa: |â/ẍ| → 1; at ωa: 1/(2ζa) = 25 for ζa = 0.02.

**S5.4 `rc_rhs.m` [REQ].** RC v̇f + vf = va, ωc = 1/RC. Header: "virtual analog block, not wired to the MPU-6050's I²C output".
*Verify:* −3 dB at fc = 15.9 Hz (10 kΩ, 1 µF), step response 1 − e^(−t/RC).

**S5.5 `full_rhs.m` [REQ].** 5 states [x, ẋ, z, ż, vf]; ẍ from `cart_accel`; va = g_s·â (+ optional disturbance tone A_d sin(2πf_d t), labelled ILLUSTRATIVE, default off).
*Verify:* `tests/test_full_model.m` — cart states equal the 2-state cart run within 1e-7 relative.

**S5.6 "Changes the reading only" test [REQ, handout §9].** Run the full twin twice, changing ωa (800 → 300) or R. Assert the **cart** trace agrees within **1e-6 of max|x|** (not bit-identical: ode45's step control covers all 5 states, so step sizes change; say this in the demo), while â and vf change visibly.
Then change Fc: the cart trace changes. One figure each.

**S5.7 Sensor/filter study [REQ].** `demo_cp4.m` part 2:
- Time domain: true ẍ, â, vf for a yₘ (or force) step. ζa = 0.02 rings at ωa (≈127 Hz); the RC removes the ringing but delays the signal. Repeat for ζa = 0.7 and for two RC values.
- Frequency domain: |·| and phase of Â/Ẍ, Vf/Va, Vf/Ẍ (theory + sim points).
- Trade-off: lower fc → more attenuation, more lag; give the lag in ms at the cart frequency (TA ≈ 1.42 Hz, OSCAR 7 ≈ 4.2 Hz) and attenuation at 50 Hz.
- Optional: overlay the TA files' true ẍ column against the model's ẍ (validates the ẍ-inside-the-RHS approach).
- [EXT, approved by Vince Nov 23]: RC model vs our Lab 3 RC sweep (985.5 Ω, 100 nF; Table 4.2: 160–16,000 Hz gain/phase; τ 104 µs measured vs 98.55 µs) — a real measurement of the same first-order equation. Transcribe to `data/lab3/rc_sweep_transcribed.csv` with provenance; label "REAL Lab 3 circuit (not OSCAR)".

**S5.8 Demo script.** `tests/demo_cp4.m` saves `report/figures/cp4_*.png`.

*Rubric:* Friction/accelerometer/RC 15 (credible physics, independently integrated sensor and filter, parameter studies).

---

## 11. Phase 6 — The GUI (Mon Nov 30 – Wed Dec 2)

Programmatic `uifigure` app, `app/OscarTwinApp.m` (classdef < handle), `uigridlayout` throughout so it resizes.
Title: "OSCAR 7 Digital Twin — MSE 281". Every number shown with units. Every plot has a source legend.

### 11.1 Tabs and components (handout §8.4 panel → where)

**Tab 1 "Digital Twin"**
- *OSCAR animation* (`uiaxes`): wall | k0 spring | cart m | kc spring | motor/crank, drawn by `draw_oscar`. **Engaged/Disengaged switch** (`uiswitch`) hides the kc spring and motor link and switches the model. Visual scale factor shown ("amplitude ×10").
- *Inputs and simulation*: input type dropdown (Free / Step yₘ / Step F / Sine yₘ / Sine F / Motor voltage step / Imported array), amplitude, frequency, step time, x0, ẋ0, duration. Buttons **Run (Integrate)**, **Stop**, **Reset**, **Import lab data**, **Overlay data**, **Hold for compare**.
- *Subsystems and parameters*: subsystem picker (Free MSD, Engaged, Motor, Accelerometer, RC filter, Full twin), preset dropdown, slider+numeric field pairs for m, k0, c0, kc, cm (+ "Case C extension" checkbox), friction ON/OFF + Fc (N) + model (equivalent viscous / Coulomb with sticking / smooth Coulomb) with live c_eq readout, ωa, ζa, R, C with live fc readout, τ, K. Bounds on every field; out-of-range shows an alert, never crashes. Damping-demo buttons: "Underdamped / Critical / Overdamped".
- *Digital displays*: x (mm), ẋ (mm/s), true ẍ, â, vf (m/s² / V) updating during animation playback; t (s).
- *Source banner*: MODEL / TA SIMULATION / REAL OSCAR 7 / ILLUSTRATIVE / ASSUMED.
- *Status bar*: last action, ode45 step count, warnings.

**Tab 2 "Time Response"**: x(t) model vs data overlay (+ held comparison run dashed, + input signal on a second axis); acceleration panel: true ẍ, virtual â, filtered vf; residual/RMSE readout when data is overlaid. When the Motor subsystem is selected the axes switch to ω(t) and θ(t) (and yₘ(t) through the crank); when Accelerometer or RC alone is selected they show input vs output of that block.

**Tab 3 "Frequency Response"**: I/O pair dropdown (from S4.1, input named), magnitude (log-log, units in label) and phase (deg) axes, theory curve + simulation points + data points (TA X/Yₘ or TA X/F, matching I/O only). **Select a point**: click on the curve (`ButtonDownFcn` → nearest frequency) **or** a frequency spinner. **Readout below the graphs**: f (Hz), ω (rad/s), |H| (units), normalized M, φ (°), a, 1−a, ωn_est, ζ_est, validity note, likely-order hypothesis + evidence.

**Tab 4 "s-Plane"**: subsystem dropdown; poles (×) and zeros (○); table of each pole's s, ωn, ζ; ζ = const and ωn = const guide lines.

**Tab 5 "System Identification"**: Lab 1 table (raw vs corrected, flags), k/m_extra fit with band, mixed-damping split [EXT], TA step metrics (trial 2 "not applicable"), TA sweep pointwise tables, LS fit [EXT], and the **§9 comparison table** (`uitable`) with "not reliably identifiable" cells.

**Tab 6 "Experimental Data"**: table of loaded files (file, source label, OSCAR ID / "TA sim", configuration, units, input → output, rows, notes); preview plot; **Import** (built-in datasets + any CSV via `load_any_csv` with a column/unit mapping dialog); **Export** (results CSV with provenance header, params JSON, current figure PNG via `exportgraphics`, §9 table CSV).

### 11.2 Internals
- Properties: `p`, `in`, `res`, `held`, `data` (cell array of loaded datasets), UI handles.
- **Run callback**: read fields → `p = oscar_params(preset, overrides...)` → `in = make_input(...)` → `res = oscar_simulate(p, in, tspan, opts)` → update plots → animate. Wrapped in `try/catch` → `uialert`.
- **Animation**: loop over `res.t` (decimated to ~30 fps), update line `XData`/`YData` and readouts, `drawnow limitrate`; Stop sets a flag.
- **FRF click**: `pointwise_id` + `order_hypothesis` → fill readout labels.
- No equations in the app: a reviewer grepping `OscarTwinApp.m` for `ode45`, `/m`, `sqrt(k` finds nothing.

### 11.3 Steps
- **S6.1** Skeleton: figure, 6 tabs, grid layouts, all components, no callbacks. *Verify:* opens and resizes.
- **S6.2** `draw_oscar` + engaged switch + Run/Stop/Reset for Free MSD; animation and readouts. *Verify:* matches `demo_cp1` curve.
- **S6.3** All input types and subsystems; parameter fields with bounds; friction controls; damping-demo buttons.
- **S6.4** Time Response tab with data overlay and hold-for-compare.
- **S6.5** Frequency Response tab with selection + readout. *Verify:* click at ωn on the ideal prototype shows φ = −90°, ζ = 1/(2M).
- **S6.6** s-Plane tab.
- **S6.7** System Identification tab + §9 table.
- **S6.8** Experimental Data tab: import/export with provenance.
- **S6.9** `tests/smoke_app.m`: build the app (Visible off), call each callback programmatically for every subsystem and input type, select an FRF point, load every dataset, export, close. **Assert GUI numbers equal the demo scripts' numbers** for the same inputs.
  Note: `uifigure` may refuse to open under `matlab -batch` (no display). Run `smoke_app` from the MATLAB desktop (or the MCP session); `run_all_tests` skips it automatically when no display is available and prints that it was skipped.
- **S6.10** Manual click-through checklist (10 min, before every code freeze): each tab, each input type, engaged switch, friction toggle, an FRF click, import a CSV, export. Tick it in `docs/REQUIREMENTS_TRACE.md`.

*Rubric:* Interface 10 (working controls, plots, animation, data import, readable displays).

---

## 12. Phase 7 — Validation, figures, tables (Thu Dec 3)

**S7.1 `validation_table.m` [REQ, handout §9].** Rows (handout wording first, our content second):

| Configuration / method | ωn (rad/s) | ζ | Evidence / limitations |
|---|---|---|---|
| Lab 1: disengaged, free response (OSCAR 7, 1200 g, medium) | ≈26.3–26.6 (ωd 26.18) | raw 0.07–0.08 / corrected 0.13–0.17 (amplitude-dependent) | Peaks only; offset bias; clipped peaks; timing ±0.005 s; dry friction; one release per config |
| Lab 2: engaged, step → TA Part A force step, trial 1 | 8.94 | 0.224 | TA SIMULATION; Case A force step, not motor-engaged OSCAR |
| Lab 2: step, trial 2 | rise/settling only | **not reliably identifiable from PO** (no overshoot) | monotonic ≠ proof of overdamping |
| Ideal normalized second-order FRF | constant at every ω | constant | pointwise exact for this model only |
| Lab 2: PWM-to-displacement FRF → **X/U not available**; TA X/Yₘ instead | ≈8.94 (LS) | ≈0.112 (LS) | Case C zero → pointwise invalid on X/Yₘ; X/F sweep shows the valid case |
| Selected digital-twin model | from preset | from preset | which data adjusted it, which evaluated it, RMSE |

Numbers are filled by code, never typed. Saved to `report/tables/validation_table.csv`.

**S7.2 Adjust/evaluate [REQ].** Lab 1: adjust B2 → evaluate D1, D2. TA: adjust on Part A trial 1 (identify ζ, ωn → c, k with m = 1) → evaluate on trial 2 (whole curve RMSE) and on the X/F sweep (gain/phase error). Table `report/tables/adjust_evaluate.csv`.

**S7.3 Discrepancies [REQ — at least two].** Script prints the evidence for:
1. Dry friction on OSCAR 7: corrected ζ changes with amplitude; viscous model can't reproduce it.
2. cm omitted from the required model: phase misfit vs the TA Case C sweep (show the residual).
3. Two parameter worlds: OSCAR 7 k ≈ 948 N/m vs TA 80 N/m; TA data validates methods, not OSCAR 7's engaged behaviour.
4. Measurement quality: offset bias, ≈41 mm clipping, unclean release, 0.01 s timing resolution.

**S7.4 Figures and tables.** `report/make_figures.m` regenerates every report figure from the demo scripts (numbered, captioned, source-labelled); `report/make_tables.m` likewise. One command rebuilds the whole evidence set.

**S7.5 Optional cross-check [REQ-adjacent].** If Control System Toolbox exists: `step`/`bode` overlay on one time response and one FRF, legend "CROSS-CHECK (analytic)", never the result.

---

## 13. Phase 8 — Report, demo, submission (Fri Dec 4 – Mon Dec 7)

**S8.1 Hand vs program check.** Fill the "program value" column of the check-values table in `PAPER_WORK_TODO.md`; investigate every mismatch.

**S8.2 Report (written by the group; Vince supplies figures/tables).**
1. System, assumptions, FBDs (disengaged, engaged), coordinates
2. Equations, state equations, transfer functions, poles
3. Numerical method: ode45 settings, discontinuity splitting, verification results (closed form + FRF sim vs theory)
4. Lab 1 identification (raw vs corrected, k/m_extra with band, dry friction)
5. Step analysis (TA Part A, applicability)
6. Motor module and motor→cart demo
7. FRF: theory, simulation, TA X/Yₘ and X/F data, pointwise (valid vs invalid), order hypothesis, LS fit [EXT]
8. Friction, accelerometer, RC studies
9. Interface (screenshots of all 6 tabs)
10. Validation table, adjust/evaluate, discrepancies, limitations
11. Experimental record (point to `data/README.md`)
12. AI-use statement (from `docs/AI_LOG.md`)

**S8.2b Short validation report [REQ, deliverable 4].** A separate 3–5 page document (not buried in the main report): model–experiment overlays,
the §9 parameter table, effects of friction / sensor / filter (S5.6 figures), adjust/evaluate results, discrepancies and limitations.
Built from `report/figures` and `report/tables` only.

**S8.3 Demo script (handout §10.5).** Running order, ~10 min: `demo_cp1` → `demo_cp2` → `demo_cp3` → `demo_cp4` (each subsystem alone) → GUI full twin (engaged step with friction, sensor change) → click one FRF point and explain a, b, 1−a → s-plane. Each member must answer the Q&A list in `PAPER_WORK_TODO.md` V.5.

**S8.4 Submission.** Zip of the project (without `mse 281 lab info/` and `old-web-repo/`), report PDF, final `run_all_tests` output. Confirm format on Canvas.

---

## 14. Rubric checklist (every mark → step)

**Physical modelling and numerical solution (20)**
- [ ] FBDs + assumptions, both configurations — paper (PAPER_WORK 1.1–1.2, 2.1–2.3)
- [ ] First-order state equations — §4.3, S2.1, S3.1, S3.4, S5.5
- [ ] Own ode45 integration, discontinuity splitting — S1.3
- [ ] Underdamped / critical / overdamped — S2.2
- [ ] Independent time-domain verification — S2.2, S3.1 tests

**Lab 1/2 data and time-domain identification (20)**
- [ ] Own records, labelled — S1.4, Tab 6
- [ ] Log decrement raw vs corrected, flags — S2.3, S2.5
- [ ] Overlay + adjusted equivalent viscous — S2.6
- [ ] k/m_extra with uncertainty — S2.4
- [ ] Dry-friction amplitude dependence — S2.7
- [ ] Step import, metrics, "not applicable" — S3.6, S3.7
- [ ] Applicability check beside every number — S2.3, S3.6, S4.5

**FRF, likely order and parameter identification (25)**
- [ ] Correct I/O TFs, never mixed — S4.1
- [ ] Magnitude + phase, theory and simulation — S4.1, S4.2
- [ ] Poles (and zeros) in the s-plane — S4.4, Tab 4
- [ ] Pointwise with normalization, 1−a check, readout below graphs — S4.5, Tab 3
- [ ] Several frequencies, constant on ideal model, low-frequency sensitivity — S4.6
- [ ] Order hypothesis with limits (Case C zero) — S4.7
- [ ] Experimental comparison X/Yₘ + X/F, X/U "not available" — S4.8
- [ ] Independent FRF verification — S4.2
- [ ] [EXT] LS identification — S4.9

**Friction, accelerometer and RC filter (15)**
- [ ] Friction ON/OFF + magnitude, equivalent viscous — S5.1
- [ ] Decay, step behaviour, input amplitude — S5.2, S3.9
- [ ] Accelerometer and RC integrated as states — S5.3–S5.5
- [ ] Reading-only vs real-motion demonstrations — S5.6
- [ ] Time + frequency comparison, attenuation vs lag — S5.7
- [ ] Viscous vs Coulomb vs mixed decay, peak-vs-number and phase-plane plots (lecture) — S5.2
- [ ] [EXT] Coulomb with sticking / smooth tanh — S5.1

**MATLAB digital twin interface (10)**
- [ ] All §8.4 panels — §11.1
- [ ] Animation + engaged/disengaged — S6.2
- [ ] Import/export with provenance — S6.8
- [ ] Readable displays with units — S6.2
- [ ] GUI = standalone numbers — S6.9

**Validation, report, demo (10)**
- [ ] §9 table — S7.1
- [ ] Adjust/evaluate — S7.2
- [ ] ≥ 2 discrepancies — S7.3
- [ ] AI disclosure — S0.4, S8.2
- [ ] Short validation report (separate) — S8.2b
- [ ] Demo rehearsal — S8.3

**Easy ways to lose marks:** `step()`/`lsim()` as the answer · calling TA data "OSCAR data" · overlaying X/Yₘ on X/U · pointwise on Case C without a note · pointwise without normalizing by the DC gain · Appendix A numbers as results · hiding the Lab 1 offset bias · double-counting friction · physics in GUI callbacks.

---

## 15. Schedule (today Mon Nov 23 → due Mon Dec 7)

| Date | Code (Vince + Claude) | Paper (group, PAPER_WORK_TODO) |
|---|---|---|
| Mon Nov 23 | Phase 0; S1.1–S1.4 | Part 0 conventions |
| Tue Nov 24 | Phase 2 (CP1) + tests | CP1 derivations; TA questions sent |
| Wed Nov 25 | Phase 3 (CP2) + tests | **CP1 due** |
| Thu Nov 26 – Fri Nov 27 | Phase 4 (CP3) + tests | **CP2 due Nov 27** |
| Sat Nov 28 – Sun Nov 29 | Phase 5 (CP4) + tests | CP3 |
| Mon Nov 30 – Wed Dec 2 | Phase 6 (GUI) + smoke test | **CP3 due Nov 30**, **CP4 due Dec 2** |
| Thu Dec 3 | Phase 7 (validation, figures, tables) | Report sections drafted |
| Fri Dec 4 | Bug fixes; hand-vs-program check | Report assembled, check-values filled |
| Sat Dec 5 – Sun Dec 6 | Freeze code Sat evening; screenshots; final `run_all_tests` | Demo rehearsal |
| **Mon Dec 7** | **Submit** | |

**Cut order if time slips** (cut from the top): LS fit (S4.9) → mixed-damping split (S2.7 EXT) → Lab 3 RC comparison → `coulomb_tanh` (keep `coulomb_stick`) → `coulomb_stick` (keep equivalent viscous, which is the required model) → Case C extension (keep the required model; describe cm in text) → animation polish.
**Never cut:** tests, pointwise normalization/validity, the §9 table, friction ON/OFF, the two "real motion vs reading" demonstrations.

---

## 16. Still open (please answer or ask the TA)

1. ~~Vertical-beam activity~~ — **out of scope** (Vince, Nov 23). Scope rule: the project handout's rubric (§11) and its sections define what is built; syllabus-only items are not. If marks are questioned, the defence is that the handout and its 100-mark rubric never mention it.
2. **Live demo** (handout §10.5, §12): **deferred by Vince (Nov 23)** — he'll sort out timing later. S8.3 stays in the plan but isn't scheduled.
3. ~~Friction lecture notes~~ — answered by `docs/Friction.pdf` (Nov 23): piecewise sign(ẋ) Coulomb model with sticking, 4Fc/k per cycle, mixed viscous + Coulomb. No equivalent-viscous formula is given there, so c_eq = 4Fc/(πωX) is derived in the report by equating energy lost per cycle.
4. ~~Lab 3 RC data~~ — approved (S5.7).
5. **Anything new from the TA** (e.g., real OSCAR 7 time series, cart weight, spring stiffness): if any arrives, it goes into `mse 281 lab info/` unchanged and gets a loader step.

---

## 17. Fill-in register (values the group may bring back)

The program **runs without any of these**: each has a default that is already in the plan, labelled as estimated/assumed.
When a value comes back, write it in the blank, put the source file in `mse 281 lab info/` unchanged, and make the code change listed.
Leave a blank empty if nothing comes back; the default and its label stay.

| # | Item | Who / how (TEAM_TODO) | Value (fill in) | Default used until then | Code change when filled | Affects |
|---|---|---|---|---|---|---|
| F1 | OSCAR 7 cart mass, no load (kg) | Weigh the cart (§3) | ________ kg | m_extra ≈ 0.174 kg from the 1/ωn² fit (band 0.11–0.27) | `identify_oscar7` uses the measured mass; the fit becomes a **cross-check** ("fit 0.174 vs measured ___") | S2.4, S2.9, all OSCAR 7 presets, §9 table |
| F2 | Small-spring pair stiffness k_small (N/m) | Known force + deflection (§3) | ________ N/m | ≈ 419 N/m from the fit | Measured k replaces fitted k; compare | S2.4, S2.9 |
| F3 | Medium-spring pair stiffness k0 (N/m) | Same | ________ N/m | ≈ 948 N/m (fit m × ωn²) | Measured k0 replaces derived k0; predicted ωn vs measured 26.2 rad/s becomes a new validation row | S2.4, S2.9, S7.2 |
| F4 | Fresh OSCAR 7 free-response time series (CSV/MAT) | Lab visit (§3) | file: ________ ; releases: ___ ; dt: ___ s | Peaks-only overlay (D4) | New loader `load_lab1_timeseries.m`; full-trace overlay + RMSE; log decrement on many peaks; mixed-damping fit on real data | S2.6, S2.7, S7.2, Tab 2 |
| F5 | Motor τ (s) and K (rad/s per unit) from lecture notes | Lecture slides / TA (§1) | τ = ______ s ; K = ______ ; slide ref: ______ | τ 0.05 s, K 50 (ASSUMED, D8) | Change the defaults in `oscar_params`; label "lecture notes" | S3.4, S3.5 |
| F6 | Demo date / time / format — **deferred** | Vince, later | ________ | Not scheduled | Schedule only | §15 |
| F7 | Submission format (PDF? zip? Canvas?) | Canvas / TA (§1) | ________ | Zip + report PDF + validation PDF (S8.4) | Packaging only | S8.4 |
| F8 | Full-resolution real Lab 2 Simulink scope screenshots | Group laptops/phones (§2) | files: ________ | Not used (qualitative only) | If readable: a "REAL OSCAR 7 (Lab 2, qualitative)" note on friction/stiction in the discrepancy section; **no** X/U numbers unless PWM and displacement are both legible | S7.3 |
| F9 | Raw X/F sweep CSVs (runs 18–25) | Group (§2) | files: ________ | Summary-only X/F points (D10) | Fit them with `frf_from_timeseries` like the X/Yₘ raw files | S4.8 |
| F11 | "Student Simulation Instructions: MSE 281 Lab 2 Simulation Adaptation" (cited as ref [3] in our Lab 2 report; not in the folder) | Group / Canvas | file: ________ | TA simulator's on-page note (D3) | Quote it in the report to justify X/Yₘ replacing X/U; check it doesn't require anything extra | D3, S4.8 |
| F10 | Original Lab 1 scope screenshots (full resolution) | Group (§2) | files: ________ | Report figure values | Re-read peaks/times to 3 decimals → tighter k/m_extra band | S1.4, S2.4 |

Note: weighing the cart (F1) is the single most valuable item: it pins m, which fixes k0, c0 and every OSCAR 7 number downstream.
