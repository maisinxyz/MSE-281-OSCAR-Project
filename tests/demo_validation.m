%DEMO_VALIDATION  Phase 7 demo: validation table, adjust/evaluate table, discrepancy evidence (handout §9, plan S7.1-S7.3).
%   Prints the three tables and writes them to report/tables:
%     validation_table.csv   (validation_table('write'))   what each configuration/method gives for wn, zeta
%     adjust_evaluate.csv    (adjust_evaluate('write'))    adjusted on one dataset, evaluated on others
%     discrepancies.csv      (discrepancy_evidence('write')) evidence for the model-vs-data discrepancies
%   Then draws report/figures/val_overlays.png (light theme, every curve labelled with its source):
%     (a) Lab 1 B2/D1/D2 peaks vs the model adjusted on B2        [REAL OSCAR 7 (Lab 1 peaks) vs MODEL]
%     (b) TA Part A trial 1 and trial 2 step vs the model adjusted on trial 1   [TA SIMULATION vs MODEL]
%     (c) TA X/F sweep and TA X/Ym sweep vs theory, on SEPARATE axes (different inputs, different units:
%         X/F is mm/N, X/Ym is mm/mm; they are never overlaid, CLAUDE.md rule 8).
%   Every number is computed by analysis/validation_table, analysis/adjust_evaluate and
%   analysis/discrepancy_evidence (which call load_*, step_metrics, log_decrement, lab1_overlay,
%   pointwise_id, frf_theory, compare_model_data, oscar_simulate); this script only calls, prints, plots.
%   Lab 2 data are the TA's idealized simulation, NOT hardware. Appendix A numbers are not used.
%   Run:  startup_oscar; demo_validation

root = startup_oscar();
figDir = fullfile(root, 'report', 'figures');
tabDir = fullfile(root, 'report', 'tables');
mm = @(v) unit_conv(v, 'm', 'mm');
if ~exist(figDir, 'dir'), mkdir(figDir); end
if ~exist(tabDir, 'dir'), mkdir(tabDir); end

%% Part 1 (S7.1): validation table
R = validation_table('write');
fprintf('S7.1  Validation table (handout §9): %d rows, every number computed\n', numel(R));
for i = 1:numel(R)
    fprintf('\n  [%d] %s\n', i, R(i).configuration);
    fprintf('      method     : %s\n', R(i).method);
    fprintf('      wn (rad/s) : %s\n', R(i).wn_text);
    fprintf('      zeta       : %s\n', R(i).zeta_text);
    fprintf('      source     : %s\n', R(i).source);
    wrapPrint('evidence: ', R(i).evidence, 6, 110);
end
fprintf('\n      -> %s\n', fullfile(tabDir, 'validation_table.csv'));

%% Part 2 (S7.2): adjust on one dataset, evaluate on others
A = adjust_evaluate('write');
fprintf('\nS7.2  Adjust / evaluate: %d rows\n', numel(A));
for i = 1:numel(A)
    fprintf('  %-34s -> %-52s\n', clip(A(i).dataset_adjusted, 34), clip(A(i).dataset_evaluated, 52));
    fprintf('      %-s = %.5g %s   [%s]\n', A(i).metric, A(i).value, A(i).units, A(i).source);
end
fprintf('      -> %s\n', fullfile(tabDir, 'adjust_evaluate.csv'));

%% Part 3 (S7.3): discrepancy evidence
D = discrepancy_evidence('write');
fprintf('\nS7.3  Discrepancies: %d items\n', numel(D));
for i = 1:numel(D)
    fprintf('\n  %d. %s\n', i, D(i).title);
    wrapPrint('evidence: ', D(i).evidence, 6, 110);
    wrapPrint('consequence: ', D(i).consequence, 6, 110);
end
fprintf('\n      -> %s\n', fullfile(tabDir, 'discrepancies.csv'));

%% Part 4: one overlay figure (a) Lab 1, (b) TA steps, (c) TA FRFs on separate axes
cData = [0.85 0.10 0.10];                       % data (REAL OSCAR 7 or TA SIMULATION): red markers
cMod = [0 0.447 0.741];                         % MODEL: blue lines
cThree = [0 0.447 0.741; 0.850 0.325 0.098; 0.494 0.184 0.556];
lblReal = source_label('REAL_OSCAR7'); lblTA = source_label('TA_SIM'); lblMod = source_label('MODEL');

kAdj = getValue(A, 'adjusted k =', 'trial 1');
cAdj = getValue(A, 'adjusted c =', 'trial 1');

