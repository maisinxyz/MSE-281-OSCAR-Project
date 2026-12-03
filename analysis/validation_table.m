function R = validation_table(action)
%VALIDATION_TABLE  Handout §9 summary table: what each configuration/method gives for wn and zeta (plan S7.1).
%   R = validation_table()          struct array, one element per row; every number computed from data/ and
%                                   the analysis functions, never typed in
%   R = validation_table('write')   also writes report/tables/validation_table.csv (MATLAB: struct2table and
%                                   writetable; nothing is written without 'write')
%
%   Fields of each row (all char except wn_rad_s and zeta):
%     configuration   which setup / which dataset
%     method          how the numbers were obtained
%     wn_rad_s, zeta  numeric value [rad/s], [-]; NaN when not identifiable (CLAUDE.md rule 7)
%     wn_text         the table cell: 4 significant figures, a min-max range, or
%                     'not reliably identifiable: <reason>'
%     zeta_text       same for zeta (Lab 1 shows raw and offset-corrected side by side, rule 10)
%     evidence        evidence and limitations, with the supporting numbers
%     source          source_label string (rule 6)
%
%   Rows (8):
%     1  Lab 1 disengaged free response, OSCAR 7, 1200 g, medium springs (REAL OSCAR 7, peaks only).
%        Range over B2 and D1 (peak times from the figure captions); D2 (Fig 9 values, approximate peak
%        times) is quoted in the evidence but not in the range. wn_rad_s / zeta = B2 offset-corrected
%        values, the ones the digital twin uses.
%     2  Lab 2 step, TA Part A trial 1: step_metrics (PO, Td) on the TA file. TA SIMULATION, Case A force
%        step, not the motor-engaged OSCAR.
%     3  Lab 2 step, TA Part A trial 2: rise and settling only; zeta not identifiable from PO.
%     4  Ideal normalized second-order FRF: pointwise_id on frf_theory 'normalized' at r = 0.5, 1, 2;
%        constant at every frequency (spread reported). Pointwise formulas are exact for this model only.
%     5  Lab 2 X/U (PWM to displacement): not available (no PWM data); its own row.
%     6  Lab 2 TA Case C sweep, X/Ym (mm/mm), pointwise: not valid (numerator zero); drift reported.
%     7  Lab 2 TA X/F sweep (force sweep, summary only), pointwise: the valid case; median and range.
%     8  Selected digital-twin model (oscar7_1200g_medium): wn = sqrt(k0/m), zeta = c0/(2 sqrt(m k0)),
%        with which data adjusted and evaluated it and the peak RMSEs from adjust_evaluate.
%   The inputs are named in every row: X/U (mm per PWM count), X/Ym (mm/mm), X/F (mm/N) are never
%   compared as if they shared units or gains (CLAUDE.md rule 8).
%
%   Units: wn rad/s, zeta dimensionless; mm and s in the evidence text. No ODE of its own (adjust_evaluate
%   calls oscar_simulate for row 8's RMSE). Sources: IMPLEMENTATION_PLAN.md S7.1, handout §9,
%   data/README.md, DESIGN_LOG (D6, S4.6, S4.8).

if nargin < 1, action = ''; end
root = fileparts(fileparts(mfilename('fullpath')));
lblReal = source_label('REAL_OSCAR7');
lblTA = source_label('TA_SIM');
lblMod = source_label('MODEL');
EN = '–';                                              % en dash for ranges
rng4 = @(v) numRange(v, '%#.4g', EN);
rng2 = @(v) numRange(v, '%.2f', EN);
rows = cell(0, 8);

%% ---- Row 1: Lab 1 disengaged free response -------------------------------------
L1 = load_lab1_peaks();
lab = {L1.trials.label};
c = struct(); r = struct();
for nm = {'B2', 'D1', 'D2'}
    tr = L1.trials(strcmp(lab, nm{1}));
    c.(nm{1}) = log_decrement(tr.t_s, tr.peaks_corr_mm, [], 'clipped', tr.clipped);   % offset removed
    r.(nm{1}) = log_decrement(tr.t_s, tr.peaks_raw_mm, []);                          % from sensor zero
end
use = {'B2', 'D1'};
wnC = cellfun(@(n) c.(n).wn, use);  wnR = cellfun(@(n) r.(n).wn, use);
wdU = cellfun(@(n) c.(n).wd, use);
zC = cellfun(@(n) c.(n).zeta, use); zR = cellfun(@(n) r.(n).zeta, use);
clipped = {L1.trials([L1.trials.clipped]).label};
clippedSprings = strjoin(unique({L1.trials([L1.trials.clipped]).springs}), '/');
zDry = dryExtremes(L1);                                % [zeta_corr at largest, at smallest amplitude]
ev1 = sprintf(['Peaks only (2-3 per run, no time series); one release per configuration. wd %s rad/s; wn %s corrected / %s raw. ' ...
    'Raw peaks (from sensor zero) bias zeta low: B2 raw %.3f vs corrected %.3f. Amplitude-dependent: dry friction (zeta_corr ' ...
    '%.3f at the largest amplitude pair to %.3f at the smallest, see discrepancy 1). D2 (Fig 9 values, approximate peak times): ' ...
    'zeta raw %.3f / corrected %.3f, wn %#.4g rad/s, kept out of the range. Timing resolution +/-%.3f s. Clipped first peaks (%.2f mm) ' ...
    'in the %s-spring runs %s, not in the medium runs. c0 is an equivalent viscous value with friction folded in.'], ...
    rng4(wdU), rng4(wnC), rng4(wnR), r.B2.zeta, c.B2.zeta, ...
    zDry(1), zDry(2), r.D2.zeta, c.D2.zeta, c.D2.wn, L1.t_resolution_s, L1.clip_level_mm, clippedSprings, strjoin(clipped, ', '));
rows(end+1, :) = {'Lab 1: disengaged free response (OSCAR 7, 1200 g, medium springs)', ...
    'log decrement of consecutive peaks, offset-corrected (B2, D1)', c.B2.wn, rng4(wnC), c.B2.zeta, ...
    sprintf('raw %s / corrected %s (amplitude-dependent)', rng2(zR), rng2(zC)), ev1, lblReal};

%% ---- Rows 2-3: Lab 2 Part A steps (TA SIMULATION, Case A force step) ------------
dA = fullfile(root, 'data', 'lab2', 'partA_step');
T1 = load_lab2_sim(fullfile(dA, 'partA_step_trial1_c4.csv'));
T2 = load_lab2_sim(fullfile(dA, 'partA_step_trial2_c20.csv'));
s1 = step_metrics(T1.t_s, T1.x_m, T1.params.step_onset_s);
s2 = step_metrics(T2.t_s, T2.x_m, T2.params.step_onset_s);
if s1.applicable.PO && isfinite(s1.wn1)
    wn1 = s1.wn1; z1 = s1.zeta1;
    wnT1 = sprintf('%.4g', wn1); zT1 = sprintf('%.4g', z1);
else
    wn1 = NaN; z1 = NaN;
    wnT1 = ['not reliably identifiable: ' strjoin(s1.reason, ' ')]; zT1 = wnT1;
end
rows(end+1, :) = {'Lab 2: engaged step (none recorded; stand-in: TA Part A trial 1 force step, c = 4 N s/m)', 'step metrics: PO and Td (step_metrics)', wn1, wnT1, z1, zT1, ...
    sprintf(['TA SIMULATION: Case A direct-force step (input F, output x), not the motor-engaged OSCAR. PO %.2f %%, Td %.4f s; ' ...
    'file values m %g kg, k %g N/m, c %g N s/m. No noise, no friction: validates the method, not OSCAR 7.'], ...
    s1.PO, s1.Td, T1.params.m_kg, T1.params.k_total_N_m, T1.params.c_N_s_m), lblTA};
why2 = strjoin(s2.reason, ' ');
if s2.applicable.PO && isfinite(s2.wn1)
    wnT2 = s2.wn1; zT2 = s2.zeta1;                       % overshoot present: PO-based values exist
    wnTxt2 = sprintf('%.4g', wnT2); zTxt2 = sprintf('%.4g', zT2);
else
    wnT2 = NaN; zT2 = NaN;
    wnTxt2 = sprintf(['not reliably identifiable: no overshoot (PO and Td not applicable); only rise %.3f s and ' ...
        'settling %.3f s are reported'], s2.rise_10_90, s2.settling_2pct);
    zTxt2 = 'not reliably identifiable from PO: the step response has no overshoot';
end
rows(end+1, :) = {'Lab 2: engaged step (none recorded; stand-in: TA Part A trial 2 force step, c = 20 N s/m)', 'step metrics: rise and settling only', wnT2, wnTxt2, zT2, zTxt2, ...
    sprintf(['TA SIMULATION: Case A force step; rise 10-90 %% %.3f s, settling (2 %%) %.3f s only. %s Trial 2 differs from trial 1 in c ' ...
    '(%g vs %g N s/m), it is not a repeat; compare whole-curve RMSE instead (adjust_evaluate).'], ...
    s2.rise_10_90, s2.settling_2pct, why2, T2.params.c_N_s_m, T1.params.c_N_s_m), lblTA};

%% ---- Row 4: ideal normalized second-order FRF -----------------------------------
pC = oscar_params('ta_caseC');
wnN = sqrt((pC.k0 + pC.kc)/pC.m);
zN = (pC.c0 + pC.cm)/(2*sqrt(pC.m*(pC.k0 + pC.kc)));       % TA Case C denominator: wn 8.944, zeta 0.1118 (S4.6)
rN = [0.5; 1; 2];
FN = frf_theory(pC, rN, 'normalized', zN);
pw = pointwise_id(FN.H, rN*wnN, 1, 'normalized');
spreadWn = max(pw.wn) - min(pw.wn);
spreadZ = max(pw.zeta) - min(pw.zeta);
rows(end+1, :) = {'Ideal normalized second-order FRF', ...
    'pointwise_id on frf_theory normalized, r = 0.5, 1, 2', mean(pw.wn), ...
    sprintf('%.4g (same at every frequency)', mean(pw.wn)), mean(pw.zeta), ...
    sprintf('%.4g (same at every frequency)', mean(pw.zeta)), ...
    sprintf(['Pointwise formulas are exact for this model only. At r = 0.5, 1, 2: wn %s rad/s, zeta %s; spread %.1e rad/s (wn), ' ...
    '%.1e (zeta). Prototype set to the TA Case C denominator values, an assumption, not a measurement.'], ...
    numRange(pw.wn, '%.6g', EN), numRange(pw.zeta, '%.6g', EN), spreadWn, spreadZ), lblMod};

%% ---- Row 5: X/U (PWM to displacement) -------------------------------------------
try
    load_lab2_summary('XU');
    xuMsg = 'X/U summary found (unexpected)';
catch ME
    xuMsg = ME.message;
end
rows(end+1, :) = {'Lab 2: PWM-to-displacement FRF, X/U', 'none (no PWM column in any file)', NaN, ...
    ['not reliably identifiable: ' xuMsg], NaN, ['not reliably identifiable: ' xuMsg], ...
    ['X/U would be mm per PWM count; the TA simulation adaptation replaces it by X/Ym (Part B) and X/F (Part A). ' ...
    'Neither is X/U and none may stand in for it (CLAUDE.md rule 8).'], lblTA};

%% ---- Row 6: TA Case C sweep, X/Ym, pointwise -------------------------------------
D = lab2_xym_points();
pR = oscar_params('ta_engaged_required');
H0Ym = pR.kc/(pR.k0 + pR.kc);
pwY = pointwise_id(D.H, D.w_rad_s, H0Ym, 'X/Ym');                % ASSUMES cm = 0 (not true for Case C)
pwYc = pointwise_id(D.H, D.w_rad_s, H0Ym, 'X/Ym_caseC');
whyY = pwYc.validity_note;
rows(end+1, :) = {'Lab 2: TA Case C sweep, X/Ym (mm/mm), pointwise', ...
    'pointwise_id on lab2_xym_points (input ym, output x)', NaN, ...
    ['not reliably identifiable: ' whyY], NaN, ['not reliably identifiable: ' whyY], ...
    sprintf(['TA SIMULATION, input ym [m], output x [m], %g-%g Hz. The numerator zero (cm s + kc) means the data are not the 2nd-order ' ...
    'prototype: treated as if cm = 0 the pointwise estimate drifts, wn %s rad/s and zeta %s across the sweep. ' ...
    'Simulator settings (not a result): wn1 %.4g rad/s, zeta1 %.4g. The X/F sweep is the valid pointwise case (next row).'], ...
    D.f_Hz(1), D.f_Hz(end), numRange(pwY.wn, '%.3g', EN), numRange(pwY.zeta, '%.3g', EN), wnN, zN), lblTA};

%% ---- Row 7: TA X/F sweep, pointwise ----------------------------------------------
SF = load_lab2_summary('XF');
HF = SF.gain_m_per_N .* exp(1i*deg2rad(SF.phase_deg));
pwF = pointwise_id(HF, SF.w_rad_s, 1/SF.params.k_N_m, 'X/F');
ok = pwF.identifiable;
wnF = pwF.wn(ok); zF = pwF.zeta(ok);
rows(end+1, :) = {'Lab 2: TA X/F sweep (force sweep), pointwise', ...
    'pointwise_id on the X/F summary points (H0 = 1/k, k = TA setting)', median(wnF), ...
    sprintf('%s (median %.4g, %d points)', rng4(wnF), median(wnF), numel(wnF)), median(zF), ...
    sprintf('%s (median %.4g)', numRange(zF, '%.3g', EN), median(zF)), ...
    sprintf(['TA SIMULATION, input F [N], output x [mm], gain mm/N, summary only (raw runs not available), %g-%g Hz. X/F is the ' ...
    'prototype, so pointwise is valid here; truth wn %.4g rad/s, zeta %.4g. Values carry the rounding of the transcribed gain and phase.'], ...
    SF.f_Hz(1), SF.f_Hz(end), sqrt(SF.params.k_N_m/SF.params.m_kg), ...
    SF.params.c_N_s_m/(2*sqrt(SF.params.m_kg*SF.params.k_N_m))), lblTA};

%% ---- Row 8: selected digital-twin model --------------------------------------------
p7 = oscar_params('oscar7_1200g_medium');
A = adjust_evaluate();
pick = @(ds, key) A(find(cellfun(@(s) ~isempty(strfind(s, ds)), {A.dataset_evaluated}) & ...
    cellfun(@(s) ~isempty(strfind(s, key)), {A.metric}), 1)).value;
rD1 = pick('D1', 'RMSE'); rD2 = pick('D2', 'RMSE');
rows(end+1, :) = {'Selected digital-twin model (oscar7_1200g_medium, friction off)', ...
    'wn = sqrt(k0/m), zeta = c0/(2 sqrt(m k0)) from the preset', sqrt(p7.k0/p7.m), sprintf('%.4g', sqrt(p7.k0/p7.m)), ...
    p7.c0/(2*sqrt(p7.m*p7.k0)), sprintf('%.4g', p7.c0/(2*sqrt(p7.m*p7.k0))), ...
    sprintf(['Adjusted on Lab 1 B2, evaluated on D1, D2 (peak RMSE %.2f mm, %.2f mm; adjust_evaluate). m %.4f kg, k0 %.1f N/m, c0 %.3f N s/m ' ...
    '(equivalent viscous). Engaged kc is ASSUMED = k0 (no data). Evaluated on peaks only; the TA data validate the methods, not these values.'], ...
    rD1, rD2, p7.m, p7.k0, p7.c0), lblMod};

fields = {'configuration', 'method', 'wn_rad_s', 'wn_text', 'zeta', 'zeta_text', 'evidence', 'source'};
R = cell2struct(rows, fields, 2);

if strcmpi(action, 'write')
    tabDir = fullfile(root, 'report', 'tables');
    if ~exist(tabDir, 'dir'), mkdir(tabDir); end
    writetable(struct2table(R), fullfile(tabDir, 'validation_table.csv'));
end
end

% =========================================================================
function s = numRange(v, fmt, dash)
% 'a-b' from min and max of v (printed with fmt), or one number when they print the same
v = v(isfinite(v));
if isempty(v), s = 'n/a'; return, end
a = sprintf(fmt, min(v)); b = sprintf(fmt, max(v));
if strcmp(a, b), s = a; else, s = [a dash b]; end
end

function z = dryExtremes(L1)
% [zeta_corr at the largest amplitude, zeta_corr at the smallest] from lab1_dry_friction
df = lab1_dry_friction(L1);
[~, iMax] = max(df.amp_mm); [~, iMin] = min(df.amp_mm);
z = [df.zeta_corr(iMax), df.zeta_corr(iMin)];
end
