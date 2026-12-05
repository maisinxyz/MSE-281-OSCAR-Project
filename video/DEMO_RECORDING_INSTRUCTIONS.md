# App demo recording: instructions for Claude (run on Vince's Mac)

**Goal:** produce `video/app_demo_final.mp4`: a **1920×1080, 30 fps, silent** screen recording of the OSCAR 7 digital-twin
MATLAB app, **between 1:40 and 1:45 long** (never over 1:45). It shows every feature with natural, human-looking cursor
movement and short zoom-ins on important clicks. Vince records his voice-over on top afterwards (section 8).

**Do not try to click through the app live with computer-use actions.** Screenshot → think → click takes seconds per step,
so the timing would be wrong, and the cursor would jump instead of glide. Use the pipeline instead:

1. **Calibrate:** find on-screen coordinates of every target.
2. **Driver script:** replays the clicks on a fixed timeline with human-like cursor motion and logs every event.
3. **Record:** capture the screen while the driver runs.
4. **Post-process:** add the zoom-ins from the event log, trim, and export.
5. **Verify:** check the result before handing it to Vince.

All helper files live in `video/`. **This folder is not part of the course submission** (the submission must contain no
Python). Never edit anything in `app/`, `models/`, `analysis/`, `data/` or `tests/`.

---

## 0. One-time setup

1. **Tools:**
   ```
   python3 -m pip install --user pyautogui pynput
   brew install ffmpeg          # if `ffmpeg -version` fails
   ```
2. **Permissions.** Give the app that runs the scripts (Terminal / iTerm / Claude) both of these in System Settings →
   Privacy & Security, then restart that app:
   - **Accessibility** (for the mouse and keyboard)
   - **Screen Recording**
3. **Retina displays.** pyautogui works in **points**, while screenshots are in **pixels** (2× on Retina). Convert every
   coordinate taken from a screenshot to points before using it. Check the factor with `pyautogui.size()` against the
   screenshot size.
4. **Fail-safe.** Keep `pyautogui.FAILSAFE = True`: slamming the mouse into a screen corner aborts the run. Set
   `pyautogui.PAUSE = 0`, because the driver handles all timing itself.

## 1. Clean stage (do before calibration and before every take)

1. **Distractions.**
   - **Do Not Disturb:** Control Center → Focus → Do Not Disturb.
   - **Dock:** hide it with ⌥⌘D.
   - **Other windows:** quit or hide everything except MATLAB (⌥⌘H while MATLAB is front).
2. **Open the app.** In MATLAB:
   ```matlab
   cd('~/Projects/OSCAR Digital Twin'); startup_oscar; close all force; app = OscarTwinApp;
   ```
   Wait until the first example animation finishes, which takes about 3 s.
3. **Window size.**
   - Make the app window fill the screen with **⌥-click on the green button**. Do NOT use real macOS full screen, which
     moves the window to another Space.
   - Put the MATLAB command window behind it.
4. **Preload the lab data.**
   - Go to the **Lab Data** tab.
   - In the top dropdown pick **"Part A force step, trial 1 (c4)"**, then click **Load**.
   - Go back to the **Simulate** tab.
   - **Do this by hand** (with computer-use clicks), not in the recorded take.
5. **Set the starting state** (computer-use clicks are fine here; this is not recorded):
   - **Simulate tab:** the sidebar is scrolled to the top.
   - **Cards:** **Examples**, **System** and **Input** are open; **Cart parameters**, **Friction** and **Accelerometer**
     are closed. Click card headers to toggle them (▾ = open, ▸ = closed). Closing the Accelerometer card keeps the
     Friction header visible without scrolling.
   - **Speed:** the dropdown under the animation shows **1× speed**.
6. **Cursor.** Park the mouse over the empty area right of the animation.

## 2. Calibration (computer use, not recorded)

Take a full screenshot of each state below and record the **centre point in screen points** of each target into
`video/targets.json` (`{"name": [x, y], ...}`). Also record the **size** of small targets (w, h), which the
landing-offset rule needs.

To get coordinates inside dropdown lists, open the dropdown, screenshot, note the item, then press Esc. Because the app
changes as you click, calibrate **in timeline order**: perform each step by hand, screenshot, record the targets for the
next step, and continue. Then reset with step 1.2 to 1.5.

**Targets:**

