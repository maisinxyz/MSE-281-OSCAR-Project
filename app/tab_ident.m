function api = tab_ident(app, parentTab) %#ok<INUSL>
%TAB_IDENT  Tab 5 "System Identification" plug-in of OscarTwinApp (plan S6.7, section 11.1).
%   api = tab_ident(app, parentTab)    builds the tab; api.update() retries anything that was unavailable.
%
%   This tab only DISPLAYS results computed by analysis/ functions (CLAUDE.md rule 5). Every number comes
%   from load_lab1_peaks, fit_k_mextra, lab1_id_table, load_lab2_sim, step_metrics, load_lab2_summary,
%   lab2_xym_points, pointwise_id, delta_kc and validation_table. Nothing is typed in and nothing is
%   identified here. The data are fixed files, so everything is computed once at build time; each loader is
%   wrapped in try/catch, so a missing file shows "not available: <reason>" instead of breaking the app.
%
%   Sub-tabs (each: a source-label line, then a uitable):
%     1 Lab 1 (REAL OSCAR 7)      raw vs offset-corrected peaks and zeta, clipped / D2 flags
%     2 k / m_extra fit           fit_k_mextra with uncertainty bands, plot of 1/wn^2 vs load
%     3 TA Part A step            step_metrics, trial 1 (c 4) and trial 2 (c 20), TA SIMULATION
%     4 TA sweep pointwise        X/F (valid) and X/Ym (Case C data: flagged, numerator zero); no X/U data
%     5 Delta k / Delta c         not reliably identifiable (delta_kc)
%     6 Section 9 table           validation_table(): configuration | method | wn | zeta | evidence | source
%   The mixed-damping split and the LS fit are [EXT] and not built (REQ-first rule).
%
%   Inputs:  app (OscarTwinApp handle, not used: the data are fixed files), parentTab (uitab).
%   Returned api fields: update (handle), tables (struct of uitable handles: lab1, fit, step, pwXF, pwXYm,
%   dkc, sec9), results (analysis outputs used; field err holds the load error text per item), sec9 (the
%   struct array validation_table returned, [] when unavailable).
%   Units: SI inside analysis outputs; the displayed columns say mm, rad/s, N/m, kg, N*s/m. Input and output
%   are named in every X/F and X/Ym table (rule 8: X/U = mm per PWM count, X/F = m per N, X/Ym = mm per mm).
%   Source: IMPLEMENTATION_PLAN.md section 11.1 (Tab 5), S6.7, S7.1; CLAUDE.md rules 5, 6, 7, 8, 9, 10.

root = fileparts(fileparts(mfilename('fullpath')));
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

% ------------------------------------------------------------------ layout
outer = uigridlayout(parentTab, [1 1], 'Padding', 4);
tg = uitabgroup(outer);
ttl = {'1 Lab 1 (REAL OSCAR 7)', '2 k / m_extra fit', '3 TA Part A step', ...
    '4 TA sweep pointwise', '5 Delta k / Delta c', '6 Section 9 table'};
tabs = cell(1, 6);
for i = 1:6
    tabs{i} = uitab(tg, 'Title', ttl{i});
end
tbl = struct();

% ---- 1 Lab 1
if ~isempty(R.T1)
    [d1, n1] = lab1Data(R);
    spec = [rowText(['Source: ' lblReal '. Peaks hand-transcribed; timing resolution ' ...
        sprintf('%.3f s', R.L1.t_resolution_s) '. RAW = measured from sensor zero (what the Lab 1 report used, zeta biased low). ' ...
        sprintf('CORRECTED = rest level removed. Clipped first peaks (%.2f mm ceiling) bias zeta low; D2 uses the Fig 9 values.', R.L1.clip_level_mm)], 62); ...
        rowTable('lab1', d1, n1, '1x'); ...
        rowText(['Lab 1 numbers come from lab1_id_table / log_decrement. Each configuration was released once. ' ...
        'Amplitude-dependent zeta (dry friction) means one zeta per run is a summary, not a constant.'], 40)];
