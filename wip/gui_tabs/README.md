# wip/gui_tabs — UNREVIEWED drafts of GUI tabs 2–6 (S6.4–S6.8)

**Status: work in progress, not reviewed, not part of the app.** Parked here on Wed Nov 25 2026 when the session had to stop
(Vince turned the computer off). This folder is **not on the MATLAB path** and `run_all_tests` does not scan it, so nothing here
can break the app or the test suite.

Five subagents were writing these in parallel when they were stopped mid-work (see `IMPLEMENTATION_PLAN.md` §0.3 and §0.8):

| File (+ test) | Tab | Plan step | Written by | State when stopped (subagent's last words) |
|---|---|---|---|---|
| `tab_time.m`, `test_tab_time.m` | Time Response | S6.4 | Sonnet | **finished** after Vince resumed it: subagent reports 8/8 own tests and 210/210 full suite (202 + its 8); x(t)+held+dataset overlay with RMSE via `compare_model_data`, input panel, ẍ/â/vf panel, motor/accel/RC modes, rule-8 refusal note. Still **unreviewed by the lead** (its screenshot predates a wording change) |
| `tab_frf.m`, `test_tab_frf.m` | Frequency Response | S6.5 | Sonnet | running its tests; result unknown ("needs startup on the path first") |
| `tab_splane.m`, `test_tab_splane.m` | s-Plane | S6.6 | Haiku | waiting on its own `run_all_tests`; probably close to done |
| `tab_ident.m`, `test_tab_ident.m` | System Identification | S6.7 | Sonnet | said "All 10 pass"; was taking screenshots of the sub-tabs |
| `tab_data.m`, `test_tab_data.m` | Experimental Data | S6.8 | Sonnet | fixing a shell/sed problem; result unknown |

## How to bring one back (one tab at a time)

```bash
cd "~/Projects/OSCAR Digital Twin"
git mv wip/gui_tabs/tab_splane.m app/ && git mv wip/gui_tabs/test_tab_splane.m tests/
/Applications/MATLAB_R2026b.app/bin/matlab -batch "startup_oscar; r = runtests('tests/test_tab_splane.m'); disp(table(r))"
```

Then review it like any subagent output (plan §0.8): read the diff, check the rules (no `ode45`/equations/identification maths
in the tab; every plot labelled with `source_label`; no X/F–X/Ym–X/U mixing), screenshot the tab with `exportapp`, run
`run_all_tests`, log in `docs/AI_LOG.md`, commit. If a draft is a mess, delete it and re-dispatch the tab with the brief in §0.8.
