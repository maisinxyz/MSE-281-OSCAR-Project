function A = adjust_evaluate(action)
%ADJUST_EVALUATE  Adjust the model on one dataset, evaluate it on others (plan S7.2, handout §9).
%   A = adjust_evaluate()          struct array, one element per table row (computed, never typed in)
%   A = adjust_evaluate('write')   also writes report/tables/adjust_evaluate.csv (MATLAB: needs
%                                  struct2table/writetable; the CSV is not written without 'write')
%
%   Rows (fields dataset_adjusted, dataset_evaluated, parameters_adjusted, metric, value, units, source):
%
%   LAB 1 (REAL OSCAR 7, disengaged free decay, 1200 g, medium springs; peaks only):
%     Adjusted on B2:  k0 = (1.2 + m_extra) wn_B2^2 and c0 = 2 m zeta_B2 wn_B2, with wn_B2 and zeta_B2
%     the offset-corrected log-decrement values (preset oscar7_1200g_medium via identify_oscar7).
%     Evaluated on D1 and D2 (same configuration, different releases) and, in-sample, on B2.
%     Per dataset: peak RMSE (model - measured, peaks 2..n; peak 1 is the initial condition so its
%     residual is zero by construction), max |peak time error| [ms], zeta_model - zeta_measured.
%     lab1_overlay does the simulation (initial condition = first measured peak, offset removed).
%
%   TA SIMULATION (Lab 2 Part A, Case A direct-force step; NOT the motor-engaged OSCAR):
%     Adjusted on trial 1 (c = 4 N s/m): step_metrics gives zeta1 and wn1 from PO and Td, then with the
%     file's mass m (TA truth, 1 kg; a step cannot separate m from k and c, so m is taken from the file)
%         k = m wn1^2,    c = 2 m zeta1 wn1        (identification arithmetic, units N/m and N s/m)
%     Evaluated on
%       trial 1 (in-sample): whole-curve RMSE with k and c adjusted.
%       trial 2 (held out): trial 2 has a DIFFERENT c (20 N s/m), so only k carries over: simulate
%         with the adjusted k and the file's own c, whole-curve RMSE over the record.
%       X/F sweep (summary only, input F [N], output x [mm]; gain mm/N, phase deg): frf_theory 'X/F' with
%         the adjusted k and c. The sweep's c (load_lab2_summary('XF').params) is compared with the
%         adjusted c: when they agree within 5 % the adjusted c is used, otherwise the sweep's own c is
%         used and the metric text says so. Reports max |gain error| [%] and max |phase error| [deg].
%
%   States/units: none here (no ODE of its own; oscar_simulate integrates with ode45). Lengths mm,
%   times s/ms, stiffness N/m, damping N s/m. Every x comparison uses compare_model_data or
%   lab1_overlay (the data are never smoothed or resampled).
%   Sources: IMPLEMENTATION_PLAN.md S7.2; data/README.md; CLAUDE.md rules 6, 7, 8. Source labels come
%   from source_label (data label ' vs ' MODEL).

if nargin < 1, action = ''; end
root = fileparts(fileparts(mfilename('fullpath')));
lblReal = source_label('REAL_OSCAR7');
lblTA = source_label('TA_SIM');
lblMod = source_label('MODEL');
srcL1 = [lblReal ' vs ' lblMod];
srcTA = [lblTA ' vs ' lblMod];
rows = {};
add = @(rows, dsA, dsE, par, metric, val, units, src) [rows; {dsA, dsE, par, metric, val, units, src}];

%% ---- Lab 1: adjust on B2, evaluate on D1, D2 ---------------------------------
L1 = load_lab1_peaks();
pL1 = oscar_params('oscar7_1200g_medium');
parL1 = 'k0 (from wn_B2) and c0 (from zeta_B2), offset-corrected';
dsAdj1 = 'Lab 1 B2 (OSCAR 7, 1200 g, medium)';
rows = add(rows, dsAdj1, 'B2 (identification)', parL1, 'adjusted k0 = (1.2 + m_extra) wn_B2^2', pL1.k0, 'N/m', lblReal);
rows = add(rows, dsAdj1, 'B2 (identification)', parL1, 'adjusted c0 = 2 m zeta_B2 wn_B2 (equivalent viscous)', pL1.c0, 'N s/m', lblReal);
names1 = {'B2', 'D1', 'D2'};
roles1 = {'B2 (in-sample, adjusted)', 'D1 (held out)', 'D2 (held out, Fig 9 values, approximate times)'};
for i = 1:numel(names1)
    tr = L1.trials(strcmp({L1.trials.label}, names1{i}));
    ov = lab1_overlay(tr, pL1);
    r = ov.resid_mm(2:end);                       % peak 1 = initial condition (zero residual by construction)
    rows = add(rows, dsAdj1, ['Lab 1 ' roles1{i}], parL1, 'peak RMSE, peaks 2..n (model - measured)', ...
        sqrt(mean(r.^2)), 'mm', srcL1);
    rows = add(rows, dsAdj1, ['Lab 1 ' roles1{i}], parL1, 'max |peak time error| (model - measured)', ...
        max(abs(ov.resid_t_s(2:end)))*1e3, 'ms', srcL1);
    rows = add(rows, dsAdj1, ['Lab 1 ' roles1{i}], parL1, 'zeta_model - zeta_measured (log decrement, corrected)', ...
        ov.zeta_model - ov.zeta_meas, '-', srcL1);
