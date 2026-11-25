function api = tab_ident(app, parentTab)
%TAB_IDENT  Tab 5 "System Identification" plug-in of OscarTwinApp (plan S6.7, section 11.1).
%   api = tab_ident(app, parentTab)    builds the tab; api.update() refreshes the section 9 table.
%
%   This tab only DISPLAYS results computed by analysis/ functions (CLAUDE.md rule 5). Every
%   number comes from load_lab1_peaks, fit_k_mextra, lab1_id_table, identify_oscar7,
%   step_metrics, load_lab2_sim, load_lab2_summary, lab2_xym_points, pointwise_id and delta_kc.
%   Nothing is typed in and nothing is identified here. The data are fixed files, so everything
%   is computed once at build time.
%
%   Sub-tabs (each: a source label line, then a uitable):
%     1 Lab 1 (REAL OSCAR 7)      raw vs offset-corrected peaks and zeta, flags
%     2 k / m_extra fit           fit_k_mextra with uncertainty band, plot of 1/wn^2 vs load
%     3 TA Part A step            step_metrics, trial 1 (c 4) and trial 2 (c 20), TA SIMULATION
%     4 TA sweep pointwise        X/F (valid) and X/Ym (cm = 0 assumed, drifting; Case C refused)
%     5 Delta k / Delta c         not reliably identifiable (delta_kc)
%     6 Section 9 table           parameter | handout/initial | identified | source | status
%   The mixed-damping split and the LS fit are [EXT] and not built (REQ-first rule).
%
%   Returned api fields: update (handle), tables (struct of uitable handles), results (the
%   analysis outputs used), sec9 (the section 9 table as a MATLAB table).
%   Units: SI inside analysis outputs; the displayed columns say mm, rad/s, N/m, kg, N*s/m.
%   Source: IMPLEMENTATION_PLAN.md section 11.1 (Tab 5), S6.7, S7.1; CLAUDE.md rules 5, 7, 8, 9, 10.

R = struct();
R.L1 = load_lab1_peaks();
R.fk = fit_k_mextra(R.L1);
R.T1 = lab1_id_table(R.L1, R.fk);
R.id7 = identify_oscar7();

% TA Part A step files (Case A direct-force step, input F [N], output cart x [m])
root = fileparts(fileparts(mfilename('fullpath')));
dA = fullfile(root, 'data', 'lab2', 'partA_step');
files = {'partA_step_trial1_c4.csv', 'partA_step_trial2_c20.csv'};
R.partA = struct('trial', {}, 'c', {}, 'sm', {}, 'file', {});
for i = 1:2
    L = load_lab2_sim(fullfile(dA, files{i}));
    R.partA(i) = struct('trial', i, 'c', L.params.c_N_s_m, ...
        'sm', step_metrics(L.t_s, L.x_m, L.params.step_onset_s), 'file', files{i});
end

% Pointwise tables (same calls as tests/demo_cp3.m part 2c)
pR = oscar_params('ta_engaged_required');
pA = oscar_params('ta_partA_c4');
SF = load_lab2_summary('XF');
HF = SF.gain_m_per_N .* exp(1i*deg2rad(SF.phase_deg));
R.SF = SF;
R.pwF = pointwise_id(HF, SF.w_rad_s, 1/pA.k0, 'X/F');
D = lab2_xym_points();
R.D = D;
H0Ym = pR.kc/(pR.k0 + pR.kc);
R.pwY = pointwise_id(D.H, D.w_rad_s, H0Ym, 'X/Ym');
R.pwYc = pointwise_id(D.H, D.w_rad_s, H0Ym, 'X/Ym_caseC');
R.dkc = delta_kc();

lblReal = source_label('REAL_OSCAR7');
lblTA = source_label('TA_SIM');
lblModel = source_label('MODEL');

% ------------------------------------------------------------------ layout
outer = uigridlayout(parentTab, [1 1], 'Padding', 4);
tg = uitabgroup(outer);
tabs = cell(1, 6);
ttl = {'1 Lab 1 (REAL OSCAR 7)', '2 k / m_extra fit', '3 TA Part A step', ...
    '4 TA sweep pointwise', '5 Delta k / Delta c', '6 Section 9 table'};
for i = 1:6
    tabs{i} = uitab(tg, 'Title', ttl{i});
end
tbl = struct();