| name | where |
|---|---|
| `ex_under`, `ex_crit`, `ex_over` | Examples card buttons |
| `model_dd`, `model_full`, `model_cart` | System → Model dropdown; items "Cart + accelerometer + RC filter" and "Cart" |
| `setup_dd`, `setup_ta_eng`, `setup_partA` | Cart setup dropdown; items "TA cart · motor engaged (required model)" and "TA cart · Part A, c = 4 N·s/m" |
| `motor_switch` | the Disengaged/Engaged slider switch |
| `input_dd`, `in_step_ym`, `in_step_F` | Input dropdown; "Step in motor position yₘ" and "Step force F" (F appears only after the Part A setup is loaded) |
| `f_amp`, `f_ts`, `f_x0`, `f_dur` | numeric fields: Step size, Step starts at, Start position x₀, Duration |
| `run_btn`, `stop_btn` | ▶ Run and ■ Stop (top right) |
| `cards_row` | the value cards row (Time, Position, Velocity, …): its left, centre and right points |
| `slider_track` | time slider under the animation: left end and right end |
| `fric_hdr`, `fric_on`, `fric_model_dd`, `fric_coulomb` | Friction card header, "Include friction" checkbox, Friction model dropdown, item "Coulomb with sticking (extension)" |
| `anim_area` | middle of the animation |
| `plot_area` | middle of the position plot |
| `tab_sim`, `tab_time`, `tab_frf`, `tab_splane`, `tab_ident`, `tab_data` | the six tabs |
| `time_plot_top`, `time_plot_bottom` | Time Response tab: the top plot (x) and the bottom plot (accelerations / sensor) |
| `cmp_dd`, `cmp_partA` | Time Response → "Compare with data" dropdown; item "Part A force step, trial 1 …" |
| `rmse_banner` | the RMSE text that appears after choosing the dataset |
| `frf_freq_field` | Frequency Response → "Selected frequency" number box |
| `frf_readout` | the "Selected point" card (centre) |
| `frf_diamond` | one orange data diamond on the magnitude plot, e.g. the 1.25 Hz point |
| `splane_plot` | s-Plane plot centre |
| `ident_scroll` | a point inside the Identification page, for scrolling |
| `data_list` | Lab Data tab, the loaded-dataset list |

**Also measure (dry run):** how long each **▶ Run** takes from click until the animation starts. ode45 plus the redraw is
usually 0.3–1.5 s, and the first run is slower. Store these as `run_latency` and size the timeline waits to fit.

## 3. Human-like cursor motion (the driver must do all of this)

Never move in a straight line at constant speed. For every move from P0 to target T:

1. **Landing point.** Do not aim at the exact centre. Use `T + N(0, σ)` with σ = 12 % of the target's width/height
   (clamped to stay inside the target, 3 px minimum margin).
2. **Path.** A cubic Bézier from P0 to the landing point. Its two control points sit at 25–40 % and 60–80 % along the
   line, pushed sideways (perpendicular) by a random 5–20 % of the distance, both to the same side most of the time. This
   gives a natural arc.
3. **Duration** (Fitts-like): `0.28 + 0.11·log2(1 + D/W)` seconds, × random 0.85–1.2, where D is distance and W is target
   width. Clamp to 0.25–1.1 s.
4. **Speed profile.** Minimum-jerk easing `s = 10τ³ − 15τ⁴ + 6τ⁵`. Sample at about 120 Hz with `pyautogui.moveTo(x, y)`
   (no duration argument) and `time.sleep` between samples.
5. **Tremor.** Add smoothed noise to every sample: a low-pass-filtered random walk, amplitude 0.6–1.5 pt, so it never
   looks like a pixel-perfect line. Not white noise.
6. **Overshoot.** On moves longer than 300 pt, 35 % of the time overshoot by 4–10 pt along the direction of travel,
   pause 60–120 ms, then make a short corrective move (0.12–0.2 s) back to the landing point.
7. **Before a click.** Hover 150–350 ms (the user "reads" the button). Mouse down, hold 60–110 ms, mouse up.
8. **Idle drift.** While waiting (animations, narration gaps), drift slowly: every 0.6–1.4 s move 2–12 pt in a random
   direction over 0.3–0.6 s with the same easing. Never freeze completely for more than 1.5 s, and never wander far.
9. **Reading moves.** Where the timeline says "hover along", move in 3–5 short hops (60–200 pt each) across the area,
   with 200–500 ms pauses, like eyes following the pointer.
10. **Typing into a number field.** Click the field, then ⌘A (select all). Wait 80–150 ms, then type each character with
    a 70–170 ms gap (pyautogui `write` with per-character random sleeps), wait 100–200 ms, and press Return.
11. **Dropdown choice.** Click the dropdown. Wait 250–400 ms for the list to open. Move to the item, which is a short arc.
    Hover 150–250 ms, then click.
12. **Slider drag.** mouseDown on the slider thumb. Move along the track with the same path model but slower (0.8–1.2 s).
    Include one reversal, then mouseUp.
13. **Scrolling.** Use `pyautogui.scroll` in 4–8 small ticks with 40–90 ms gaps, not one big jump.
14. **Randomness.** Use a fixed random seed per take (`random.seed(take_number)`), so a good take can be reproduced.

