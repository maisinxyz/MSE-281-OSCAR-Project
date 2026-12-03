function api = tab_ident(app, parentTab) %#ok<INUSL>
%TAB_IDENT  Tab 5 "System Identification" plug-in of OscarTwinApp (plan S6.7, section 11.1).
%   api = tab_ident(app, parentTab)    builds the tab; api.update() retries anything that was unavailable.
%
%   This tab only DISPLAYS results computed by analysis/ functions (CLAUDE.md rule 5). Every number comes
%   from load_lab1_peaks, fit_k_mextra, lab1_id_table, load_lab2_sim, step_metrics, load_lab2_summary,
%   lab2_xym_points, pointwise_id, frf_theory (DC gains), delta_kc and validation_table. Nothing is typed in and nothing is
%   identified here. The data are fixed files, so everything is computed once at build time; each loader is
%   wrapped in try/catch, so a missing file shows "not available: <reason>" instead of breaking the app.
%
%   Layout: one scrollable column of collapsible cards (ui_section), grey page, white cards:
%     1 Lab 1 (REAL OSCAR 7)         raw vs offset-corrected peaks and zeta; clipped rows highlighted (open)
%     2 k and extra-mass fit         fit_k_mextra with uncertainty bands and a plot of 1/wn^2 vs load
%     3 TA Part A step               step_metrics, trial 1 (c 4) and trial 2 (c 20), TA SIMULATION
%     4 TA sweep pointwise           X/F (valid) and X/Ym (Case C data: flagged, numerator zero); no X/U data
%     5 Delta k and Delta c          not reliably identifiable (delta_kc)
%     6 Section 9 table              validation_table(): configuration | method | wn | zeta | evidence | source (open)
%   The mixed-damping split and the LS fit are [EXT] and not built (REQ-first rule).
%
%   Inputs:  app (OscarTwinApp handle, not used: the data are fixed files), parentTab (uitab).
%   Returned api fields: update (handle), tables (struct of uitable handles: lab1, fit, step, pwXF, pwXYm,
%   dkc, sec9), results (analysis outputs used; field err holds the load error text per item), sec9 (the
%   struct array validation_table returned, [] when unavailable), sections (struct of ui_section handles:
%   lab1, fit, step, sweep, dkc, sec9).
%   Units: SI inside analysis outputs; the displayed columns say mm, rad/s, N/m, kg, N*s/m. Input and output
%   are named in every X/F and X/Ym table (rule 8: X/U = mm per PWM count, X/F = m per N, X/Ym = mm per mm).
%   Table variable names stay the programmatic ones; only the ColumnName headers are made readable.
%   Source: IMPLEMENTATION_PLAN.md section 11.1 (Tab 5), S6.7, S7.1; CLAUDE.md rules 5, 6, 7, 8, 9, 10.

root = fileparts(fileparts(mfilename('fullpath')));
S = ui_style();
lblReal = source_label('REAL_OSCAR7');
lblTA = source_label('TA_SIM');

% ------------------------------------------------------------------ analysis results (each guarded)
R = struct(); E = struct();
[R.L1, E.L1] = attempt(true, @() load_lab1_peaks(), '');
[R.fk, E.fk] = attempt(~isempty(R.L1), @() fit_k_mextra(R.L1), E.L1);
[R.T1, E.T1] = attempt(~isempty(R.fk), @() lab1_id_table(R.L1, R.fk), firstErr(E.L1, E.fk));
[R.partA, E.partA] = attempt(true, @() loadPartA(root), '');
[R.xf, E.xf] = attempt(true, @() loadXF(), '');
[R.xy, E.xy] = attempt(true, @() loadXYm(), '');
[R.dkc, E.dkc] = attempt(true, @() delta_kc(), '');
[R.sec9, E.sec9] = attempt(true, @() loadSec9(), '');
R.err = E;

% ------------------------------------------------------------------ page: title + collapsible cards
try parentTab.BackgroundColor = S.page; catch, end
outer = uigridlayout(parentTab, [8 1], 'RowHeight', [{30, 20}, repmat({30}, 1, 6)], 'ColumnWidth', {'1x'}, ...
    'Padding', [14 12 14 12], 'RowSpacing', 10, 'BackgroundColor', S.page);