% ---- 1 Lab 1
g = uigridlayout(tabs{1}, [3 1], 'RowHeight', {'fit', '1x', 'fit'}, 'Padding', 6);
head(g, ['Source: ' lblReal '. Peaks hand-transcribed; timing resolution ' ...
    sprintf('%.3f s', R.L1.t_resolution_s) '. RAW = measured from sensor zero (what the Lab 1 report used, zeta biased low). ' ...
    'CORRECTED = rest level removed. Clipped first peaks (41.08 mm ceiling) bias zeta low; D2 uses the Fig 9 values.']);
[d1, n1, f1] = lab1Data(R);
tbl.lab1 = mktable(g, d1, n1, f1);
head(g, ['Lab 1 numbers come from lab1_id_table / log_decrement. Each configuration was released once. ' ...
    'Amplitude-dependent zeta (dry friction) means one zeta per run is a summary, not a constant.']);

% ---- 2 k / m_extra fit
g = uigridlayout(tabs{2}, [3 1], 'RowHeight', {'fit', 140, '1x'}, 'Padding', 6);
head(g, ['Source: ' lblReal ' (small-spring runs ' strjoin(R.fk.used_trials, ', ') '). Model 1/wn^2 = m_load/k + m_extra/k, ' ...
    'least squares. Band: one run''s Td moved by +/-' sprintf('%.3f', R.L1.t_resolution_s) ' s at a time; worst case = all combinations.']);
[d2, n2] = fitData(R);
tbl.fit = mktable(g, d2, n2, {});
ax = uiaxes(g);
plotFit(ax, R);

% ---- 3 TA Part A
g = uigridlayout(tabs{3}, [3 1], 'RowHeight', {'fit', '1x', 'fit'}, 'Padding', 6);
head(g, ['Source: ' lblTA '. Part A is a direct-force step (Case A, input F [N], output cart x) on a two-spring cart, ' ...
    'NOT the motor-engaged OSCAR 7. PO, zeta and wn are reported only where step_metrics says they are valid.']);
[d3, n3] = stepData(R);
tbl.step = mktable(g, d3, n3, {});
head(g, 'Rise and settling times exist without overshoot; zeta and wn do not. A monotonic response does not prove overdamping.');

% ---- 4 TA sweep pointwise
g = uigridlayout(tabs{4}, [6 1], 'RowHeight', {'fit', '1x', 'fit', '1x', 'fit', 'fit'}, 'Padding', 6);
head(g, ['X/F sweep (input force F [N], output x [m]). Source: ' lblTA '. H0 = 1/k. Valid: the cart is the 2nd-order prototype, ' ...
    'so wn and zeta are the same at every frequency (the TA setting).']);
[d4, n4] = pwData(R.SF.f_Hz, R.pwF, {});
tbl.pwXF = mktable(g, d4, n4, {});
head(g, ['X/Ym sweep (input motor-side displacement Ym [mm], output x [mm]). Source: ' lblTA ' (Case C, cm = 1.2). ' ...
    'Treated AS IF the required model (cm = 0): the numbers DRIFT with frequency because of the cm zero, so they are NOT identified parameters.']);
[d5, n5] = pwData(R.D.f_Hz, R.pwY, R.D.method);
tbl.pwXYm = mktable(g, d5, n5, {});
head(g, ['Honest Case C label (ioType X/Ym_caseC): ' R.pwYc.reason{1}]);
head(g, 'No X/U (PWM to displacement) data exists, so no X/U pointwise table: not reliably identifiable (no PWM data).');

% ---- 5 Delta k / Delta c
g = uigridlayout(tabs{5}, [3 1], 'RowHeight', {'fit', 120, '1x'}, 'Padding', 6);
head(g, 'Engaged minus disengaged change of OSCAR 7 stiffness and damping (handout section 9 asks for it).');
[d6, n6] = dkcData(R);
tbl.dkc = mktable(g, d6, n6, {});
head(g, ['Reason: ' R.dkc.reason ' ' R.dkc.ta_note ' (' R.dkc.ta_label ')']);

% ---- 6 Section 9
g = uigridlayout(tabs{6}, [3 1], 'RowHeight', {'fit', '1x', 'fit'}, 'Padding', 6);
head(g, ['Handout section 9 comparison. Filled from the values on the other sub-tabs; identified values are results, never inputs. ' ...
    'validation_table (S7.1) will supply the final version; rows it has not filled are marked "pending S7.1".']);
sec9 = sec9Data(R, pA);
tbl.sec9 = mktable(g, table2cellData(sec9), sec9.Properties.VariableNames, {});
head(g, ['[EXT] Mixed-damping split (c0 viscous + Coulomb Fc) and LS fit: EXT, not built (REQ-first rule). ' ...
    'Models used for comparison: ' lblModel ' presets built from these identified values.']);