**Event log.** For every click, type, drag and scroll, the driver appends `{"t": seconds_since_record_start, "kind": ...,
"x": ..., "y": ..., "zoom": true/false}` to `video/events.json`. Use the time of mouse-down, in points. The zoom pass
reads this log.

## 4. The timeline (raw take ≈ 1:42)

`t` = seconds after recording starts. "Z" = add a zoom-in at this event (section 6). Waits for animations already include
the measured `run_latency`; if the dry run measured more, shorten the **idle/hover** steps, never the clicks.

| t (s) | Action | Z |
|---|---|---|
| 0.0 | Recording starts. Cursor parked right of the animation; idle drift | |
| 2.0 | Move to `ex_under`, click **Underdamped** | Z |
| 2.5–5.5 | Animation plays (2 s). Small idle drift near the animation | |
| 6.0 | Click **Critical** | |
| 6.5–9.5 | Animation plays | |
| 10.0 | Click **Overdamped** | |
| 10.5–13.5 | Animation plays | |
| 14.0–17.5 | Hover along `plot_area` (3 hops), following the curve | |
| 18.0 | `model_dd` → choose **"Cart + accelerometer + RC filter"** | Z |
| 21.0 | `setup_dd` → choose **"TA cart · motor engaged (required model)"** | |
| 24.0 | Click `motor_switch` → **Engaged** (skip if the setup already switched it; check in calibration) | Z |
| 26.0 | `input_dd` → choose **"Step in motor position yₘ"** | |
| 29.0 | Type **0** into `f_x0` (start position) | |
| 31.5 | Type **4** into `f_dur` (duration). Step size stays **10** mm and step start **0.1** s (confirm in calibration) | |
| 34.0 | Click **▶ Run** | Z |
| 34.5–39.5 | Engaged step animates (4 s). Cursor drifts down toward the value cards | |
| 40.0–44.0 | Hover across `cards_row` left → right (4 hops: Position, Acceleration, Sensor â, Filter vf) | Z (wide zoom on cards, 3 s) |
| 44.5 | Drag the slider thumb from the right end back to about 25 %, then forward to about 70 % (≈1.5 s) | |
| 47.0 | Click `fric_hdr` (open the Friction card) | |
| 48.5 | Click `fric_on` (**Include friction**) | Z |
| 50.0 | `fric_model_dd` → **"Coulomb with sticking (extension)"** | |
| 53.0 | Click **▶ Run** | |
| 53.5–58.0 | Animates. At about 57.5 hover the **Position** card (it ends slightly off 5 mm) | Z (on the Position card) |
| 59.0 | Click `tab_time` (**Time Response**) | |
| 60.0–65.0 | Hover along `time_plot_bottom` (true ẍ, â, v_f), 4 hops | |
| 65.5 | Click `tab_sim` | |
| 67.0 | `setup_dd` → choose **"TA cart · Part A, c = 4 N·s/m"** (motor link switches to Disengaged on its own) | |
| 70.0 | `input_dd` → choose **"Step force F"** | |
| 72.5 | Type **4** into `f_amp` | |
| 75.0 | Type **1** into `f_ts` | |
| 77.5 | Type **12** into `f_dur` | |
| 80.0 | Click **▶ Run** | |
| 82.5 | Click **■ Stop** (the plot is already drawn; this skips the 12 s animation) | |
| 83.5 | Click `tab_time` | |
| 85.0 | `cmp_dd` → choose **"Part A force step, trial 1 …"** | Z |
| 87.5–90.0 | Hover over `rmse_banner`, then over the overlaid curves | Z (on the RMSE text) |
| 90.5 | Click `tab_frf` (**Frequency Response**) | |
| 91.5 | Type **1.4235** into `frf_freq_field` | Z |
| 94.5–96.5 | Hover across `frf_readout` (ωₙ and ζ tiles) | Z (wide, on readout) |
| 97.0 | Click `frf_diamond` (a data point) | |
| 98.5 | Click `tab_splane`; hover the poles briefly | |
| 100.0 | Click `tab_ident`; scroll down in 6 small ticks to the §9 table | |
| 102.5 | Click `tab_data`; hover over `data_list` | |
| 104.0 | Stop recording | |

If the dry run shows a step needs more time (slow ode45, dropdown lag), take it from the hover windows (14–17.5,
40–44, 60–65, 94.5–96.5). **The total must stay ≤ 105 s.**

## 5. Recording

1. Build `video/demo_driver.py`. It takes `video/targets.json` and implements sections 3 and 4.
   - Write `video/events.json` as it runs.
   - At start: activate the MATLAB app window (click once on an empty spot of the app header *before* recording
     begins), then wait 1 s.
