# Data

Lab data for the MSE 281 OSCAR Digital Twin. Every file here was copied **byte-for-byte unchanged**
from the earlier web attempt (`old-web-repo/data/`, commit `116b8f3`). Never edit a raw file. Put any
cleaned or derived data in a separate file and note how it was made.

The original manifest, which also lists expected analysis results, is preserved at
`docs/legacy/DATA_MANIFEST.md`. The student's notes on where each number came from are at
`docs/legacy/INPUTS.md`.

> **Two very different kinds of data live here:**
> - `lab1/` is **real OSCAR V2 hardware**, but only **peak readings hand-transcribed from the Lab 1 report**. There is no time series.
> - `lab2/` is **NOT hardware**, but it **is the intended Lab 2 dataset for this project** (confirmed 2026-11-20). The simulator
>   itself says: "Simulation adaptation of Lab 2: Part 0 is omitted. Replace PWM-to-displacement results with the selected
>   physical input." So X/U is replaced by X/Yₘ (Part B) and X/F (Part A). It was exported from the TA's **idealized simulation HTML**
>   (`docs/reference/TA_lab2_simulator.html`, which describes itself as an "Idealized theoretical simulation, not actual
>   OSCAR data"). Every row carries `data_source = "idealized_simulation_not_OSCAR"`. It has known ground-truth
>   parameters and no noise or friction (`dry_friction_enabled = 0` in every row). It contains **no PWM column**.
>
> Always label plots and tables with the source: "REAL OSCAR V2 (peak readings)" or "TA SIMULATION, not OSCAR hardware".

---

## lab1/ — real OSCAR V2, Lab 1 (motor/cable disengaged, free response)

| | |
|---|---|
| **File** | `lab1_peaks_transcribed.csv` |
| **Source** | Hand-transcribed from the group's Lab 1 report (experiment Oct 1 2026, report submitted Oct 8 2026): Appendix 5, figure captions for Figs 4–9, and the Appendix 4 handwritten calculation for row D2. The report PDF itself is **not** in this project. |
| **OSCAR ID** | **OSCAR 7** (confirmed by the student 2026-11-20; not printed in the report). |
| **Configuration** | Motor/cable disengaged, no dampers. Springs: "small" or "medium" pair (stiffness never measured). Load on cart: 0.6 / 0.8 / 1.2 kg. Cart's own mass **not** included in `load_mass_kg`. Per-disk mass "≈250 g, from memory" (unconfirmed). |
| **Format** | 3 comment lines starting with `#`, then a CSV header and 6 rows. |
| **Input / output** | No input (free release). Output = cart position from the OSCAR position sensor. |

| Column | Units | Meaning |
|---|---|---|
| `data_source` | – | `real_OSCAR_V2_lab1` |
| `part` | – | Lab 1 part (A, B, C, D) |
| `trial_label` | – | Trial ID used in the report (A1_C1, A2, A3, B2, D1, D2) |
| `load_mass_kg` | kg | Load added to the cart (not total moving mass) |
| `springs` | – | `small` or `medium` spring pair |
| `x1_raw_mm`, `x2_raw_mm` | mm | Two consecutive peaks, **raw sensor reading measured from sensor zero, NOT from rest position** |
| `t1_s`, `t2_s` | s | Times of those peaks |
| `rest_level_mm` | mm | Settled/rest reading (`ys` in captions). Needed to remove the offset. Several are marked "approx". |
| `source_note` | – | Exactly where in the report each number came from |

**Known problems (flag them, don't fix them silently). See `docs/legacy/INPUTS.md` §6:**
- The report's ζ values used raw peaks (not peaks measured from rest), so they are **biased low**. Subtracting `rest_level_mm` gives a higher ζ.
- First peak = 41.08 mm in three runs (A1_C1, A2, A3). This is probably **sensor clipping**, so treat those first peaks as unreliable.
- **D2 conflicts:** the CSV row (50.00 / 36.32 mm at t = 5.10 s) comes from the Appendix 4 handwritten calc only. The Fig 9 **scope trace** (Lab 1 report p. 18) shows peaks
  38.58 / 22.95 / 14.336 mm near t ≈ 12.5 s (rest 7.6 mm, mean Td 0.23725 s). 50 mm also exceeds the apparent 41.08 mm sensor ceiling, so the **evidence favours the Fig 9 values**
  (recommended, pending Vince's confirmation). The CSV is left unchanged; the loader carries the Fig 9 values as the D2 alternative.
- Trial *numbering* differs between report Table 1 (600/800/1200 g) and Appendix 5 (800/1200/600 g), but **both pair the same mass with the same data**
  (600 g → 23.37, 800 g → 20.64, 1200 g → 17.49 rad/s). Resolved, so the CSV's mass column is correct.
- Release displacements from the figure captions: 800 g |x0| ≈ 51 mm and 1200 g small |x0| ≈ 51.7 mm (both subject to clipping); B2 and D1 x0 ≈ 30.1 mm. Caption periods: B2 0.2405 s, D1 0.2420 s.
- Each configuration was released only once (except 1200 g medium: B2, D1, D2), and k was never measured.
- **No time series.** The handout requires a time–displacement record and a Lab 1 overlay.

---

## lab2/ — TA idealized simulation (NOT OSCAR hardware)

**Common to all files:** source is the TA simulator HTML (`docs/reference/TA_lab2_simulator.html`), sampled
at 1 kHz, SI units, `dry_friction_enabled = 0`, no hand dragging, no contacts, single setup segment. Each
file has a quoted CSV header with 34 columns, and every data row repeats the configuration.

### lab2/partA_step/ — direct-force step (Lab 2 manual "Case A": force on cart, both springs anchored)

| File | Sim run | c (N·s/m) | Rows / duration | True ωn | True ζ | Notes |
|---|---|---|---|---|---|---|
| `partA_step_trial1_c4.csv` | 36 | 4 | 11038 / 11.04 s | 8.944 rad/s | 0.2236 (underdamped) | x_static 50 mm. Manifest expects PO 48.64 %, Td 0.721 s |
| `partA_step_trial2_c20.csv` | 37 | 20 | 9020 / 9.02 s | 8.944 rad/s | 1.118 (overdamped) | No overshoot: PO, ζ₁, ωd₁ **not applicable** |

Configuration: m = 1 kg, k1 = k2 = 40 N/m (total 80 N/m), step force F0 = 4 N at t = 1 s, x0 = v0 = 0.
**Input = force F (N), output = cart displacement x (m).** This is an X/F step. It is **not** a PWM step and not
a motor-displacement step. Trial 2 is **not a repeat** of trial 1, because c is different.

### lab2/partB_sweep/ — sinusoidal sweep (Lab 2 manual "Case C": compliant motor/cable coupling)

| File | Sim run | f (Hz) | Duration |
|---|---|---|---|
| `partB_caseC_1Hz_raw.csv` | 11 | 1 | 22.96 s |
| `partB_caseC_2Hz_raw.csv` | 19 | 2 | 9.97 s |
| `partB_caseC_3Hz_raw.csv` | 20 | 3 | 10.39 s |
| `partB_caseC_4Hz_raw.csv` | 22 | 4 | 10.10 s |
| `partB_caseC_5Hz_raw.csv` | 23 | 5 | 10.45 s |
| `partB_caseC_6Hz_raw.csv` | 24 | 6 | 10.37 s |
| `partB_caseC_sweep_summary.csv` | – | 1, 1.25, 1.5, 1.75, 2, 3, 4, 5, 6 | 9-row summary |

Configuration: m = 1 kg, k0 = 40 N/m, km = 40 N/m, c0 = 0.8 N·s/m, cm = 1.2 N·s/m, yₘ(t) = A sin(ωt) with A = 10 mm.
Engaged true values: k1 = 80 N/m, c1 = 2.0 N·s/m, ωn1 = 8.944 rad/s (1.4235 Hz), ζ1 = 0.1118.
**Input = motor-side displacement yₘ (m), output = cart displacement x (m).** The gain is **X/Yₘ in mm/mm**.
It is **not X/U**: there is no PWM data, so X/U cannot be computed from any file here.

Summary file: gain and phase relative to yₘ (negative = lag), taken from a sine fit over the last 5 cycles after
discarding ≥5 s (fit residual < 1 %). The **1.25, 1.5 and 1.75 Hz rows are summary-only and have no raw
waveform**, so never recompute them.

Summary columns: `frequency_Hz`, `reference_kind`, `input_amplitude_SI` (m), `x_min_mm`, `x_max_mm`,
`X_half_peak_to_peak_mm`, `gain` (mm/mm), `equivalent_signed_delay_s`, `unwrapped_phase_deg`, `wrapped_phase_deg`,
`sine_fit_X_mm`, `fit_relative_RMS_residual`, `window_start_s`, `window_end_s`, `samples`, plus the configuration
parameters.

### lab2/partB_force_sweep_XF/ — X/F force sweep, summary only (added 2026-11-23, decision D10)

| | |
|---|---|
| **File** | `xf_sweep_summary_transcribed.csv` (4 `#` provenance lines, header, 8 rows) |
| **Source** | Transcribed by hand from `mse 281 lab info/MSE 281 LAB 2 Data/MSE281_Lab2_Completed_Measurements(1).docx`, "Part C Frequency response" table; every value checked against the docx text. Not a byte copy of any export. |
| **Provenance** | **TA SIMULATION (not hardware)**, idealized simulator, Case A direct force on the cart. Raw runs 18–25 are **not available**. |
| **Configuration** | m = 1 kg, total k = 80 N/m, c = 4 N·s/m, Fa = 1 N, dry friction off, 1–6 Hz (8 points), five steady-state cycles each. |
| **Input / output** | Input = force F (N), output = cart displacement x. **Gain = X/F in mm/N** (not X/Yₘ, not X/U). |
| **Columns** | `data_source` (–), `frequency_Hz` (Hz), `force_amplitude_N` (N), `X_mm` (mm), `gain_mm_per_N` (mm/N), `delay_s` (s), `phase_deg` (deg, negative = lag, = −360·f·delay), `coarse_or_fine` (–) |
| **Sample rate** | n/a (summary values only) |

### Raw-file columns (Part A and Part B)

| Column | Units | Meaning |
|---|---|---|
| `data_source` | – | Always `idealized_simulation_not_OSCAR` |
| `run`, `setup_segment` | – | Simulator run number and segment |
| `mode` | – | `step` or `sinusoidal` |
| `excitation` | – | `anchor` (Part A: force on cart) or `caseC` (Part B: motor/cable coupling) |
| `time_s` | s | Time (1 ms step) |
| `phase_rad` | rad | Drive phase ωt (sinusoidal mode) |
| `reference_kind`, `reference_value_SI`, `reference_unit` | –, SI, – | The input signal: force in N (Part A) or motor displacement in m (Part B) |
| `force_N` | N | Net drive force applied to the cart by the simulator |
| `motor_displacement_m`, `motor_velocity_m_s` | m, m/s | Motor-side yₘ and ẏₘ (Part B) |
| `displacement_m`, `velocity_m_s`, `acceleration_m_s2` | m, m/s, m/s² | Cart x, ẋ, ẍ (**true** simulated values, not an accelerometer reading) |
| `mass_kg`, `k1_or_km_N_m`, `k2_or_k0_N_m`, `c_or_c0_N_s_m`, `cm_N_s_m` | SI | Model parameters. Naming depends on mode (Part A: k1, k2, c; Part B: km, k0, c0, cm) |
| `motor_amplitude_m`, `sine_force_amplitude_N`, `frequency_Hz`, `step_force_N`, `step_onset_s` | SI | Excitation settings. Fields not used in the current mode still hold slider values (e.g. `step_force_N` = 4 in Part B files), so ignore them |
| `initial_displacement_m`, `initial_velocity_m_s` | m, m/s | Initial conditions |
| `contact_count`, `hand_dragging` | – | Simulator interaction flags (all 0) |
| `dry_friction_enabled`, `dry_friction_limit_N`, `dry_friction_force_N`, `sticking` | –, N, N, – | Coulomb friction (off in every file) |

---

## Other source material (`mse 281 lab info/`, added 2026-11-20; contains student numbers, keep private)

- `MSE 281 LAB 1 Report.pdf`: source of the Lab 1 peaks, figure captions, scope screenshots (Figs 4–9) and hand calculations.
- `MSE 281 Lab 2 report.pdf`: our Lab 2 analysis of the TA simulation. It also says the real OSCAR run had **"excessive friction"**, so the TA directed simulator use.
  Appendices 1–10 are low-resolution screenshots of the *real* OSCAR Simulink scopes (PWM 40–80 calibration, PWM 50 at 2–6 Hz). They're qualitative only.
- `MSE 281 LAB 2 Data/`: original exports. **Byte-identical** to `data/lab2/` (verified with cmp), plus a copy of the TA simulator and the Lab 2 manual.
  `MSE281_Lab2_Completed_Measurements(1).docx` is an earlier sheet with an **X/F force sweep** (m 1, k 80, c 4, Fa 1 N, 1–6 Hz, 8 points; summary only, raw run_18–25 CSVs not present).
- `MSE281 lab 3 reportl.pdf` and `MSE 281 LAB 3:4 Data/`: Lab 3 RC/RL/RLC circuits (real measurements). The RC sweep (985.5 Ω, 100 nF) can optionally validate the RC-filter model form.
- Loader note: `partB_caseC_sweep_summary.csv` repeats its header and the 1 Hz row at the top, so the loader must skip the duplicate.

## Missing data (required by the handout §3)

- **Lab 1:** raw time–displacement records **do not exist** (confirmed). The Lab 1 overlay uses the measured peak points.
  The cart's own mass is not recorded, so it is identified from the 1/ωn² vs load-mass fit. Per-disk mass is irrelevant.
- **Lab 2:** no hardware data. By design, the TA simulation replaces it, so the "PWM-to-displacement FRF" row becomes the
  simulated X/Yₘ FRF and X/U is reported as "not available (no PWM in the TA simulation adaptation)".

## Adding a new file

Add a row to the relevant table with: source (hardware session/date/station, or simulator settings), OSCAR ID
and configuration, units for every column, sample rate, and which signal is the input and which is the output.