else
    spec = unavailable('Lab 1 identification', firstErr(E.L1, E.fk, E.T1), lblReal);
end
tbl = buildPage(tabs{1}, spec, tbl);

% ---- 2 k / m_extra fit
if ~isempty(R.fk)
    [d2, n2] = fitData(R);
    spec = [rowText(['Source: ' lblReal ' (small-spring runs ' strjoin(R.fk.used_trials, ', ') '). Fit of 1/wn^2 = (m_load + m_extra)/k, ' ...
        'least squares. Band: one run''s Td moved by +/-' sprintf('%.3f', R.L1.t_resolution_s) ' s at a time; worst case = all combinations.'], 48); ...
        rowTable('fit', d2, n2, 150); ...
        rowPlot(@(ax) plotFit(ax, R), '1x')];
else
    spec = unavailable('k / m_extra fit', firstErr(E.L1, E.fk), lblReal);
end
tbl = buildPage(tabs{2}, spec, tbl);

% ---- 3 TA Part A
if ~isempty(R.partA)
    [d3, n3] = stepData(R);
    spec = [rowText(['Source: ' lblTA '. Part A is a direct-force step (Case A, input F [N], output cart x) on a two-spring cart, ' ...
        'NOT the motor-engaged OSCAR 7. PO, zeta and wn are reported only where step_metrics says they are valid.'], 48); ...
        rowTable('step', d3, n3, 110); ...
        rowText('Rise and settling times exist without overshoot; zeta and wn do not. A monotonic response does not prove overdamping.', 40)];
else
    spec = unavailable('TA Part A step metrics', E.partA, lblTA);
end
tbl = buildPage(tabs{3}, spec, tbl);

% ---- 4 TA sweep pointwise
if ~isempty(R.xf)
    [d4, n4] = pwData(R.xf.SF.f_Hz, R.xf.pw, {});
    spec = [rowText(['X/F sweep (input force F [N], output cart x [m]). Source: ' lblTA '. H0 = 1/k0. Valid: the cart is the ' ...
        '2nd-order prototype, so wn and zeta come out the same at every frequency (the TA setting).'], 48); ...
        rowTable('pwXF', d4, n4, '1x')];
else
    spec = unavailable('X/F pointwise table', E.xf, lblTA);
end
if ~isempty(R.xy)
    [d5, n5] = pwData(R.xy.D.f_Hz, R.xy.pwYc, R.xy.D.method);
    spec = [spec; rowText(['X/Ym sweep (input motor-side displacement Ym [mm], output cart x [mm], gain mm/mm). Source: ' lblTA ' (Case C, cable damping cm present). ' ...
        'FLAGGED NOT VALID: the numerator (cm s + kc) has a zero, so these pointwise numbers drift with frequency and are NOT identified parameters. ' ...
        'First reason: ' R.xy.pwYc.reason{1}], 62); ...
        rowTable('pwXYm', d5, n5, '1x')];
else
    spec = [spec; unavailable('X/Ym pointwise table', E.xy, lblTA)];
end
spec = [spec; rowText('No X/U (PWM to displacement) data exists, so no X/U pointwise table: not reliably identifiable (no PWM data).', 28)];
tbl = buildPage(tabs{4}, spec, tbl);

% ---- 5 Delta k / Delta c
if ~isempty(R.dkc)
    [d6, n6] = dkcData(R);
    spec = [rowText('Engaged minus disengaged change of OSCAR 7 stiffness and damping (handout section 9 asks for it).', 28); ...
        rowTable('dkc', d6, n6, 120); ...
        rowText(['Reason: ' R.dkc.reason ' ' R.dkc.ta_note ' (' R.dkc.ta_label ')'], 80)];
else
    spec = unavailable('Delta k / Delta c', E.dkc, lblTA);
end
tbl = buildPage(tabs{5}, spec, tbl);

% ---- 6 Section 9
[d9, n9, msg9] = sec9Table(R.sec9, E.sec9);
spec = rowText(['Handout section 9 comparison, from analysis/validation_table.m: identified values are results, never inputs. ' ...
    'Each row names its source (REAL OSCAR 7 / TA SIMULATION / MODEL / ASSUMED / ILLUSTRATIVE).'], 48);
