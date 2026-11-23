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