try outer.Scrollable = 'on'; catch, end
hd = ui_style('label', outer, '<b>System identification</b>');
hd.Layout.Row = 1; hd.FontSize = S.fontL;
hh = ui_style('hint', outer, 'Computed from the lab files by the analysis functions. Each card names its data source.');
hh.Layout.Row = 2; hh.WordWrap = 'off';

tbl = struct();
secs = struct();

% ---- 1 Lab 1
sc = ui_section(outer, 3, 'Lab 1 · real OSCAR 7, free response (ζ and ωₙ per run)', true);
secs.lab1 = sc;
if ~isempty(R.T1)
    [d1, n1] = lab1Data(R);
    addNote(sc, sprintf('Source: %s. Peaks read by hand, timing resolution %.3f s. Each configuration was released once.', ...
        lblReal, R.L1.t_resolution_s), 34, 'muted', false);
    addNote(sc, sprintf(['<i>ζ</i> raw uses the peaks measured from sensor zero (as in the Lab 1 report); <i>ζ</i> corrected removes the rest level. ' ...
        'Highlighted rows have a clipped first peak (%.2f mm ceiling), which biases <i>ζ</i> low. D2 uses the Fig 9 values.'], ...
        R.L1.clip_level_mm), 50, 'warn', true);
    tbl.lab1 = addTable(sc, d1, n1, tblH(height(d1), 120), ...
        'Amplitude-dependent ζ (dry friction): one ζ per run is a summary, not a constant.');
    tintRows(tbl.lab1, find(d1.clipped), S.warnSoft);
else
    addNote(sc, unavailable('Lab 1 identification', firstErr(E.L1, E.fk, E.T1), lblReal), 50, 'warn', false);
end

% ---- 2 k and extra mass fit
sc = ui_section(outer, 4, 'Lab 1 · stiffness k and extra mass fit', false);
secs.fit = sc;
if ~isempty(R.fk)
    [d2, n2] = fitData(R);
    addNote(sc, sprintf(['Source: %s (small-spring runs %s). Least-squares fit of 1/ωₙ² = (m load + m extra)/k. ' ...
        'Band: one run''s Td moved by ±%.3f s at a time; worst case = all combinations.'], ...
        lblReal, strjoin(R.fk.used_trials, ', '), R.L1.t_resolution_s), 50, 'muted', false);
    tbl.fit = addTable(sc, d2, n2, tblH(size(d2, 1), 120), 'Bands show how far the fit moves if the time reading is off by one resolution step.');
    rg = sc.addRow(270, {'1x'});
    ax = uiaxes(rg);
    ui_style('axes', ax);
    plotFit(ax, R);
else
    addNote(sc, unavailable('k / m_extra fit', firstErr(E.L1, E.fk), lblReal), 50, 'warn', false);
end

% ---- 3 TA Part A step
sc = ui_section(outer, 5, 'Lab 2 · TA step response (Part A)', false);
secs.step = sc;
if ~isempty(R.partA)
    [d3, n3] = stepData(R);
    addNote(sc, sprintf(['Source: %s. Direct-force step (Case A: input F in N, output cart x) on a two-spring cart, not the motor-engaged OSCAR 7. ' ...
        'Overshoot, ζ and ωₙ are shown only where the step metrics say they are valid.'], lblTA), 50, 'muted', false);
    tbl.step = addTable(sc, d3, n3, tblH(size(d3, 1), 110), ...
        'Rise and settling times exist without overshoot; ζ and ωₙ do not. A monotonic response does not prove overdamping.');
else
    addNote(sc, unavailable('TA Part A step metrics', E.partA, lblTA), 50, 'warn', false);
end

% ---- 4 TA sweep pointwise
sc = ui_section(outer, 6, 'Lab 2 · TA frequency sweep, pointwise ζ and ωₙ', false);
secs.sweep = sc;
if ~isempty(R.xf)
    [d4, n4] = pwData(R.xf.SF.f_Hz, R.xf.pw, {}, 'Gain |H| (m/N)');
    addNote(sc, sprintf(['X/F sweep (input force F in N, output cart x in m). Source: %s. Valid: the cart is the 2nd-order prototype, ' ...
        'so ωₙ and ζ come out the same at every frequency (the TA setting).'], lblTA), 50, 'muted', false);
    tbl.pwXF = addTable(sc, d4, n4, tblH(height(d4), 120), 'H0 = 1/k₀. Pointwise formulas hold for the normalized 2nd-order prototype only.');
