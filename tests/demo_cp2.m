%DEMO_CP2  Checkpoint 2 demo: engaged motor/cable, step and sine (handout §6).
%   Part 1 (S3.3): OSCAR 7 engaged, required model m x'' + c0 x' + (k0+kc) x = kc ym(t),
%                  with an ASSUMED kc (= k0, not identifiable for OSCAR 7), driven by a
%                  prescribed ym step (10 mm) and a ym sine (10 mm, 2 Hz).
%   Part 1b (S3.2, EXT): TA engaged cart, required model vs Lab 2 Case C (cable damping cm):
%                  the numerator zero makes PO-based zeta biased low.
%   Later parts (S3.4-S3.9) are added as those steps are built.
%   Every number printed here is computed by functions in models/ and analysis/;
%   this script only calls them, prints and plots. Figures: report/figures/cp2_*.png.
%   Run:  startup_oscar; demo_cp2

root = startup_oscar();
figDir = fullfile(root, 'report', 'figures');

%% Part 1 (S3.3): engaged step and sine, input ym and output x on separate axes
p = oscar_params('oscar7_1200g_medium', 'engaged', true);
fprintf('S3.3  OSCAR 7 engaged, required model (no cable damping)\n');
fprintf('      m  = %8.4f kg      [%s]\n', p.m, p.src.m);
fprintf('      k0 = %8.1f N/m     [%s]\n', p.k0, p.src.k0);
fprintf('      c0 = %8.3f N*s/m   [%s]\n', p.c0, p.src.c0);
fprintf('      kc = %8.1f N/m     [%s]\n', p.kc, p.src.kc);
banner = [source_label('MODEL_ASSUMED') ' (ode45): OSCAR 7 m, k_0, c_0 from Lab 1; k_c ASSUMED = k_0'];

runs = struct( ...
    'name',  {'step', 'sine'}, ...
    'in',    {make_input('step_ym', 'Y0', 0.010, 't_s', 0.2), make_input('sine_ym', 'A', 0.010, 'f', 2)}, ...
    'tspan', {[0 2.5], [0 3]});

