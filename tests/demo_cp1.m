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
