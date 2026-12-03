# TO-DO — what's left before Mon Dec 7 (as of Dec 3)

The MATLAB program is done: `verify_all` passed 280/280 on Dec 3. Everything below is what still stands between us and full marks.
This is the only to-do list. Step-by-step derivation instructions, the symbol sheet, the check-values table and the demo Q&A are in `docs/PAPER_WORK.md`.

## 1. Must do

- [ ] **Mathematical report (deliverable 1).** Not started in the repo, and it feeds about half the rubric. It needs:
  - FBDs: disengaged cart, engaged cart, accelerometer proof mass
  - assumptions, governing equations, state equations (x₁ = x, x₂ = ẋ, …)
  - transfer functions with their poles/zeros: X/F, X/Yₘ, Case C, normalized, motor, accelerometer, RC
  - hand identification calculations: log decrement, step metrics, pointwise ζ/ωₙ at a few frequencies

  Checklist: `docs/PAPER_WORK.md` parts 0–4. Claude can draft the text and equations from the code; the group draws the FBDs and checks every line.
- [ ] **Email the TA (today).** Ask:
  - Confirm that using the TA Lab 2 simulator data is OK. The real rig had too much friction, so there's no PWM data and X/U is "not available".
  - Confirm that a Lab 1 overlay built from peaks only is OK, since no time series was saved.
  - Ask for motor τ and K values, if the motor lecture gives any. We currently use assumed τ = 0.05 s, K = 50.
  - Ask about the submission format and the demo time slot.

  Save the reply in the project folder.
- [ ] **Re-run and commit the outputs (Vince).** Run `git pull`, then `startup_oscar; verify_all` in MATLAB. Then `git add report/`, commit and push. The app screenshots, `val_overlays.png`, `validation_table.csv`, `adjust_evaluate.csv` and `discrepancies.csv` exist only on Vince's Mac so far.
- [ ] **Hand-check values.** Fill the "hand value" column of the check-values table at the bottom of `docs/PAPER_WORK.md` and compare it with the program's numbers.
- [ ] **Read `report/VALIDATION_REPORT.md` (deliverable 4).** Add GUI screenshots and fix anything that reads wrong.
- [ ] **AI-use statement (syllabus §11).** Write a short paragraph for the report, based on `docs/AI_LOG.md`.

## 2. Demo prep (Dec 5–6)

- [ ] Everyone can explain every ODE and its states without notes: free cart, engaged cart, motor, accelerometer, RC, full twin.
- [ ] Practise the running order in `docs/APP_GUIDE.md` §4:
  - run each subsystem
  - show the full twin
  - click one FRF point and explain the readout, including the 1 − a > 0 check and the validity line
- [ ] Know the Q&A answers in `docs/PAPER_WORK.md` V.5:
  - why X/U ≠ X/F ≠ X/Yₘ
  - why the order can't come from phase alone
  - why log decrement fails with dry friction
  - why Appendix A numbers aren't results
- [ ] Do one full manual click-through of the app and fill the table at the bottom of `docs/REQUIREMENTS_TRACE.md`.

## 3. Optional (only if time allows)

- [ ] Lab visit: record one OSCAR 7 free release (1200 g, medium springs) **saved as CSV**. This fills the biggest data gap. Weighing the cart would also check m_extra = 0.173 kg.
- [ ] Compare the RC block with our Lab 3 RC sweep (985.5 Ω, 100 nF).

## 4. Submission (Mon Dec 7)

- [ ] Submit three things:
  - the mathematical report
  - the validation report
  - a zip of the MATLAB code, with `startup_oscar.m`, `models/`, `analysis/`, `app/`, `tests/`, `data/` and `report/`
- [ ] **Do NOT include** `mse 281 lab info/` (it has student numbers) or `old-web-repo/`.
- [ ] Do a last `verify_all` on the exact files being submitted.