for r = runs
    res = oscar_simulate(p, r.in, r.tspan);
    ymm = unit_conv(res.ym, 'm', 'mm');
    xmm = unit_conv(res.x, 'm', 'mm');

    fig = figure('Visible', 'off', 'Position', [100 100 820 620]);
    theme(fig, 'light');
    tl = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact');
    title(tl, {sprintf('Engaged OSCAR 7, input y_m(t) \\rightarrow output x(t):  %s', r.in.desc), ...
        'm x'''' + c_0 x'' + (k_0 + k_c) x = k_c y_m(t)   (prescribed y_m, taut linear coupling, no cable damping)'}, ...
        'Interpreter', 'tex', 'FontSize', 10);
    subtitle(tl, ['Source: ' banner], 'Interpreter', 'tex', 'FontSize', 9);

    ax1 = nexttile(tl); grid(ax1, 'on'); hold(ax1, 'on');
    plot(ax1, res.t, ymm, 'Color', [0.85 0.33 0.10], 'LineWidth', 1.5, ...
        'DisplayName', 'input y_m(t), prescribed motor-side displacement');
    ylabel(ax1, 'input y_m (mm)'); legend(ax1, 'Location', 'southeast');

    ax2 = nexttile(tl); grid(ax2, 'on'); hold(ax2, 'on');
    plot(ax2, res.t, xmm, 'Color', [0 0.45 0.74], 'LineWidth', 1.5, ...
        'DisplayName', sprintf('output x(t), cart (%s, %d ode45 steps)', source_label('MODEL'), res.nsteps));
    if strcmp(r.name, 'step')
        yline(ax2, xmm(end), 'k:', sprintf('x at t = %g s: %.3f mm', res.t(end), xmm(end)), ...
            'LabelHorizontalAlignment', 'left', 'HandleVisibility', 'off');
    end
    xlabel(ax2, 't (s)'); ylabel(ax2, 'output x (mm)'); legend(ax2, 'Location', 'southeast');
    linkaxes([ax1 ax2], 'x');

    out = fullfile(figDir, sprintf('cp2_engaged_%s.png', r.name));
    exportgraphics(fig, out, 'Resolution', 150);
    close(fig);

    % plain read-outs of the simulated trace (no identification here; that is S3.6)
    late = res.t >= r.tspan(2) - 0.5;                     % last 0.5 s
    fprintf('      %-4s %-28s  x(end) = %7.3f mm, max|x| over last 0.5 s = %6.3f mm, ode45 steps %d -> %s\n', ...
        r.name, r.in.desc, xmm(end), max(abs(xmm(late))), res.nsteps, out);
end

%% Part 1b (S3.2, EXT): TA engaged cart, required model vs Case C (cable damping)
mm = @(v) unit_conv(v, 'm', 'mm');
Y0 = 0.010;
pR = oscar_params('ta_engaged_required');
pC = oscar_params('ta_caseC');
inC = make_input('step_ym', 'Y0', Y0, 't_s', 0.1);
rR = oscar_simulate(pR, inC, [0 4]);
rC = oscar_simulate(pC, inC, [0 4]);
k1 = pC.k0 + pC.kc;
z1 = (pC.c0 + pC.cm)/(2*sqrt(pC.m*k1));
xssC = pC.kc/k1 * Y0;
[~, xpC] = find_peaks_simple(rC.t, rC.x);
PO_C = 100*(xpC(1) - xssC)/xssC;
PO_zf = 100*exp(-z1*pi/sqrt(1 - z1^2));
zPO = -log(PO_C/100)/sqrt(pi^2 + log(PO_C/100)^2);
fprintf('\nS3.2  [EXT] TA engaged cart (%s settings), ym step %g mm\n', source_label('TA_SIM'), mm(Y0));
fprintf('      Case C: k1 = %g N/m, c1 = %g N*s/m, zeta1 = %.4f, xd(0+) = cm*Y0/m = %.1f mm/s\n', ...
    k1, pC.c0 + pC.cm, z1, mm(pC.cm*Y0/pC.m));
fprintf('      Case C PO = %.2f %%; a zero-free 2nd-order system with the same zeta1 gives %.2f %%\n', PO_C, PO_zf);
fprintf('      -> zeta from the Case C PO would be %.4f instead of %.4f: PO is not exact with cm (numerator zero)\n', ...
    zPO, z1);

fig = figure('Visible', 'off', 'Position', [100 100 760 460]);
theme(fig, 'light');
ax = axes(fig); hold(ax, 'on'); grid(ax, 'on');
plot(ax, rR.t, mm(rR.x), 'LineWidth', 1.4, 'DisplayName', ...
    sprintf('required model (c_m = 0): c_0 = %g, k_c = %g', pR.c0, pR.kc));
plot(ax, rC.t, mm(rC.x), 'LineWidth', 1.4, 'DisplayName', ...
    sprintf('Case C [EXT]: + c_m = %g N s/m  (PO %.1f %%)', pC.cm, PO_C));
yline(ax, mm(xssC), 'k--', sprintf('x_{ss} = %.0f mm', mm(xssC)), 'HandleVisibility', 'off');
yline(ax, mm(xssC)*(1 + PO_zf/100), ':', sprintf('zero-free peak, same \\zeta_1 (PO %.1f %%)', PO_zf), ...
    'HandleVisibility', 'off');
xlabel(ax, 't (s)'); ylabel(ax, 'cart displacement x (mm)');
title(ax, {sprintf('Input y_m step %g mm at %g s (prescribed)  \\rightarrow  output cart x', mm(Y0), inC.t_s), ...
    ['Source: ' source_label('MODEL') ' (ode45) with ' source_label('TA_SIM') ' parameters (m 1, k_0 40, k_c 40)']});
legend(ax, 'Location', 'southeast');
exportgraphics(fig, fullfile(figDir, 'cp2_caseC_vs_required_step.png'), 'Resolution', 150);
close(fig);
fprintf('      -> %s\n', fullfile(figDir, 'cp2_caseC_vs_required_step.png'));