2. Record the main display with ffmpeg, started by the driver itself so the clocks match:
   ```
   ffmpeg -f avfoundation -capture_cursor 1 -framerate 30 -i "<screen index>:none" -t 106 -c:v libx264 -preset veryfast -crf 18 video/raw_take<N>.mp4
   ```
   - **Screen index:** find it with `ffmpeg -f avfoundation -list_devices true -i ""`.
   - **Clock:** the driver records `t0` the moment ffmpeg prints its first frame, or simply starts ffmpeg, sleeps 1.0 s,
     and treats that as t = 0. Log this offset in `events.json` as `"record_offset"`.
   - **Fallback:** if ffmpeg capture fails, use `screencapture -v -C -V 106 video/raw_take<N>.mov`.
3. **Dry run first** without recording (`--no-record`). Watch for wrong targets, menus that didn't open, or fields that
   didn't take a value. Fix the targets and timing, reset the stage (section 1), then do the real take.

## 6. Zoom-ins (post-processing, `video/make_final.py`)

For each event with `zoom: true`, create a smooth punch-in:

- **Shape:**
  - zoom in over 0.35 s, ending at the event time
  - hold 0.6–1.0 s (for "wide" zooms on cards and readout, hold 2.5–3 s)
  - zoom out over 0.45 s
  - minimum-jerk easing both ways
- **Zoom level:** 1.8× for buttons and fields, 1.35× for "wide" zooms (cards row, FRF readout).
- **Centre:** the event point converted to video pixels. Clamp it so the crop never leaves the frame. Pan smoothly if
  two zooms are close together.
- **Spacing:** zooms must not overlap. If two are less than 1.6 s apart, drop the second.
- **Implementation:** ffmpeg `zoompan` with `d=1:fps=30:s=1920x1080` and per-frame expressions on `it` (input time) for
  `z`, `x` and `y`. Or crop frames per segment and concat. Generate the expression strings from `events.json`; do not
  hand-write them.
- **Output:**
  - scale and letterbox to **1920×1080**, 30 fps, H.264, `-movflags +faststart`
  - no audio track (Vince adds voice later)
  - trim to start 0.5 s before the first click and end at the last event + 1.5 s
  - **Final length 100–105 s.** If longer, speed the hover-only segments up slightly (`setpts`); never cut a click.

## 7. Verify before handing over

1. `ffprobe` the result: the duration must be **≤ 105.0 s** and the resolution 1920×1080.
2. Extract a frame every 5 s plus one at each zoom peak (`ffmpeg -ss T -i … -frames:v 1`) and look at them. Check:
   - the right tab and setting is visible at each step
   - the run results appear: the engaged step settles at about 5 mm; the Part A overlay shows an RMSE; the FRF readout
     shows ωₙ ≈ 8.94 rad/s and ζ ≈ 0.224
   - no menus are left open and no stray windows or notifications appear
   - the zooms are centred on the clicked thing
3. Watch it once at 1× (or tell Vince to). Cursor motion should look like a person: curved, slightly uneven, small
   overshoots, never teleporting.
4. Tell Vince:
   - the final file path and duration
   - any step that didn't work, and the frame times for the narration (section 8)

## 8. Narration cue sheet (for Vince's voice-over)

Vince records after watching the final cut, in iMovie / QuickTime, or with the group on Zoom while playing it. One short
line per cue:

| ≈ t | Say |
|---|---|
| 0–14 | "This is our app. The three examples show underdamped, critically damped and overdamped motion of the cart." |
| 18–34 | "Now the full twin with the motor engaged through the cable spring k_c. We step the motor by 10 mm." |
| 35–47 | "The cart settles at 5 mm. These cards show position, true acceleration, the virtual accelerometer and the filtered voltage, all with units. You can scrub through the run." |
| 47–58 | "Turning on dry friction, the cart now sticks slightly off 5 mm." |
| 59–65 | "The Time Response tab shows true acceleration, the sensor reading and the filtered signal." |
| 67–90 | "Next, the Lab 2 step: we run the same force step and overlay the data; the RMSE is tiny." |
| 90–98 | "On the Frequency Response tab, selecting the natural frequency gives ωₙ = 8.94 rad/s and ζ = 0.224, matching the data points." |
| 98–105 | "Finally, the s-plane poles, our identification tables, and data import and export." |

## 9. If something goes wrong

- **A dropdown item is off-screen or the list opens upward:** re-calibrate that item with the list open.
- **A number field didn't change:** the click landed on the label. Aim at the field's left-centre, and add ⌘A before
  typing.
- **The app froze or a run errored:** stop and reset the stage (section 1). Run the failing step by hand in MATLAB to see
  the error, and tell Vince. Do not change project code.
- **Timing drifts take to take:** measure `run_latency` again and adjust the waits.
- Keep the best take's `targets.json`, `events.json` and seed, so it can be re-rendered.