api = struct('update', @update, 'tables', tbl, 'results', R, 'sec9', sec9);

    function update()
        % Section 9 table is built from fixed data; nothing depends on the last run.
        try
            tbl.sec9.Data = table2cellData(sec9);
        catch
        end
    end
end

% ====================================================================== helpers
function head(g, txt)
lb = uilabel(g, 'Text', txt, 'WordWrap', 'on', 'FontWeight', 'bold');
lb.VerticalAlignment = 'top';
end

function t = mktable(g, data, names, fmt)
t = uitable(g, 'Data', data, 'ColumnName', names, 'RowName', {});
if ~isempty(fmt), t.ColumnFormat = fmt; end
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
        s = string(col);
        L = max(strlength(s));
    end
    L = max([L, strlength(string(names{j}))*0.8]);
    w{j} = max(80, min(round(7*L)+12, 460));
end
end

function c = table2cellData(T)
c = table2cell(T);
end

function s = fmt(v, f)
if isempty(v) || (isscalar(v) && isnan(v)), s = 'NaN'; else, s = sprintf(f, v); end
end

function [d, names, f] = lab1Data(R)
% Per run: peaks raw / corrected as text, numeric zeta, wd, wn columns taken from lab1_id_table.
T = R.T1;
names = {'trial', 'load_kg', 'springs', 'peaks_raw_mm', 'rest_mm', 'peaks_corr_mm', 'Td_s', 'wd_rad_s', ...
    'zeta_raw', 'zeta_corr', 'wn_raw_rad_s', 'wn_corr_rad_s', 'clipped', 'rest_approx', 'flags'};
n = height(T);
pr = cell(n, 1); pc = cell(n, 1); rest = zeros(n, 1);
clipped = false(n, 1); approx = false(n, 1);
for i = 1:n
    tr = R.L1.trials(strcmp({R.L1.trials.label}, T.trial{i}));
    pr{i} = sprintf('%.2f ', tr.peaks_raw_mm);
    pc{i} = sprintf('%.2f ', tr.peaks_corr_mm);
    rest(i) = tr.rest_mm; clipped(i) = tr.clipped; approx(i) = tr.rest_approx;
    pr{i} = strtrim(pr{i}); pc{i} = strtrim(pc{i});
end
d = table(T.trial, T.load_kg, T.springs, pr, rest, pc, T.Td_s, T.wd_rad_s, T.zeta_raw, T.zeta_corr, ...
    T.wn_raw_rad_s, T.wn_corr_rad_s, clipped, approx, T.flags, 'VariableNames', names);
f = {};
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
fk = R.fk; pr = fk.per_run;
hold(ax, 'on'); grid(ax, 'on');
y = 1 ./ pr.wn_corr_rad_s.^2;
plot(ax, pr.load_kg, y, 'o', 'MarkerFaceColor', [0.85 0.33 0.1], 'DisplayName', 'runs (REAL OSCAR 7)');
xl = [0, max(pr.load_kg)*1.1];
plot(ax, xl, (xl + fk.m_extra)/fk.k_small, '-', 'LineWidth', 1.4, 'DisplayName', 'least-squares fit');
xlabel(ax, 'load mass (kg)'); ylabel(ax, '1/\omega_n^2 (s^2/rad^2)');
title(ax, ['1/\omega_n^2 vs load, small springs  [' source_label('REAL_OSCAR7') ']'], 'FontSize', 11);
legend(ax, 'Location', 'northwest');
end

function [d, names] = stepData(R)
names = {'trial', 'c_N_s_m', 'source', 'PO_pct', 'tp_s', 'Td_s', 'zeta1', 'wn1_rad_s', 'rise_10_90_s', ...
    'settling_2pct_s', 'note'};
d = cell(2, numel(names));
for i = 1:2
    sm = R.partA(i).sm;
    if sm.applicable.PO
        note = '';
        po = sm.PO; tp = sm.tp; td = sm.Td; z = sm.zeta1; wn = sm.wn1;
        if ~sm.applicable.Td || ~sm.applicable.zeta
            note = strjoin(sm.reason, '; ');
        end
    else
        po = NaN; tp = NaN; td = NaN; z = NaN; wn = NaN;
        note = ['not applicable: ' strjoin(sm.reason, '; ')];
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
    if ~isempty(method), note{i} = strtrim([note{i} ' ' method{i}]); end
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