if ~isempty(msg9)
    spec = [spec; rowText(msg9, 28)];
end
spec = [spec; rowTable('sec9', d9, n9, '1x'); ...
    rowText(['[EXT] Mixed-damping split (c0 viscous + Coulomb Fc) and LS fit: EXT, not built (REQ-first rule). ' ...
    'Models used for comparison: ' source_label('MODEL') ' presets built from these identified values.'], 40)];
tbl = buildPage(tabs{6}, spec, tbl);

api = struct('update', @update, 'tables', tbl, 'results', R, 'sec9', R.sec9);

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
X = struct('SF', SF, 'pw', pointwise_id(H, SF.w_rad_s, 1/pA.k0, 'X/F'));
end

function X = loadXYm()
% X/Ym points (mm/mm). Flagged ioType 'X/Ym_caseC' (data have the cm zero); 'X/Ym' kept for comparison only.
pR = oscar_params('ta_engaged_required');
D = lab2_xym_points();
H0 = pR.kc/(pR.k0 + pR.kc);                              % DC gain of the required model, X/Ym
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

% ====================================================================== page builder
function spec = unavailable(what, why, lbl)
spec = rowText(['Source: ' lbl '. ' what ' not available: ' why], 60);
end

function e = firstErr(varargin)
% First non-empty error text (the root cause of a chain of dependent loads).
e = '';
for i = 1:nargin
    if ~isempty(varargin{i}), e = varargin{i}; return, end
end
end

function r = rowText(str, h),        r = {'text', str, h, '', ''}; end
function r = rowTable(key, d, n, h), r = {'table', key, d, n, h}; end
function r = rowPlot(fcn, h),        r = {'plot', '', fcn, h, ''}; end

function tbl = buildPage(tab, spec, tbl)
% spec rows: {'text', str, height, ~, ~} | {'table', key, data, names, height} | {'plot', key, fcn, height, ~}
n = size(spec, 1);
heights = cell(1, n);
for i = 1:n
    switch spec{i, 1}
        case 'text',  heights{i} = spec{i, 3};
        case 'table', heights{i} = spec{i, 5};
        case 'plot',  heights{i} = spec{i, 4};
    end
end
g = uigridlayout(tab, [n 1], 'RowHeight', heights, 'Padding', 6);
for i = 1:n
    switch spec{i, 1}
        case 'text'
            lb = uilabel(g, 'Text', spec{i, 2}, 'WordWrap', 'on', 'FontWeight', 'bold');
            lb.VerticalAlignment = 'top';
        case 'table'
            tbl.(spec{i, 2}) = mktable(g, spec{i, 3}, spec{i, 4});
        case 'plot'
            ax = uiaxes(g);
            spec{i, 3}(ax);
    end
end
end

function t = mktable(g, data, names)
t = uitable(g, 'Data', data, 'ColumnName', names, 'RowName', {});
t.ColumnWidth = colWidths(data, names);
t.FontSize = 11;
end

function w = colWidths(data, names)
% Width from the longest of header and content, capped; long text columns stay wide.
n = numel(names);
w = cell(1, n);
for j = 1:n
    if istable(data), col = data.(j); else, col = data(:, j); end
    if islogical(col)
        L = 5;
    elseif isnumeric(col)
        L = 8;
    else
        L = 8;
        s = string(col);
        if ~isempty(s), L = max(strlength(s), [], 'omitnan'); end
    end
    L = max([L, strlength(string(names{j}))*0.8]);
    w{j} = max(80, min(round(7*L)+12, 460));
end
end

% ====================================================================== table contents
function [d, names] = lab1Data(R)
% Per run: peaks raw / corrected as text, numeric zeta, wd, wn columns taken from lab1_id_table.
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
end