else
    addNote(sc, unavailable('X/F pointwise table', E.xf, lblTA), 50, 'warn', false);
end
if ~isempty(R.xy)
    [d5, n5] = pwData(R.xy.D.f_Hz, R.xy.pwYc, R.xy.D.method, 'Gain |H| (mm/mm)');
    addNote(sc, sprintf(['X/Ym sweep (input motor-side displacement Ym in mm, output cart x in mm). Source: %s, Case C (cable damping present). ' ...
        'FLAGGED NOT VALID: the numerator has a zero, so these numbers drift with frequency and are not identified parameters. ' ...
        'First reason: %s'], lblTA, R.xy.pwYc.reason{1}), 66, 'warn', false);
    tbl.pwXYm = addTable(sc, d5, n5, tblH(height(d5), 120), 'Not valid as parameters: every row is flagged not reliably identifiable.');
    tintRows(tbl.pwXYm, 1:height(d5), S.warnSoft);
else
    addNote(sc, unavailable('X/Ym pointwise table', E.xy, lblTA), 50, 'warn', false);
end
addNote(sc, 'No X/U (PWM to displacement) data exists, so there is no X/U table: not reliably identifiable (no PWM data).', 34, 'muted', false);

% ---- 5 Delta k and Delta c
sc = ui_section(outer, 7, 'Engaged vs disengaged · Δk and Δc', false);
secs.dkc = sc;
if ~isempty(R.dkc)
    [d6, n6] = dkcData(R);
    addNote(sc, 'Engaged minus disengaged change of OSCAR 7 stiffness and damping (handout section 9 asks for it).', 24, 'muted', false);
    tbl.dkc = addTable(sc, d6, n6, tblH(size(d6, 1), 110), 'The TA values are simulator settings, not results.');
    tintRows(tbl.dkc, 1:size(d6, 1), S.warnSoft);
    addNote(sc, ['Reason: ' R.dkc.reason ' ' R.dkc.ta_note ' (' R.dkc.ta_label ')'], 66, 'muted', false);
else
    addNote(sc, unavailable('Δk and Δc', E.dkc, lblTA), 50, 'warn', false);
end

% ---- 6 Section 9
sc = ui_section(outer, 8, '§9 · parameter comparison table', true);
secs.sec9 = sc;
[d9, n9, msg9] = sec9Table(R.sec9, E.sec9);
addNote(sc, 'Handout section 9 comparison. Identified values are results, never inputs; each row names its source.', 24, 'muted', false);
if ~isempty(msg9)
    addNote(sc, msg9, 34, 'warn', false);
end
if isempty(d9)
    h9 = 60;
else
    h9 = tblH(height(d9), 140);
end
tbl.sec9 = addTable(sc, d9, n9, h9, 'Sources: REAL OSCAR 7, TA SIMULATION, MODEL, ASSUMED or ILLUSTRATIVE.');
addNote(sc, ['[EXT] Mixed-damping split (c₀ viscous + Coulomb Fc) and LS fit are extensions, not built (REQ-first rule). ' ...
    'Comparison models: ' source_label('MODEL') ' presets built from these identified values.'], 34, 'muted', false);

api = struct('update', @update, 'tables', tbl, 'results', R, 'sec9', R.sec9, 'sections', secs);

    function update()
        % Nothing to refresh: every table is built from fixed data files (they do not depend on the last run).
    end
end

% ====================================================================== guarded loading
function [v, err] = attempt(ok, f, whyNot)
% Run f() when ok; on failure return [] and the error text (shown as "not available: ...").
v = []; err = '';
if ~ok
    err = ['depends on an item that failed to load (' whyNot ')'];
    return
end
try
    v = f();
catch ME
    v = []; err = ME.message;
end
end