fig = figure('Visible', 'off', 'Position', [100 100 1150 1000]);
theme(fig, 'light');
tl = tiledlayout(fig, 3, 2, 'TileSpacing', 'compact');
title(tl, {'Validation overlays: adjust on one dataset, evaluate on another', ...
    sprintf('Data: %s / %s.  Lines: %s (ode45 or frf_theory)', lblReal, lblTA, lblMod)}, 'FontSize', 10);

% (a) Lab 1: model adjusted on B2, peaks of B2, D1, D2 (time since each trial's first peak)
L1 = load_lab1_peaks();
pL1 = oscar_params('oscar7_1200g_medium');
ax = nexttile(tl); hold(ax, 'on'); grid(ax, 'on');
names1 = {'B2', 'D1', 'D2'};
yAll = 0;
for i = 1:3
    tr = L1.trials(strcmp({L1.trials.label}, names1{i}));
    ov = lab1_overlay(tr, pL1);
    t0 = ov.t_meas_s(1);
    yAll = [yAll; mm(ov.res.x(:)); ov.peaks_meas_mm(:)]; %#ok<AGROW>
    plot(ax, ov.res.t - t0, mm(ov.res.x), '-', 'Color', cThree(i, :), 'LineWidth', 1.3, ...
        'DisplayName', sprintf('%s model (adjusted on B2)', names1{i}));
    plot(ax, ov.t_meas_s - t0, ov.peaks_meas_mm, 'o', 'Color', cThree(i, :), 'MarkerSize', 8, 'LineWidth', 1.8, ...
        'MarkerFaceColor', 'none', 'DisplayName', sprintf('%s peaks (offset removed)', names1{i}));
end
xlabel(ax, 't - t_{first peak} (s)'); ylabel(ax, 'x - rest (mm)');
title(ax, {'(a) Lab 1 disengaged free decay, OSCAR 7, 1200 g, medium', [lblReal ' vs ' lblMod]}, 'FontSize', 9);
legend(ax, 'Location', 'northeast', 'FontSize', 7);
headroom(ax, yAll);

% (b) TA Part A steps: model with k adjusted on trial 1 (trial 1: k, c adjusted; trial 2: adjusted k, file c)
dA = fullfile(root, 'data', 'lab2', 'partA_step');
files = {'partA_step_trial1_c4.csv', 'partA_step_trial2_c20.csv'};
ax = nexttile(tl); hold(ax, 'on'); grid(ax, 'on');
for i = 1:2
    L = load_lab2_sim(fullfile(dA, files{i}));
    P = L.params;
    if i == 1, cUse = cAdj; else, cUse = P.c_N_s_m; end
    pA = oscar_params('ta_partA_c4', 'm', P.m_kg, 'k0', kAdj, 'c0', cUse);
    res = oscar_simulate(pA, make_input('step_F', 'F0', P.step_force_N, 't_s', P.step_onset_s), [L.t_s(1) L.t_s(end)]);
    k20 = 1:20:L.n;
    plot(ax, L.t_s(k20), mm(L.x_m(k20)), 'o', 'MarkerSize', 3, 'Color', cThree(i, :), ...
        'DisplayName', sprintf('trial %d data (c = %g N s/m)', i, P.c_N_s_m));
    plot(ax, res.t, mm(res.x), '-', 'Color', cThree(i, :), 'LineWidth', 1.2, ...
        'DisplayName', sprintf('trial %d model, k = %.2f, c = %.2f N s/m', i, kAdj, cUse));
end
xlabel(ax, 't (s)'); ylabel(ax, 'cart x (mm)');
title(ax, {'(b) TA Part A force step (Case A, input F, output x), not the motor-engaged OSCAR', ...
    [lblTA ' vs ' lblMod]}, 'FontSize', 9);
legend(ax, 'Location', 'southeast', 'FontSize', 7);
headroom(ax, mm(L.x_m));

% (c1) X/F sweep: input F [N], output x [mm]; gain in mm/N (summary points only)
SF = load_lab2_summary('XF');
fth = logspace(log10(0.8), log10(7), 200)';
pX = oscar_params('ta_partA_c4', 'm', 1, 'k0', kAdj, 'c0', cAdj);
FX = frf_theory(pX, 2*pi*fth, 'X/F');
axG = nexttile(tl); hold(axG, 'on'); grid(axG, 'on'); set(axG, 'XScale', 'log', 'YScale', 'log');
plot(axG, fth, unit_conv(FX.mag, 'm/N', 'mm/N'), '-', 'Color', cMod, 'LineWidth', 1.5, ...
    'DisplayName', sprintf('%s: 1/(m s^2 + c s + k), adjusted k, c', lblMod));
plot(axG, SF.f_Hz, SF.gain_mm_per_N, 'd', 'Color', cData, 'MarkerSize', 8, 'LineWidth', 1.4, ...
    'DisplayName', [lblTA ', summary only']);
ylabel(axG, '|X/F| (mm/N)'); xlabel(axG, 'f (Hz)');
title(axG, '(c1) X/F: input force F [N], output x [mm]', 'FontSize', 9);
legend(axG, 'Location', 'southwest', 'FontSize', 7);
axP = nexttile(tl); hold(axP, 'on'); grid(axP, 'on'); set(axP, 'XScale', 'log');
plot(axP, fth, FX.phase_deg, '-', 'Color', cMod, 'LineWidth', 1.5);
plot(axP, SF.f_Hz, SF.phase_deg, 'd', 'Color', cData, 'MarkerSize', 8, 'LineWidth', 1.4);
ylabel(axP, 'phase of x rel. F (deg)'); xlabel(axP, 'f (Hz)'); ylim(axP, [-190 10]);
title(axP, '(c1) X/F phase', 'FontSize', 9);

% (c2) X/Ym sweep: input ym [m], output x [m]; gain mm/mm. Required model (cm = 0) vs Case C data
D2 = lab2_xym_points();
pR = oscar_params('ta_engaged_required');
FR = frf_theory(pR, 2*pi*fth, 'X/Ym');
axG2 = nexttile(tl); hold(axG2, 'on'); grid(axG2, 'on'); set(axG2, 'XScale', 'log', 'YScale', 'log');
plot(axG2, fth, FR.mag, '-', 'Color', cMod, 'LineWidth', 1.5, 'DisplayName', [lblMod ': required X/Ym (c_m = 0)']);
plot(axG2, D2.f_Hz, D2.gain_mm_per_mm, 'o', 'Color', cData, 'MarkerSize', 7, 'LineWidth', 1.4, ...
    'DisplayName', [lblTA ', Case C sweep']);
ylabel(axG2, '|X/Y_m| (mm/mm)'); xlabel(axG2, 'f (Hz)');
title(axG2, '(c2) X/Ym: input motor-side y_m [m], output x [m]', 'FontSize', 9);
legend(axG2, 'Location', 'southwest', 'FontSize', 7);
axP2 = nexttile(tl); hold(axP2, 'on'); grid(axP2, 'on'); set(axP2, 'XScale', 'log');
plot(axP2, fth, FR.phase_deg, '-', 'Color', cMod, 'LineWidth', 1.5);
plot(axP2, D2.f_Hz, D2.phase_deg, 'o', 'Color', cData, 'MarkerSize', 7, 'LineWidth', 1.4);
ylabel(axP2, 'phase of x rel. y_m (deg)'); xlabel(axP2, 'f (Hz)');
title(axP2, '(c2) X/Ym phase: the gap is the omitted c_m (discrepancy 2)', 'FontSize', 9);

exportgraphics(fig, fullfile(figDir, 'val_overlays.png'), 'Resolution', 150);
close(fig);
fprintf('\n      -> %s\n', fullfile(figDir, 'val_overlays.png'));

% ---------------------------------------------------------------------------
function v = getValue(A, metricKey, dsKey)
% value of the one row of A whose metric contains metricKey and dataset_evaluated contains dsKey
hit = cellfun(@(s) contains(s, metricKey), {A.metric}) & cellfun(@(s) contains(s, dsKey), {A.dataset_evaluated});
v = A(find(hit, 1)).value;
end

function s = clip(txt, n)
% shorten txt to n characters (printing only)
if numel(txt) > n, s = [txt(1:n-3) '...']; else, s = txt; end
end

function wrapPrint(label, txt, indent, width)
% print label + txt wrapped at width columns, continuation lines indented (printing only)
words = strsplit(txt, ' ');
line = [repmat(' ', 1, indent) label];
pad = repmat(' ', 1, indent + 2);
for i = 1:numel(words)
    if numel(line) + numel(words{i}) + 1 > width
        fprintf('%s\n', line);
        line = pad;
    end
    if line(end) == ' '
        line = [line words{i}]; %#ok<AGROW>
    else
        line = [line ' ' words{i}]; %#ok<AGROW>
    end
end
fprintf('%s\n', line);
end

function headroom(ax, y)
% Y-limits with a 45 % margin above the data so a legend never covers the curve. Plotting only.
lo = min(y); hi = max(y);
d = max(hi - lo, eps);
ylim(ax, [lo - 0.08*d, hi + 0.45*d]);
end