function [d, names] = fitData(R)
fk = R.fk;
names = {'quantity', 'value', 'units', 'band one run at a time', 'band worst case', 'two-point fits (range)', 'note'};
rng2 = @(v) sprintf('%.4g to %.4g', min(v), max(v));
d = { ...
    'k_small (small-spring pair)', fk.k_small, 'N/m', rng2(fk.k_band), rng2(fk.k_band_worst), rng2(fk.two_point.k), 'REAL OSCAR 7, offset-corrected zeta'; ...
    'm_extra (cart + fixtures)', fk.m_extra, 'kg', rng2(fk.m_extra_band), rng2(fk.m_extra_band_worst), rng2(fk.two_point.m_extra), 'three runs, two parameters'; ...
    ['k0_medium (' fk.medium_trial ', 1.2 kg load)'], fk.k0_medium, 'N/m', rng2(fk.k0_band), rng2(fk.k0_band_worst), '-', 'uses fitted m_extra'; ...
    ['wn_medium (' fk.medium_trial ')'], fk.wn_medium, 'rad/s', '-', '-', '-', 'offset-corrected'; ...
    ['zeta_medium (' fk.medium_trial ')'], fk.zeta_medium, '-', '-', '-', '-', 'offset-corrected, amplitude-dependent'};
end

function plotFit(ax, R)
% Plots the runs and the straight line returned by fit_k_mextra (slope 1/k_small, intercept m_extra/k_small).
fk = R.fk; pr = fk.per_run;
hold(ax, 'on'); grid(ax, 'on');
y = 1 ./ pr.wn_corr_rad_s.^2;
plot(ax, pr.load_kg, y, 'o', 'MarkerFaceColor', [0.85 0.33 0.1], 'DisplayName', ['runs (' source_label('REAL_OSCAR7') ')']);
xl = [0, max(pr.load_kg)*1.1];
plot(ax, xl, (xl + fk.m_extra)/fk.k_small, '-', 'LineWidth', 1.4, 'DisplayName', 'least-squares fit (fit_k_mextra)');
xlabel(ax, 'load mass (kg)'); ylabel(ax, '1/\omega_n^2 (s^2/rad^2)');
title(ax, ['1/\omega_n^2 vs load, small springs  [' source_label('REAL_OSCAR7') ']'], 'FontSize', 11);
legend(ax, 'Location', 'northwest');
end

function [d, names] = stepData(R)
names = {'trial', 'c_N_s_m', 'source', 'PO_pct', 'tp_s', 'Td_s', 'zeta1', 'wn1_rad_s', 'rise_10_90_s', ...
    'settling_2pct_s', 'note'};
n = numel(R.partA);
d = cell(n, numel(names));
for i = 1:n
    sm = R.partA(i).sm;
    note = strjoin(sm.reason, '; ');
    if sm.applicable.PO
        po = sm.PO; tp = sm.tp; td = sm.Td; z = sm.zeta1; wn = sm.wn1;
    else
        po = NaN; tp = NaN; td = NaN; z = NaN; wn = NaN;
        if isempty(note), note = 'PO, zeta, wn not applicable'; end
    end
    d(i, :) = {i, R.partA(i).c, source_label('TA_SIM'), po, tp, td, z, wn, sm.rise_10_90, sm.settling_2pct, note};
end
end

function [d, names] = pwData(f_Hz, pw, method)
names = {'f_Hz', 'M', 'phase_deg', '1 - a', 'wn_rad_s', 'zeta', 'note'};
n = numel(f_Hz);
note = cell(n, 1);
for i = 1:n
    note{i} = pw.reason{i};
    if ~isempty(method), note{i} = strtrim([note{i} ' | ' method{i}]); end
end
d = table(f_Hz(:), pw.M(:), pw.phi_deg(:), pw.one_minus_a(:), pw.wn(:), pw.zeta(:), note, 'VariableNames', names);
end

function [d, names] = dkcData(R)
names = {'quantity', 'units', 'OSCAR 7 value', 'status', 'TA setting (reference only)'};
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
names = {'configuration', 'method', 'wn_text', 'zeta_text', 'evidence', 'source'};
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
    d = T(:, names);
catch ME
    msg = ['§9 table: validation_table output not in the expected format: ' ME.message];
end
end