function T = sec9Data(R, pA)
% Section 9 comparison table, filled from the values computed above (nothing new is computed).
nr = 'not reliably identifiable';
pend = 'pending S7.1';
fk = R.fk; id7 = R.id7;
b2 = R.T1(strcmp(R.T1.trial, fk.medium_trial), :);
sm1 = R.partA(1).sm;
rows = {
 'k_small [N/m]', 'none given', fmt(fk.k_small, '%.1f'), source_label('REAL_OSCAR7'), ['fit, band ' fmt(fk.k_band(1), '%.0f') '-' fmt(fk.k_band(2), '%.0f')];
 'm_extra [kg]', 'none given', fmt(fk.m_extra, '%.4f'), source_label('REAL_OSCAR7'), ['fit, band ' fmt(fk.m_extra_band(1), '%.3f') '-' fmt(fk.m_extra_band(2), '%.3f')];
 'k0 medium [N/m]', 'none given', fmt(id7.k0_medium, '%.1f'), source_label('REAL_OSCAR7'), ['band ' fmt(fk.k0_band(1), '%.0f') '-' fmt(fk.k0_band(2), '%.0f')];
 ['wn disengaged, ' fk.medium_trial ' [rad/s]'], 'none given', fmt(b2.wn_corr_rad_s, '%.3f'), source_label('REAL_OSCAR7'), 'peaks only, timing +/-0.005 s';
 ['zeta disengaged, ' fk.medium_trial ' raw / corrected'], 'none given', [fmt(b2.zeta_raw, '%.4f') ' / ' fmt(b2.zeta_corr, '%.4f')], source_label('REAL_OSCAR7'), 'amplitude-dependent (dry friction); raw biased low';
 'c0 equivalent viscous [N*s/m]', 'none given', fmt(id7.c0_medium, '%.3f'), source_label('REAL_OSCAR7'), 'friction folded in; use with friction OFF';
 'wn engaged OSCAR 7 [rad/s]', 'none given', nr, 'no engaged OSCAR 7 data', nr;
 'zeta engaged OSCAR 7', 'none given', nr, 'no engaged OSCAR 7 data', nr;
 'Delta k [N/m]', 'none given', nr, 'engaged vs disengaged', nr;
 'Delta c [N*s/m]', 'none given', nr, 'engaged vs disengaged', nr;
 'TA Part A trial 1: wn [rad/s]', ['TA setting ' fmt(sqrt(pA.k0/pA.m), '%.3f')], fmt(sm1.wn1, '%.3f'), source_label('TA_SIM'), 'Case A force step, not motor-engaged OSCAR';
 'TA Part A trial 1: zeta', ['TA setting ' fmt(pA.c0/(2*sqrt(pA.k0*pA.m)), '%.3f')], fmt(sm1.zeta1, '%.4f'), source_label('TA_SIM'), ['PO = ' fmt(sm1.PO, '%.2f') ' %'];
 'TA Part A trial 2: zeta, wn', 'rise/settling only', nr, source_label('TA_SIM'), 'no overshoot: PO, Td not applicable';
 'X/F pointwise wn [rad/s]', ['TA setting ' fmt(sqrt(pA.k0/pA.m), '%.3f')], fmt(mean(R.pwF.wn), '%.3f'), source_label('TA_SIM'), ['valid; constant at every frequency (min ' fmt(min(R.pwF.wn), '%.3f') ', max ' fmt(max(R.pwF.wn), '%.3f') ')'];
 'X/Ym pointwise wn [rad/s]', 'cm = 0 assumed', [fmt(min(R.pwY.wn), '%.2f') ' to ' fmt(max(R.pwY.wn), '%.2f')], source_label('TA_SIM'), nr;
 'X/U (PWM) FRF', 'none', nr, 'no PWM data', nr;
 'LS fit of X/Ym [EXT]', 'EXT', 'EXT, not built', 'REQ-first rule', pend;
 'Mixed-damping split [EXT]', 'EXT', 'EXT, not built', 'REQ-first rule', pend;
 'Selected twin model: RMSE vs data', 'from preset', pend, 'validation_table', pend};
% status column
status = repmat({'identified'}, size(rows, 1), 1);
for i = 1:size(rows, 1)
    if strcmp(rows{i, 3}, nr) || strcmp(rows{i, 5}, nr)
        status{i} = nr;
    elseif strncmp(rows{i, 3}, 'EXT', 3)
        status{i} = 'EXT, not built';
    elseif strcmp(rows{i, 3}, pend)
        status{i} = pend;
    end
end
rows = [rows(:, 1:4), status, rows(:, 5)];
T = cell2table(rows, 'VariableNames', {'parameter', 'handout_or_initial', 'identified', 'source', 'status', 'evidence_limitation'});
end