function A = loadPartA(root)
% Case A direct-force step files (input F [N], output cart x [m]); step onset from the file's own settings.
dA = fullfile(root, 'data', 'lab2', 'partA_step');
files = {'partA_step_trial1_c4.csv', 'partA_step_trial2_c20.csv'};
A = struct('trial', {}, 'c', {}, 'sm', {}, 'file', {});
for i = 1:numel(files)
    L = load_lab2_sim(fullfile(dA, files{i}));
    A(i) = struct('trial', i, 'c', L.params.c_N_s_m, ...
        'sm', step_metrics(L.t_s, L.x_m, L.params.step_onset_s), 'file', files{i});
end
end

function X = loadXF()
% X/F sweep summary -> complex H [m/N] (gain and phase from the file) -> pointwise_id (same call as demo_cp3).
pA = oscar_params('ta_partA_c4');
SF = load_lab2_summary('XF');
H = SF.gain_m_per_N .* exp(1i*deg2rad(SF.phase_deg));   % assemble complex H from magnitude and phase (no physics)
Fref = frf_theory(pA, 1, 'X/F');                         % DC gain 1/k0 from frf_theory (no formula here)
X = struct('SF', SF, 'pw', pointwise_id(H, SF.w_rad_s, Fref.H0, 'X/F'));
end

function X = loadXYm()
% X/Ym points (mm/mm). Flagged ioType 'X/Ym_caseC' (data have the cm zero); 'X/Ym' kept for comparison only.
pR = oscar_params('ta_engaged_required');
D = lab2_xym_points();
Fref = frf_theory(pR, 1, 'X/Ym');                        % DC gain kc/(k0 + kc) of the required model, from frf_theory
H0 = Fref.H0;
X = struct('D', D, 'pwY', pointwise_id(D.H, D.w_rad_s, H0, 'X/Ym'), ...
    'pwYc', pointwise_id(D.H, D.w_rad_s, H0, 'X/Ym_caseC'));
end

function S = loadSec9()
% validation_table (analysis, written in plan S7.1) returns a struct array, one element per row.
if exist('validation_table', 'file') ~= 2
    S = [];
    return
end
S = validation_table();
end

% ====================================================================== page helpers
function txt = unavailable(what, why, lbl)
txt = ['Source: ' lbl '. ' what ' not available: ' why];
end

function e = firstErr(varargin)
% First non-empty error text (the root cause of a chain of dependent loads).
e = '';
for i = 1:nargin
    if ~isempty(varargin{i}), e = varargin{i}; return, end
end
end

function h = tblH(n, minH)
% Pixel height of a table with n data rows: header + rows, at least minH, at most 340 (then it scrolls).
h = min(340, max(minH, 44 + 24*n));
end

function addNote(sec, txt, h, kind, isHtml)
% One wrapped text line block inside a card. kind 'muted' (grey) or 'warn' (amber). isHtml only for static text
% with sub/italics (data-derived text is always plain, so characters like < cannot be misread as tags).
S = ui_style();
rg = sec.addRow(h, {'1x'});
if isHtml
    lb = ui_style('label', rg, txt);
    lb.FontSize = S.fontS; lb.WordWrap = 'on';
else
    lb = ui_style('hint', rg, txt);
end
lb.VerticalAlignment = 'top';
if strcmp(kind, 'warn'), lb.FontColor = S.warn; else, lb.FontColor = S.muted; end
end

function t = addTable(sec, data, names, h, tip)
% Striped, borderless-looking uitable filling a card row. Data keeps its programmatic variable names.
S = ui_style();
rg = sec.addRow(h, {'1x'});
t = uitable(rg, 'Data', data, 'ColumnName', names, 'RowName', {});
t.FontSize = S.fontS;
try t.RowStriping = 'on'; catch, end
try t.BackgroundColor = [1 1 1; 0.955 0.965 0.98]; catch, end
try t.ForegroundColor = S.ink; catch, end
try t.ColumnWidth = colWidths(data, names); catch, end
try t.Tooltip = tip; catch, end
end