end

%% ---- TA: adjust on Part A trial 1 ----------------------------------------------
dA = fullfile(root, 'data', 'lab2', 'partA_step');
T1 = load_lab2_sim(fullfile(dA, 'partA_step_trial1_c4.csv'));
T2 = load_lab2_sim(fullfile(dA, 'partA_step_trial2_c20.csv'));
P1 = T1.params; P2 = T2.params;
sm = step_metrics(T1.t_s, T1.x_m, P1.step_onset_s);
dsAdjT = 'TA Part A trial 1 (c = 4 N s/m, Case A force step)';
parT = 'k = m wn1^2, c = 2 m zeta1 wn1 (m from the file)';
if ~(isfinite(sm.wn1) && isfinite(sm.zeta1))
    rows = add(rows, dsAdjT, 'trial 1', parT, 'adjusted k: not reliably identifiable (no usable PO and Td)', NaN, 'N/m', lblTA);
    A = finish(rows, action, root);
    return
end
m = P1.m_kg;                                      % TA truth mass from the file [kg]
% Identification arithmetic: a force step gives wn1 and zeta1 only, so the mass is taken from the file;
% k = m wn^2 and c = 2 m zeta wn then follow from m x'' + c x' + k x = F.
kAdj = m * sm.wn1^2;                              % N/m
cAdj = 2 * m * sm.zeta1 * sm.wn1;                 % N s/m
rows = add(rows, dsAdjT, 'trial 1 (identification)', parT, ...
    sprintf('adjusted k = m wn1^2 (wn1 %.4f rad/s, zeta1 %.4f from PO, Td)', sm.wn1, sm.zeta1), kAdj, 'N/m', lblTA);
rows = add(rows, dsAdjT, 'trial 1 (identification)', parT, 'adjusted c = 2 m zeta1 wn1', cAdj, 'N s/m', lblTA);

% trial 1, in-sample: adjusted k and c
rm1 = stepRmse(T1, P1, m, kAdj, cAdj);
rows = add(rows, dsAdjT, 'TA Part A trial 1 (in-sample)', parT, 'whole-curve RMSE, adjusted k and c', rm1, 'mm', srcTA);
% trial 2, held out: different c, so only k carries over; use the file's own c
rm2 = stepRmse(T2, P2, P2.m_kg, kAdj, P2.c_N_s_m);
rows = add(rows, dsAdjT, 'TA Part A trial 2 (held out)', parT, ...
    sprintf('whole-curve RMSE, adjusted k with the file''s own c = %g N s/m (trial 2 differs in c)', P2.c_N_s_m), ...
    rm2, 'mm', srcTA);

%% ---- TA: evaluate on the X/F sweep (summary only) -------------------------------
SF = load_lab2_summary('XF');
cSweep = SF.params.c_N_s_m;
if abs(cAdj - cSweep) <= 0.05 * cSweep
    cEval = cAdj;
    cNote = sprintf('adjusted c = %.4g N s/m agrees with the sweep c = %g', cAdj, cSweep);
else
    cEval = cSweep;
    cNote = sprintf('sweep c = %g N s/m differs from the adjusted c = %.4g, sweep c used', cSweep, cAdj);
end
pX = oscar_params('ta_partA_c4', 'm', m, 'k0', kAdj, 'c0', cEval);
FX = frf_theory(pX, SF.w_rad_s, 'X/F');
gErr = 100 * (SF.gain_m_per_N ./ FX.mag - 1);     % data/theory - 1 [%]
pErr = SF.phase_deg - FX.phase_deg;               % [deg]
dsEvalX = 'TA X/F sweep, 1-6 Hz (input F, output x; summary only)';
rows = add(rows, dsAdjT, dsEvalX, parT, ...
    sprintf('max |gain error|, X/F theory with adjusted k (%s)', cNote), max(abs(gErr)), '%', srcTA);
rows = add(rows, dsAdjT, dsEvalX, parT, ...
    sprintf('max |phase error|, X/F theory with adjusted k (%s)', cNote), max(abs(pErr)), 'deg', srcTA);

A = finish(rows, action, root);
end

% =========================================================================
function rm = stepRmse(L, P, m, k, c)
% Whole-record RMSE [mm] of the ode45 Case A step model (m, k, c) against a TA Part A file.
p = oscar_params('ta_partA_c4', 'm', m, 'k0', k, 'c0', c);
res = oscar_simulate(p, make_input('step_F', 'F0', P.step_force_N, 't_s', P.step_onset_s), [L.t_s(1) L.t_s(end)]);
rm = compare_model_data(res, L).rmse_mm;
end

function A = finish(rows, action, root)
% cell matrix -> column struct array; optionally write the CSV (MATLAB only)
fields = {'dataset_adjusted', 'dataset_evaluated', 'parameters_adjusted', 'metric', 'value', 'units', 'source'};
A = cell2struct(rows, fields, 2);
if strcmpi(action, 'write')
    tabDir = fullfile(root, 'report', 'tables');
    if ~exist(tabDir, 'dir'), mkdir(tabDir); end
    writetable(struct2table(A), fullfile(tabDir, 'adjust_evaluate.csv'));
end
end
