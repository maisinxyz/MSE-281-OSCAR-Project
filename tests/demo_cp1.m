%DEMO_CP1  Checkpoint 1 demo: unpowered OSCAR 7, free response (handout §5).
%   Runs S2.2 -> S2.7 end to end, prints the identification results and saves
%   report/figures/cp1_*.png and report/tables/*.csv.
%   Every number printed here is computed by functions in models/ and analysis/;
%   this script only calls them, prints and plots.
%   Run:  startup_oscar; demo_cp1

root = startup_oscar();
figDir = fullfile(root, 'report', 'figures');
tabDir = fullfile(root, 'report', 'tables');

%% Part 1 (S2.2): underdamped / critical / overdamped, same m and k0, x0 = 30 mm
names = {'demo_underdamped', 'demo_critical', 'demo_overdamped'};
zetas = [0.2 1 2];
in = make_input('free', 'x0', 0.030);
fig = figure('Visible', 'off', 'Position', [100 100 760 420]);
theme(fig, 'light');                       % report figures are always light
ax = axes(fig); hold(ax, 'on'); grid(ax, 'on');
for i = 1:3
    p = oscar_params(names{i});
    res = oscar_simulate(p, in, [0 1]);
    plot(ax, res.t, unit_conv(res.x, 'm', 'mm'), 'LineWidth', 1.5, ...
        'DisplayName', sprintf('\\zeta = %g (c_0 = %.1f N s/m), %d ode45 steps', zetas(i), p.c0, res.nsteps));
    fprintf('S2.2  %-17s zeta %.1f  c0 = %6.2f N*s/m  (m %.3f kg, k0 %.1f N/m)  ode45 steps %d\n', ...
        names{i}, zetas(i), p.c0, p.m, p.k0, res.nsteps);
end
yline(ax, 0, 'k:', 'HandleVisibility', 'off');
xlabel(ax, 't (s)'); ylabel(ax, 'cart displacement x (mm)');
title(ax, {'Free response, disengaged OSCAR 7:  m x'''' + c_0 x'' + k_0 x = 0', ...
    ['Source: ' source_label('MODEL') ' (ode45), m and k_0 from OSCAR 7 Lab 1 identification']}, ...
    'Interpreter', 'tex');
legend(ax, 'Location', 'northeast');
exportgraphics(fig, fullfile(figDir, 'cp1_damping_cases.png'), 'Resolution', 150);
close(fig);

%% Part 2 (S2.4, S2.5): k_small, m_extra with uncertainty; Lab 1 identification table
L1 = load_lab1_peaks();
fk = fit_k_mextra(L1);
fprintf('\nS2.4  Small springs, 1/wn^2 = m_load/k + m_extra/k over %s  [%s]\n', ...
    strjoin(fk.used_trials, ', '), L1.label);
fprintf('      k_small   = %.1f N/m   band (one Td at a time +/-%.3f s) %.0f-%.0f, worst case %.0f-%.0f\n', ...
    fk.k_small, L1.t_resolution_s, fk.k_band, fk.k_band_worst);
fprintf('      m_extra   = %.4f kg  band %.3f-%.3f, worst case %.3f-%.3f; two-point fits %s kg\n', ...
    fk.m_extra, fk.m_extra_band, fk.m_extra_band_worst, mat2str(round(fk.two_point.m_extra, 3)));
fprintf('      k0_medium = %.1f N/m   (m = %.4f kg, wn_%s = %.3f rad/s) band %.0f-%.0f, worst case %.0f-%.0f\n', ...
    fk.k0_medium, fk.m_1200, fk.medium_trial, fk.wn_medium, fk.k0_band, fk.k0_band_worst);
fprintf('      comparison, raw-peak zeta: k %.1f, m_extra %.4f, k0 %.1f (biased; not used)\n', ...
    fk.alt_raw_zeta.k_small, fk.alt_raw_zeta.m_extra, fk.alt_raw_zeta.k0_medium);
fprintf('      assumptions:\n'); fprintf('        - %s\n', fk.assumptions{:});

T1 = lab1_id_table(L1, fk);
fprintf('\nS2.5  Lab 1 identification (%s); raw = from sensor zero, corr = offset removed\n', L1.label);
disp(T1(:, {'trial', 'load_kg', 'springs', 'm_kg', 'Td_s', 'wd_rad_s', 'zeta_raw', 'zeta_corr', ...
    'wn_corr_rad_s', 'k_corr_N_m', 'c_raw_N_s_m', 'c_corr_N_s_m'}));
fprintf('      flags:\n');
for i = 1:height(T1)
    if ~isempty(T1.flags{i}); fprintf('        %-6s %s\n', T1.trial{i}, T1.flags{i}); end
end
writetable(T1, fullfile(tabDir, 'lab1_identification.csv'));

%% Part 3 (S2.6): Lab 1 overlay. ADJUST c0 on B2, EVALUATE on D1 and D2 (same configuration)
% OSCAR 7, 1200 g, medium springs (S2.9 preset): m, k0 from S2.4; c0 from B2's corrected log decrement.
pB2 = oscar_params('oscar7_1200g_medium');
B2 = L1.trials(strcmp({L1.trials.label}, 'B2'));
zRawB2 = log_decrement(B2.t_s, B2.peaks_raw_mm, []).zeta;
pRaw = oscar_params('oscar7_1200g_medium', 'c0', 2*zRawB2*sqrt(pB2.m*pB2.k0));
fprintf('\nS2.6  Overlay model: m %.4f kg, k0 %.1f N/m, c0 %.3f N*s/m (zeta %.4f from B2 corrected); raw-zeta curve c0 %.3f\n', ...
    pB2.m, pB2.k0, pB2.c0, fk.zeta_medium, pRaw.c0);

trials = {'B2', 'D1', 'D2'};
roles = {'adjust', 'evaluate', 'evaluate'};
resRows = {};
fig = figure('Visible', 'off', 'Position', [100 100 900 820]);
theme(fig, 'light');
tl = tiledlayout(fig, 3, 1, 'TileSpacing', 'compact');
for i = 1:3
    tr = L1.trials(strcmp({L1.trials.label}, trials{i}));
    ov = lab1_overlay(tr, pB2);
    ovRaw = lab1_overlay(tr, pRaw);
    ax = nexttile(tl); hold(ax, 'on'); grid(ax, 'on');
    plot(ax, ov.res.t, unit_conv(ov.res.x, 'm', 'mm'), 'LineWidth', 1.5, ...
        'DisplayName', sprintf('%s, \\zeta = %.3f (corrected, adjusted on B2)', ov.label_model, ov.zeta_model));
    plot(ax, ovRaw.res.t, unit_conv(ovRaw.res.x, 'm', 'mm'), '--', 'LineWidth', 1.1, ...
        'DisplayName', sprintf('%s, \\zeta = %.3f (raw peaks, biased low)', ov.label_model, ovRaw.zeta_model));
    plot(ax, ov.t_meas_s, ov.peaks_meas_mm, 'o', 'MarkerSize', 8, 'LineWidth', 1.8, ...
        'Color', [0.85 0.1 0.1], 'DisplayName', [ov.label_data ', offset removed']);
    yline(ax, ov.ceiling_mm, ':', 'sensor ceiling ~41 mm', 'LineWidth', 1.2, ...
        'LabelHorizontalAlignment', 'left', 'DisplayName', 'sensor ceiling (41.08 mm - rest)');
    ylabel(ax, 'x - rest (mm)');
    title(ax, sprintf('%s (%s): measured \\zeta_{corr} = %.3f; peak residuals %s mm', ...
        trials{i}, roles{i}, ov.zeta_meas, mat2str(round(ov.resid_mm, 2))));
    if i == 1; legend(ax, 'Location', 'northeast', 'FontSize', 8); end
    for k = 1:numel(ov.resid_mm)
        resRows(end+1, :) = {trials{i}, roles{i}, k, ov.t_meas_s(k), ov.peaks_meas_mm(k), ...
            ov.t_model_s(k), ov.peaks_model_mm(k), ov.resid_mm(k), ov.resid_t_s(k), ...
            ov.zeta_meas, ov.zeta_model, ov.label_data, ov.label_model}; %#ok<SAGROW>
    end
    fprintf('      %-3s %-8s zeta_meas %.4f vs model %.4f; peak residuals (model - meas) %s mm, timing %s ms\n', ...
        trials{i}, roles{i}, ov.zeta_meas, ov.zeta_model, mat2str(round(ov.resid_mm, 3)), ...
        mat2str(round(1e3*ov.resid_t_s, 1)));
end
xlabel(tl, 't (s), measurement time axis; simulation starts at the first measured peak');
title(tl, 'Lab 1 overlay, OSCAR 7, 1200 g, medium springs (disengaged free decay)');
exportgraphics(fig, fullfile(figDir, 'cp1_lab1_overlay.png'), 'Resolution', 150);
close(fig);
Tres = cell2table(resRows, 'VariableNames', {'trial', 'role', 'peak', 't_meas_s', 'x_meas_mm', ...
    't_model_s', 'x_model_mm', 'resid_mm', 'resid_t_s', 'zeta_meas', 'zeta_model', 'data_source', 'model_source'});
writetable(Tres, fullfile(tabDir, 'lab1_overlay_residuals.csv'));

%% Part 4 (S2.7 REQ): dry-friction evidence, corrected zeta vs amplitude (1200 g, medium)
df = lab1_dry_friction(L1);
fprintf('\nS2.7  Corrected zeta vs first-peak amplitude, 1200 g medium runs [%s]: %s\n', df.label, df.trend);
for i = 1:numel(df.amp_mm)
    fprintf('      %-9s  %5.2f mm  ->  zeta_corr %.3f\n', df.pair_label{i}, df.amp_mm(i), df.zeta_corr(i));
end
fprintf('      %s\n', df.explanation{:});
fig = figure('Visible', 'off', 'Position', [100 100 640 420]);
theme(fig, 'light');
ax = axes(fig); hold(ax, 'on'); grid(ax, 'on');
plot(ax, df.amp_mm, df.zeta_corr, 'o-', 'LineWidth', 1.5, 'MarkerSize', 8, 'Color', [0.85 0.1 0.1], ...
    'DisplayName', [df.label ', offset removed']);
text(ax, df.amp_mm + 0.4, df.zeta_corr, df.pair_label, 'FontSize', 9);
xlabel(ax, 'first-peak amplitude of the pair, x - rest (mm)');
ylabel(ax, '\zeta_{corr} from log decrement of the pair');
title(ax, {'Apparent damping rises as amplitude falls: dry (Coulomb) friction', ...
    'viscous damping alone would give one \zeta at every amplitude'});
legend(ax, 'Location', 'northeast');
exportgraphics(fig, fullfile(figDir, 'cp1_dry_friction_zeta_vs_amplitude.png'), 'Resolution', 150);
close(fig);
fprintf('\nS2.7 [EXT] mixed viscous + Coulomb split (fit_mixed_damping): deferred until all [REQ] steps work (plan rule).\n');

%% Part 5 (S2.9): identify_oscar7 -> OSCAR 7 presets
id7 = identify_oscar7();
fprintf('\nS2.9  identify_oscar7 [%s]\n', id7.label);
fprintf('      m_extra   %.4f kg   (%s)\n', id7.m_extra, id7.source.m_extra);
fprintf('      k_small   %.1f N/m   (%s)\n', id7.k_small, id7.source.k_small);
fprintf('      k0_medium %.1f N/m   (%s)\n', id7.k0_medium, id7.source.k0_medium);
fprintf('      c0_medium %.3f N*s/m (%s)\n', id7.c0_medium, id7.source.c0_medium);
for nm = {'oscar7_1200g_medium', 'oscar7_600g_small', 'oscar7_800g_small', 'oscar7_1200g_small'}
    p = oscar_params(nm{1});
    fprintf('      preset %-20s m %.4f kg  k0 %6.1f N/m  c0 %6.3f N*s/m  zeta %.4f  wn %.2f rad/s\n', ...
        nm{1}, p.m, p.k0, p.c0, p.c0/(2*sqrt(p.m*p.k0)), sqrt(p.k0/p.m));
end