function tintRows(t, rows, color)
% Highlight whole rows (clipped runs, not-valid data) with a soft background.
if isempty(rows), return, end
try
    addStyle(t, uistyle('BackgroundColor', color), 'row', rows(:)');
catch
    % styling is cosmetic only; the flag text columns carry the same information
end
end

function w = colWidths(data, names)
% Width from the longest of header and content, capped; long text columns stay wide.
n = numel(names);
w = cell(1, n);
for j = 1:n
    L = 8;
    try
        if istable(data), col = data.(j); else, col = data(:, j); end
        if islogical(col)
            L = 6;
        elseif isnumeric(col)
            L = 8;
        else
            s = string(col);
            if ~isempty(s), L = max(strlength(s), [], 'omitnan'); end
        end
    catch
        L = 14;
    end
    L = max([L, strlength(string(names{j}))*0.9]);
    w{j} = max(72, min(round(7*L)+14, 460));
end
end

% ====================================================================== table contents
function [d, names] = lab1Data(R)
% Per run: peaks raw / corrected as text, numeric zeta, wd, wn columns taken from lab1_id_table.
% names = programmatic variable names (tests read them); the headers shown to the user are set in colNames below.
T = R.T1;
names = {'trial', 'load_kg', 'springs', 'peaks_raw_mm', 'rest_mm', 'peaks_corr_mm', 'Td_s', 'wd_rad_s', ...
    'zeta_raw', 'zeta_corr', 'wn_raw_rad_s', 'wn_corr_rad_s', 'clipped', 'rest_approx', 'flags'};
n = height(T);
pr = cell(n, 1); pc = cell(n, 1); rest = zeros(n, 1);
clipped = false(n, 1); approx = false(n, 1);
for i = 1:n
    tr = R.L1.trials(strcmp({R.L1.trials.label}, T.trial{i}));
    pr{i} = strtrim(sprintf('%.2f ', tr.peaks_raw_mm));
    pc{i} = strtrim(sprintf('%.2f ', tr.peaks_corr_mm));
    rest(i) = tr.rest_mm; clipped(i) = tr.clipped; approx(i) = tr.rest_approx;
end
d = table(T.trial, T.load_kg, T.springs, pr, rest, pc, T.Td_s, T.wd_rad_s, T.zeta_raw, T.zeta_corr, ...
    T.wn_raw_rad_s, T.wn_corr_rad_s, clipped, approx, T.flags, 'VariableNames', names);
% the display headers replace the variable names in the uitable (the Data table keeps its variable names)
names = {'Run', 'Load (kg)', 'Springs', 'Raw peaks (mm)', 'Rest level (mm)', 'Corrected peaks (mm)', ...
    'Period Td (s)', 'Damped freq. (rad/s)', 'ζ raw', 'ζ corrected', 'ωₙ raw (rad/s)', 'ωₙ corrected (rad/s)', ...
    'Clipped peak', 'Rest approx.', 'Flags'};
end

function [d, names] = fitData(R)
fk = R.fk;
names = {'Quantity', 'Value', 'Units', 'Band, one run at a time', 'Band, worst case', 'Two-point fits (range)', 'Note'};
rng2 = @(v) sprintf('%.3f to %.3f', min(v), max(v));
d = { ...
    'k, small-spring pair', fk.k_small, 'N/m', rng2(fk.k_band), rng2(fk.k_band_worst), rng2(fk.two_point.k), 'REAL OSCAR 7, offset-corrected ζ'; ...
    'm extra (cart + fixtures)', fk.m_extra, 'kg', rng2(fk.m_extra_band), rng2(fk.m_extra_band_worst), rng2(fk.two_point.m_extra), 'three runs, two parameters'; ...
    ['k₀ medium (' fk.medium_trial ', 1.2 kg load)'], fk.k0_medium, 'N/m', rng2(fk.k0_band), rng2(fk.k0_band_worst), '-', 'uses fitted m extra'; ...
    ['ωₙ medium (' fk.medium_trial ')'], fk.wn_medium, 'rad/s', '-', '-', '-', 'offset-corrected'; ...
    ['ζ medium (' fk.medium_trial ')'], fk.zeta_medium, '-', '-', '-', '-', 'offset-corrected, amplitude-dependent'};
end

function plotFit(ax, R)
% Plots the runs and the straight line returned by fit_k_mextra (slope 1/k_small, intercept m_extra/k_small).
S = ui_style();
fk = R.fk; pr = fk.per_run;
hold(ax, 'on'); grid(ax, 'on');
y = 1 ./ pr.wn_corr_rad_s.^2;
plot(ax, pr.load_kg, y, 'o', 'MarkerFaceColor', S.data, 'MarkerEdgeColor', S.data, ...
    'DisplayName', ['runs (' source_label('REAL_OSCAR7') ')']);
xl = [0, max(pr.load_kg)*1.1];
plot(ax, xl, (xl + fk.m_extra)/fk.k_small, '-', 'Color', S.accent, 'LineWidth', 1.6, 'DisplayName', 'least-squares fit');
xlabel(ax, 'load mass (kg)'); ylabel(ax, '1/\omega_n^2 (s^2/rad^2)');
title(ax, ['1/\omega_n^2 vs load, small springs  [' source_label('REAL_OSCAR7') ']'], 'FontSize', S.fontS);
legend(ax, 'Location', 'northwest');
end

function [d, names] = stepData(R)
names = {'Trial', 'Damper c (N·s/m)', 'Source', 'Overshoot (%)', 'Peak time (s)', 'Period Td (s)', 'ζ', 'ωₙ (rad/s)', ...
    'Rise 10–90% (s)', 'Settling 2% (s)', 'Note'};
n = numel(R.partA);
d = cell(n, numel(names));
for i = 1:n
    sm = R.partA(i).sm;
    note = strjoin(sm.reason, '; ');
    if sm.applicable.PO
        po = sm.PO; tp = sm.tp; td = sm.Td; z = sm.zeta1; wn = sm.wn1;
    else
        po = NaN; tp = NaN; td = NaN; z = NaN; wn = NaN;
        if isempty(note), note = 'Overshoot, ζ and ωₙ not applicable'; end
    end
    d(i, :) = {i, R.partA(i).c, source_label('TA_SIM'), po, tp, td, z, wn, sm.rise_10_90, sm.settling_2pct, note};
end
end

function [d, names] = pwData(f_Hz, pw, method, gainName)
% Data table keeps the programmatic variable names; the returned names are the headers shown.
vn = {'f_Hz', 'M', 'phase_deg', 'one_minus_a', 'wn_rad_s', 'zeta', 'note'};
n = numel(f_Hz);
note = cell(n, 1);
for i = 1:n
    note{i} = pw.reason{i};
    if ~isempty(method), note{i} = strtrim([note{i} ' | ' method{i}]); end
end
d = table(f_Hz(:), pw.M(:), pw.phi_deg(:), pw.one_minus_a(:), pw.wn(:), pw.zeta(:), note, 'VariableNames', vn);
names = {'Frequency (Hz)', gainName, 'Phase (°)', '1 − a', 'ωₙ (rad/s)', 'ζ', 'Note'};
end

function [d, names] = dkcData(R)
names = {'Quantity', 'Units', 'OSCAR 7 value', 'Status', 'TA setting (reference only)'};
k = R.dkc;
ta = [k.ta_setting_dk, k.ta_setting_dc];
d = cell(2, 5);
for i = 1:2
    d(i, :) = {k.quantity{i}, k.units{i}, 'not reliably identifiable', k.status, ...
        sprintf('%g %s (%s, setting not result)', ta(i), k.units{i}, k.ta_label)};
end
end

function [d, names, msg] = sec9Table(S, err)
% Section 9 table = struct2table of validation_table's rows (selected text columns only).
% Variable names are kept in Data (tests compare them); the headers shown are the readable names returned.
vn = {'configuration', 'method', 'wn_text', 'zeta_text', 'evidence', 'source'};
names = {'Configuration', 'Method', 'ωₙ', 'ζ', 'Evidence', 'Source'};
d = cell(0, numel(names));
msg = '';
if isempty(S)
    if exist('validation_table', 'file') ~= 2
        msg = '§9 table: validation_table not available';
    elseif ~isempty(err)
        msg = ['§9 table: validation_table failed: ' err];
    else
        msg = '§9 table: validation_table returned no rows';
    end
    return
end
try
    T = struct2table(S(:));
    d = T(:, vn);
catch ME
    msg = ['§9 table: validation_table output not in the expected format: ' ME.message];
end
end
