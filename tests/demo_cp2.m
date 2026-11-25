%DEMO_CP2  Checkpoint 2 demo: engaged motor/cable, step and sine (handout §6).
%   Part 1 (S3.3): OSCAR 7 engaged, required model m x'' + c0 x' + (k0+kc) x = kc ym(t),
%                  with an ASSUMED kc (= k0, not identifiable for OSCAR 7), driven by a
%                  prescribed ym step (10 mm) and a ym sine (10 mm, 2 Hz).
%   Part 1b (S3.2, EXT): TA engaged cart, required model vs Lab 2 Case C (cable damping cm):
%                  the numerator zero makes PO-based zeta biased low.
%   Part 2 (S3.4): DC motor alone, step response and Omega/U, Theta/U FRFs.
%   Part 3 (S3.5): idealized motor -> crank -> prescribed ym -> cart (motor_to_ym).
%   Part 4 (S3.6): step_metrics on simulated Lab 2 Part A steps, with applicability checks.
%   Part 5 (S3.7): Lab 2 Part A step files (TA SIMULATION) imported, metrics, model overlay, c comparison.
%   Part 6 (S3.8): Delta k, Delta c not reliably identifiable for OSCAR 7 (TA Case C settings quoted).
%   Part 7 (S3.9): friction in the engaged ym step and ym sine (TA cart, Fc ASSUMED): Coulomb stick band
%                  and amplitude-dependent gain vs equivalent viscous (fixed Xref).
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
    ylabel(ax1, 'input y_m (mm)'); headroom(ax1, ymm); legend(ax1, 'Location', 'northeast');

    ax2 = nexttile(tl); grid(ax2, 'on'); hold(ax2, 'on');
    plot(ax2, res.t, xmm, 'Color', [0 0.45 0.74], 'LineWidth', 1.5, ...
        'DisplayName', sprintf('output x(t), cart (%s, %d ode45 steps)', source_label('MODEL'), res.nsteps));
    if strcmp(r.name, 'step')
        yline(ax2, xmm(end), 'k:', sprintf('x at t = %g s: %.3f mm', res.t(end), xmm(end)), ...
            'LabelHorizontalAlignment', 'right', 'HandleVisibility', 'off');
    end
    xlabel(ax2, 't (s)'); ylabel(ax2, 'output x (mm)'); headroom(ax2, xmm); legend(ax2, 'Location', 'northeast');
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

%% Part 2 (S3.4): DC motor module on its own (tau omega' + omega = K u, theta' = omega)
pm = oscar_params('ta_engaged_required');               % every preset carries the same ASSUMED motor values
tau = pm.mot.tau;
K = pm.mot.K;
labM = source_label('MODEL_ASSUMED');
fprintf('\nS3.4  DC motor alone, states [omega; theta], input u (unit command)\n');
fprintf('      tau = %g s              [%s]\n', tau, pm.src.mot_tau);
fprintf('      K   = %g rad/s per unit  [%s]\n', K, pm.src.mot_K);

% ---- step u = 0.2 at 0.1 s ----
u0 = 0.2;
inU = make_input('step_u', 'u0', u0, 't_s', 0.1);
rM = oscar_simulate(pm, inU, [0 1], struct('subsystem', 'motor'));
late = rM.t >= 0.8;
slope = (rM.theta(end) - rM.theta(find(late, 1))) / (rM.t(end) - rM.t(find(late, 1)));
fprintf('      %s: omega(end) = %.4f rad/s (K u0 = %g), theta slope over the last 0.2 s = %.4f rad/s\n', ...
    inU.desc, rM.w(end), K*u0, slope);
fprintf('      Not a position servo: the pole at s = 0 makes theta ramp under a sustained command.\n');

fig = figure('Visible', 'off', 'Position', [100 100 860 680]);
theme(fig, 'light');
tl = tiledlayout(fig, 3, 1, 'TileSpacing', 'compact');
title(tl, {'DC motor alone: input u \rightarrow outputs \omega, \theta   (\tau \omega'' + \omega = K u,  \theta'' = \omega)', ...
    sprintf('Source: %s, ode45.  \\tau = %g s, K = %g rad/s per unit command: ASSUMED (OSCAR motor unknown)', ...
    labM, tau, K)}, 'FontSize', 10);
ax = nexttile(tl); grid(ax, 'on'); hold(ax, 'on');
plot(ax, rM.t, rM.input, 'LineWidth', 1.4, 'Color', [0.85 0.33 0.10]);
ylim(ax, [-0.1 1.1]*u0); ylabel(ax, 'input u (-)');
title(ax, sprintf('INPUT: command step u = %g at %g s', u0, inU.t_s));
ax2 = nexttile(tl); grid(ax2, 'on'); hold(ax2, 'on');
plot(ax2, rM.t, rM.w, 'LineWidth', 1.4, 'Color', [0 0.45 0.74]);
yline(ax2, K*u0, 'k--', sprintf('K u_0 = %g rad/s', K*u0), 'LabelHorizontalAlignment', 'right', ...
    'LabelVerticalAlignment', 'bottom');
ylim(ax2, [-0.05 1.15]*K*u0);
xline(ax2, inU.t_s + tau, 'k:', sprintf('t_s + \\tau (63 %%)'), 'LabelVerticalAlignment', 'bottom');
ylabel(ax2, '\omega (rad/s)'); title(ax2, 'OUTPUT 1: shaft speed \omega(t), first order, settles at K u_0');
ax3 = nexttile(tl); grid(ax3, 'on'); hold(ax3, 'on');
plot(ax3, rM.t, rM.theta, 'LineWidth', 1.4, 'Color', [0.47 0.67 0.19]);
ylabel(ax3, '\theta (rad)'); xlabel(ax3, 't (s)');
title(ax3, sprintf('OUTPUT 2: shaft angle \\theta(t) keeps ramping (slope %.2f rad/s): NOT a position servo', slope));
linkaxes([ax ax2 ax3], 'x');
exportgraphics(fig, fullfile(figDir, 'cp2_motor_step.png'), 'Resolution', 150);
close(fig);

% ---- FRFs: Omega/U and Theta/U, theory lines + ode45 sine-run markers ----
wLine = logspace(-1, 3, 400)';
fSim = [0.2 0.5 1 1/(2*pi*tau) 10 30];                   % Hz; 1/(2 pi tau) = the corner
io = {'Omega/U', 'Theta/U'};
fig = figure('Visible', 'off', 'Position', [100 100 900 620]);
theme(fig, 'light');
tl = tiledlayout(fig, 2, 2, 'TileSpacing', 'compact');
title(tl, {'DC motor FRFs: \Omega/U (speed) and \Theta/U (angle). Different outputs and units: never compare their gains', ...
    sprintf('Lines: %s, frf\\_theory.  Markers: %s, frf\\_by\\_simulation.  \\tau, K ASSUMED', ...
    labM, [source_label('MODEL') ' (ode45 sine runs)'])}, 'FontSize', 10);
for i = 1:2
    T = frf_theory(pm, wLine, io{i});
    S = frf_by_simulation(pm, io{i}, fSim);
    Tc = frf_theory(pm, 1/tau, io{i});
    axm = nexttile(tl, i); hold(axm, 'on'); grid(axm, 'on');
    loglog(axm, T.w, T.mag, 'LineWidth', 1.4, 'DisplayName', 'theory');
    loglog(axm, S.w, S.mag, 'o', 'MarkerSize', 7, 'LineWidth', 1.2, 'DisplayName', 'ode45 sine runs');
    set(axm, 'XScale', 'log', 'YScale', 'log');
    xline(axm, 1/tau, 'k:', sprintf('1/\\tau = %g rad/s', 1/tau), 'HandleVisibility', 'off', ...
        'LabelVerticalAlignment', 'bottom', 'LabelHorizontalAlignment', 'right');
    ylabel(axm, sprintf('|%s|  (%s)', io{i}, T.units));
    title(axm, sprintf('%s  (%s \\rightarrow %s)', io{i}, strtrim(strtok(T.input_name, '(')), strtrim(strtok(T.output_name, '('))));
    legend(axm, 'Location', 'southwest');
    axp = nexttile(tl, i + 2); hold(axp, 'on'); grid(axp, 'on');
    semilogx(axp, T.w, T.phase_deg, 'LineWidth', 1.4);
    semilogx(axp, S.w, S.phase_deg, 'o', 'MarkerSize', 7, 'LineWidth', 1.2);
    set(axp, 'XScale', 'log');
    xline(axp, 1/tau, 'k:', 'HandleVisibility', 'off');
    ylabel(axp, 'phase (deg)'); xlabel(axp, '\omega (rad/s)');
    yticks(axp, -180:45:0); ylim(axp, [-185 5]);
    fprintf('      %-7s theory at 1/tau: |H| = %.4f %s, phase %.2f deg; sim vs theory max gain err %.1e (rel), max phase err %.3f deg\n', ...
        io{i}, Tc.mag, T.units, Tc.phase_deg, max(abs(S.mag ./ frf_theory(pm, S.w, io{i}).mag - 1)), ...
        max(abs(S.phase_deg - frf_theory(pm, S.w, io{i}).phase_deg)));
end
exportgraphics(fig, fullfile(figDir, 'cp2_motor_frf.png'), 'Resolution', 150);
close(fig);
fprintf('      -> %s, %s\n', fullfile(figDir, 'cp2_motor_step.png'), fullfile(figDir, 'cp2_motor_frf.png'));

%% Part 3 (S3.5): idealized motor -> crank -> prescribed ym -> cart
% (a) prescribed ym step vs (b) motor command step -> theta keeps rotating -> crank ym = A sin(theta)
pT = oscar_params('ta_engaged_required');               % TA engaged cart: fn = 1.42 Hz, light damping
wn = sqrt((pT.k0 + pT.kc)/pT.m);
banner3 = ['Actuator displacement is prescribed; no cable-load feedback on the motor. ' ...
    'No quantitative PWM\rightarrowcart prediction is claimed.'];
fprintf('\nS3.5  Idealized motor -> crank -> cart (%s cart settings, %s motor)\n', ...
    source_label('TA_SIM'), source_label('MODEL_ASSUMED'));
fprintf('      Actuator displacement is prescribed; no cable-load feedback on the motor. No quantitative PWM->cart prediction is claimed.\n');

% (a) motor-position step: ym jumps 10 mm (an ideal position actuator)
inA = make_input('step_ym', 'Y0', 0.010, 't_s', 0.2);
rA = oscar_simulate(pT, inA, [0 20]);
xssA = frf_theory(pT, 0, 'X/Ym').H0 * 0.010;
fprintf('      (a) %s: x(end) = %.3f mm (kc/(k0+kc) Y0 = %.3f mm)\n', inA.desc, mm(rA.x(end)), mm(xssA));

% (b) motor command step chosen so the crank turns at the cart's natural frequency
u0b = wn / pT.mot.K;
inB_u = make_input('step_u', 'u0', u0b, 't_s', 0);
inB = motor_to_ym(pT, inB_u, [0 20]);
rB = oscar_simulate(pT, inB, [0 20]);
lastB = rB.t >= rB.t(end) - 2*2*pi/wn;
XampB = (max(rB.x(lastB)) - min(rB.x(lastB)))/2;
XexpB = frf_theory(pT, wn, 'X/Ym').mag * pT.mot.A;
fprintf(['      (b) u step %.4f at 0 s -> motor speed K u0 = %.3f rad/s -> crank ym sine at %.4f Hz ' ...
    '(cart fn = %.4f Hz), A = %g mm\n'], u0b, pT.mot.K*u0b, pT.mot.K*u0b/(2*pi), wn/(2*pi), mm(pT.mot.A));
fprintf(['          cart amplitude over the last 2 cycles = %.2f mm; steady-state |X/Ym(j wn)| A = %.2f mm ' ...
    '(build-up time constant 1/(zeta wn) = %.2f s); %d ode45 steps\n'], ...
    mm(XampB), mm(XexpB), 2*pT.m/pT.c0, rB.nsteps);

fig = figure('Visible', 'off', 'Position', [100 100 1100 640]);
theme(fig, 'light');
tl = tiledlayout(fig, 2, 2, 'TileSpacing', 'compact');
title(tl, {'Idealized motor + cart:  (a) prescribed y_m step   vs   (b) motor command step \rightarrow crank y_m = A sin \theta', ...
    banner3, ...
    sprintf('Source: %s (ode45). Cart: %s values m 1, k_0 40, c_0 0.8, k_c 40.  Motor \\tau %g s, K %g, crank A %g mm: ASSUMED', ...
    source_label('MODEL'), source_label('TA_SIM'), pT.mot.tau, pT.mot.K, mm(pT.mot.A))}, 'FontSize', 10);
ax = nexttile(tl, 1); grid(ax, 'on'); hold(ax, 'on');
plot(ax, rA.t, mm(rA.ym), 'LineWidth', 1.4, 'Color', [0.85 0.33 0.10]);
headroom(ax, mm(rA.ym)); ylabel(ax, 'input y_m (mm)');
title(ax, '(a) INPUT: prescribed y_m step 10 mm at 0.2 s');
ax2 = nexttile(tl, 3); grid(ax2, 'on'); hold(ax2, 'on');
plot(ax2, rA.t, mm(rA.x), 'LineWidth', 1.4, 'Color', [0 0.45 0.74]);
yline(ax2, mm(xssA), 'k--', sprintf('k_c/(k_0+k_c) Y_0 = %.1f mm', mm(xssA)), 'LabelHorizontalAlignment', 'right');
headroom(ax2, mm(rA.x)); ylabel(ax2, 'output cart x (mm)'); xlabel(ax2, 't (s)');
title(ax2, '(a) OUTPUT: cart rings, then settles');
ax3 = nexttile(tl, 2); grid(ax3, 'on'); hold(ax3, 'on');
plot(ax3, rB.t, mm(rB.ym), 'LineWidth', 1.0, 'Color', [0.85 0.33 0.10]);
headroom(ax3, mm(rB.ym)); ylabel(ax3, 'input y_m (mm)');
title(ax3, sprintf('(b) INPUT: u step %.3f \\rightarrow y_m = A sin\\theta at %.2f Hz', ...
    u0b, pT.mot.K*u0b/(2*pi)));
ax4 = nexttile(tl, 4); grid(ax4, 'on'); hold(ax4, 'on');
plot(ax4, rB.t, mm(rB.x), 'LineWidth', 1.0, 'Color', [0 0.45 0.74]);
yline(ax4, mm(XexpB), 'k--', sprintf('steady state |X/Y_m(j\\omega_n)| A = %.1f mm', mm(XexpB)), ...
    'LabelHorizontalAlignment', 'left');
yline(ax4, -mm(XexpB), 'k--', 'HandleVisibility', 'off');
headroom(ax4, mm(rB.x)); ylabel(ax4, 'output cart x (mm)'); xlabel(ax4, 't (s)');
title(ax4, '(b) OUTPUT: crank at the cart''s f_n \rightarrow resonance build-up');
linkaxes([ax ax2], 'x'); linkaxes([ax3 ax4], 'x');
exportgraphics(fig, fullfile(figDir, 'cp2_motor_to_cart.png'), 'Resolution', 150);
close(fig);
fprintf('      -> %s\n', fullfile(figDir, 'cp2_motor_to_cart.png'));

%% Part 4 (S3.6): step metrics only where valid (Lab 2 manual §6.1)
% Simulated Part A steps (MODEL with the TA SIMULATION settings m 1, k 80, F0 4 N). The TA files are S3.7.
fprintf('\nS3.6  Step metrics, %s with %s parameters (Case A direct force F0 = 4 N at 1 s)\n', ...
    source_label('MODEL'), source_label('TA_SIM'));
fprintf('      %-13s %8s %8s %8s %8s %8s %10s %12s\n', 'case', 'PO (%)', 'tp (s)', 'Td (s)', 'zeta1', 'wn1', 'rise (s)', 'settle (s)');
for n = {'ta_partA_c4', 'ta_partA_c20'}
    pA = oscar_params(n{1});
    rS6 = oscar_simulate(pA, make_input('step_F', 'F0', 4, 't_s', 1), [0 11]);
    sm = step_metrics(rS6.t, rS6.x, 1);
    fprintf('      %-13s %8.3f %8.4f %8.4f %8.4f %8.4f %10.4f %12.4f\n', n{1}, sm.PO, sm.tp, sm.Td, ...
        sm.zeta1, sm.wn1, sm.rise_10_90, sm.settling_2pct);
    for k = 1:numel(sm.reason)
        fprintf('        note: %s\n', sm.reason{k});
    end
end
fprintf('      (NaN = not applicable; definitions: step_metrics(...).definitions)\n');

%% Part 5 (S3.7): Lab 2 Part A step import and comparison (TA SIMULATION, not hardware)
% Part A is a direct-force step (Case A) on a two-spring cart, not the motor-engaged OSCAR.
dA = fullfile(root, 'data', 'lab2', 'partA_step');
files = {'partA_step_trial1_c4.csv', 'partA_step_trial2_c20.csv'};
tabDir = fullfile(root, 'report', 'tables');
fprintf('\nS3.7  Lab 2 Part A step files (%s): input F [N] -> output cart x [m]\n', source_label('TA_SIM'));
fprintf('      Part A is a direct-force step (Case A) on a two-spring cart, not the motor-engaged OSCAR.\n');
rows = {};
fig = figure('Visible', 'off', 'Position', [100 100 1100 640]);
theme(fig, 'light');
tl = tiledlayout(fig, 2, 2, 'TileSpacing', 'compact');
title(tl, {'Lab 2 Part A: direct-force step (Case A) on a two-spring cart, NOT the motor-engaged OSCAR', ...
    sprintf('Markers: %s (every 20th sample).  Line: %s (ode45) with the file''s own m, k, c, F_0, onset', ...
    source_label('TA_SIM'), source_label('MODEL'))}, 'FontSize', 10);
for i = 1:2
    L = load_lab2_sim(fullfile(dA, files{i}));
    P = L.params;
    pA = oscar_params('ta_partA_c4', 'm', P.m_kg, 'k0', P.k_total_N_m, 'c0', P.c_N_s_m);
    rA5 = oscar_simulate(pA, make_input('step_F', 'F0', P.step_force_N, 't_s', P.step_onset_s), [L.t_s(1) L.t_s(end)]);
    cmp = compare_model_data(rA5, L);
    smD = step_metrics(L.t_s, L.x_m, P.step_onset_s);
    smM = step_metrics(rA5.t, rA5.x, P.step_onset_s);
    fprintf('      trial %d (%s): m %g kg, k %g N/m, c %g N*s/m, F0 %g N at %g s; %d samples\n', ...
        i, files{i}, P.m_kg, P.k_total_N_m, P.c_N_s_m, P.step_force_N, P.step_onset_s, L.n);
    fprintf('        model vs TA: RMSE %.2e mm, max |r| %.2e mm\n', cmp.rmse_mm, cmp.maxabs_mm);
    for src = {'TA SIMULATION', 'MODEL'}
        if strcmp(src{1}, 'MODEL'); sm = smM; else; sm = smD; end
        note = strjoin(sm.reason, ' ');
        rows(end+1, :) = {i, P.c_N_s_m, src{1}, sm.PO, sm.tp, sm.Td, sm.zeta1, sm.wn1, ...
            sm.rise_10_90, sm.settling_2pct, note}; %#ok<SAGROW>
        fprintf('        %-13s PO %7.3f %%  tp %.4f  Td %.4f  zeta1 %.4f  wn1 %.4f  rise %.4f  settle %.4f\n', ...
            src{1}, sm.PO, sm.tp, sm.Td, sm.zeta1, sm.wn1, sm.rise_10_90, sm.settling_2pct);
    end
    if ~isempty(smD.reason)
        fprintf('        note: %s\n', strjoin(smD.reason, ' '));
    end
    k20 = 1:20:L.n;
    axF = nexttile(tl, i); grid(axF, 'on'); hold(axF, 'on');
    plot(axF, L.t_s(k20), L.F_N(k20), '.', 'Color', [0.85 0.33 0.10], 'MarkerSize', 8, 'DisplayName', source_label('TA_SIM'));
    plot(axF, rA5.t, rA5.input, '-', 'Color', [0.3 0.3 0.3], 'LineWidth', 1, 'DisplayName', source_label('MODEL'));
    headroom(axF, L.F_N); ylabel(axF, 'input F (N)'); legend(axF, 'Location', 'northeast');
    title(axF, sprintf('Trial %d (c = %g N s/m): INPUT force step %g N', i, P.c_N_s_m, P.step_force_N));
    axX = nexttile(tl, i + 2); grid(axX, 'on'); hold(axX, 'on');
    plot(axX, L.t_s(k20), mm(L.x_m(k20)), 'o', 'MarkerSize', 3, 'Color', [0.85 0.33 0.10], 'DisplayName', source_label('TA_SIM'));
    plot(axX, rA5.t, mm(rA5.x), '-', 'Color', [0 0.45 0.74], 'LineWidth', 1.2, ...
        'DisplayName', sprintf('%s, RMSE %.1e mm', source_label('MODEL'), cmp.rmse_mm));
    headroom(axX, mm(L.x_m)); ylabel(axX, 'output cart x (mm)'); xlabel(axX, 't (s)');
    legend(axX, 'Location', 'northeast');
    if smD.applicable.PO
        title(axX, sprintf('OUTPUT x: PO %.2f %%, \\zeta_1 %.4f, \\omega_{n1} %.3f rad/s', smD.PO, smD.zeta1, smD.wn1));
    else
        title(axX, 'OUTPUT x: no overshoot \rightarrow PO, \zeta_1, \omega_{n1} not applicable');
    end
    linkaxes([axF axX], 'x');
    if i == 2
        L2t2 = L;                                        % kept for the c comparison below
    end
end
exportgraphics(fig, fullfile(figDir, 'cp2_lab2_partA.png'), 'Resolution', 150);
close(fig);
Tm = cell2table(rows, 'VariableNames', {'trial', 'c_N_s_m', 'source', 'PO_pct', 'tp_s', 'Td_s', 'zeta1', ...
    'wn1_rad_s', 'rise_10_90_s', 'settling_2pct_s', 'note'});
writetable(Tm, fullfile(tabDir, 'cp2_partA_metrics.csv'));

% ---- "compare trial simulations" for the monotonic trial 2 ----
P = L2t2.params;
cs = [10 20 30];
fig = figure('Visible', 'off', 'Position', [100 100 860 480]);
theme(fig, 'light');
ax = axes(fig); grid(ax, 'on'); hold(ax, 'on');
k20 = 1:20:L2t2.n;
plot(ax, L2t2.t_s(k20), mm(L2t2.x_m(k20)), 'ko', 'MarkerSize', 3, 'DisplayName', [source_label('TA_SIM') ' trial 2']);
rmseC = zeros(size(cs));
for j = 1:numel(cs)
    pC5 = oscar_params('ta_partA_c4', 'm', P.m_kg, 'k0', P.k_total_N_m, 'c0', cs(j));
    rC5 = oscar_simulate(pC5, make_input('step_F', 'F0', P.step_force_N, 't_s', P.step_onset_s), [L2t2.t_s(1) L2t2.t_s(end)]);
    rmseC(j) = compare_model_data(rC5, L2t2).rmse_mm;
    plot(ax, rC5.t, mm(rC5.x), 'LineWidth', 1.3, 'DisplayName', ...
        sprintf('%s c = %g N s/m (\\zeta = %.3f): RMSE %.3g mm', source_label('MODEL'), cs(j), ...
        cs(j)/(2*sqrt(P.m_kg*P.k_total_N_m)), rmseC(j)));
end
[~, jBest] = min(rmseC);
xlim(ax, [P.step_onset_s - 0.2, P.step_onset_s + 3]);
headroom(ax, mm(L2t2.x_m)); xlabel(ax, 't (s)'); ylabel(ax, 'cart x (mm)');
legend(ax, 'Location', 'southeast');
title(ax, {'Trial 2 is monotonic: \zeta is not identifiable from PO, so compare whole-curve RMSE', ...
    sprintf('Best: c = %g N s/m (selected by RMSE over the record, not by PO). Case A direct force, not the OSCAR', cs(jBest))});
exportgraphics(fig, fullfile(figDir, 'cp2_lab2_partA_trial2_c_compare.png'), 'Resolution', 150);
close(fig);
fprintf('      trial 2, compare trial simulations: c = %s N*s/m -> RMSE %s mm; best c = %g\n', ...
    mat2str(cs), mat2str(rmseC, 3), cs(jBest));
fprintf('      A single zeta is not identifiable from PO for a monotonic response; c = %g is selected by whole-curve RMSE, not by PO.\n', cs(jBest));
fprintf('      -> %s, %s, %s\n', fullfile(figDir, 'cp2_lab2_partA.png'), ...
    fullfile(figDir, 'cp2_lab2_partA_trial2_c_compare.png'), fullfile(tabDir, 'cp2_partA_metrics.csv'));

%% Part 6 (S3.8): Delta k, Delta c between Lab 1 and Lab 2 (not reliably identifiable for OSCAR 7)
R6 = delta_kc();
fprintf('\nS3.8  Delta k, Delta c for OSCAR 7: %s\n', R6.status);
fprintf('      %s\n', R6.reason);
fprintf('      TA Case C simulator settings [%s], quoted only, not identified results:\n', R6.ta_label);
fprintf('      Delta k = %g N/m (kc = km), Delta c = %g N*s/m (cm)\n', R6.ta_setting_dk, R6.ta_setting_dc);
rows6 = { ...
    R6.quantity{1}, R6.value_oscar7(1), R6.status, R6.ta_setting_dk, R6.units{1}, R6.ta_label, R6.reason; ...
    R6.quantity{2}, R6.value_oscar7(2), R6.status, R6.ta_setting_dc, R6.units{2}, R6.ta_label, R6.reason};
Tk = cell2table(rows6, 'VariableNames', {'quantity', 'value_oscar7', 'status', ...
    'ta_simulator_setting', 'units', 'ta_label', 'reason'});
writetable(Tk, fullfile(tabDir, 'cp2_delta_k_c.csv'));
fprintf('      -> %s\n', fullfile(tabDir, 'cp2_delta_k_c.csv'));

%% Part 7 (S3.9): friction in the engaged ym step and ym sine (TA cart, Fc ASSUMED)
% Coulomb friction stops the cart inside the band x_ss +- Fc/(k0+kc); an equivalent viscous damper never
% does. In a sine, Coulomb makes the gain X/Ym depend on the amplitude; a viscous damper with a FIXED
% reference amplitude Xref (a linear damper) does not. With the AUTOMATIC Xref = |H|*A, c_eq ~ 1/A and the
% gain changes with A like a describing function: shown as a third curve.
Fc7 = 0.05;                                   % N, ASSUMED (illustrative; no friction was measured for the TA cart)
Xref7 = 0.003; f7 = 1;                        % FIXED eqviscous reference amplitude [m] and frequency [Hz], ASSUMED
Y07 = 0.010;
pOff = oscar_params('ta_engaged_required');
pV = oscar_params('ta_engaged_required', 'fric.on', true, 'fric.Fc', Fc7);
pV.fric.model = 'eqviscous';
pC7 = pV; pC7.fric.model = 'coulomb_stick';
pVfix = pV; pVfix.fric.Xref = Xref7; pVfix.fric.wref = 2*pi*f7;
inS = make_input('step_ym', 'Y0', Y07, 't_s', 0.2);
rO = oscar_simulate(pOff, inS, [0 40]);
rV = oscar_simulate(pV, inS, [0 40]);
rC = oscar_simulate(pC7, inS, [0 40]);
Bd = friction_stick_band(pC7, Y07);
fprintf('\nS3.9  Friction in the engaged cart (TA engaged cart, MODEL (assumed parameters)); Fc = %g N is ASSUMED\n', Fc7);
fprintf('      D9: OSCAR 7 c0 already has friction folded in, so friction ON with it would double count; the TA cart is used.\n');
fprintf('      ym step Y0 = %g mm: x_ss = %.4f mm, Coulomb band x_ss +- Fc/(k0+kc) = +-%.4f mm [%.4f, %.4f] mm\n', ...
    mm(Y07), mm(Bd.x_ss), mm(Bd.half_width), mm(Bd.lo), mm(Bd.hi));
fprintf('      final x: OFF %.4f mm, eqviscous (c_eq = %.3f N*s/m) %.4f mm, Coulomb %.4f mm (offset from x_ss %+.4f mm, inside band: %d, stick events %d)\n', ...
    mm(rO.x(end)), rV.c_eq(1), mm(rV.x(end)), mm(rC.x(end)), mm(rC.x(end) - Bd.x_ss), ...
    abs(rC.x(end) - Bd.x_ss) <= Bd.half_width + 1e-9, rC.stick.n_stick);

amps = [0.002 0.005 0.010];                   % ym sine amplitudes [m]
gOff = frf_theory(pOff, 2*pi*f7, 'X/Ym').mag;
gV = zeros(size(amps)); gVa = gV; gC = gV;
for i = 1:numel(amps)
    gVa(i) = friction_sine_gain(pV, amps(i), f7).G;       % automatic Xref = |H|*A
    gV(i)  = friction_sine_gain(pVfix, amps(i), f7).G;    % fixed Xref
    gC(i)  = friction_sine_gain(pC7, amps(i), f7).G;      % Coulomb
end
fprintf('      ym sine at %g Hz, gain X/Ym [m/m] (input ym, output x), friction-free |H| = %.4f:\n', f7, gOff);
fprintf('      %-36s', 'amplitude A (mm)'); fprintf('%10.1f', mm(amps)); fprintf('\n');
fprintf('      %-36s', 'eqviscous, FIXED Xref = 3 mm'); fprintf('%10.4f', gV); fprintf('   (identical: linear damper)\n');
fprintf('      %-36s', 'eqviscous, automatic Xref = |H|*A'); fprintf('%10.4f', gVa); fprintf('   (describing function)\n');
fprintf('      %-36s', 'Coulomb (stick-slip)'); fprintf('%10.4f', gC); fprintf('   (amplitude dependent)\n');

fig = figure('Visible', 'off', 'Position', [100 100 860 680]);
theme(fig, 'light');
tl = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact');
title(tl, {'Friction in the engaged cart: ym step (top) and ym sine gain X/Y_m vs amplitude (bottom)', ...
    sprintf('m x'''' + c_0 x'' + (k_0+k_c) x + F_f = k_c y_m;  F_c = %g N (ASSUMED);  TA engaged cart, no friction was measured', Fc7)}, ...
    'FontSize', 10);
subtitle(tl, ['Source: ' source_label('MODEL_ASSUMED') ' (ode45; TA preset parameters, Fc ASSUMED)'], 'FontSize', 9);
ax = nexttile(tl); hold(ax, 'on'); grid(ax, 'on');
cOff = [0 0.447 0.741]; cVa = [0.850 0.325 0.098]; cCo = [0.929 0.694 0.125]; cVf = [0.494 0.184 0.556];  % one colour per model, both panels
plot(ax, rO.t, mm(rO.x), 'Color', cOff, 'LineWidth', 1.3, 'DisplayName', 'friction OFF');
plot(ax, rV.t, mm(rV.x), 'Color', cVa, 'LineWidth', 1.3, 'DisplayName', sprintf('equivalent viscous (automatic X_{ref}), c_{eq} = %.2f N s/m', rV.c_eq(1)));
plot(ax, rC.t, mm(rC.x), 'Color', cCo, 'LineWidth', 1.6, 'DisplayName', 'Coulomb (stick-slip)');
tBand = [0 8];
plot(ax, tBand, mm(Bd.x_ss)*[1 1], 'k--', 'DisplayName', sprintf('x_{ss} = %.3f mm', mm(Bd.x_ss)));
plot(ax, tBand, mm(Bd.lo)*[1 1], ':', 'Color', [0.4 0.4 0.4], 'LineWidth', 1.2, 'DisplayName', ...
    sprintf('Coulomb stick band edges x_{ss} \\pm F_c/(k_0+k_c) = \\pm%.3f mm', mm(Bd.half_width)));
plot(ax, tBand, mm(Bd.hi)*[1 1], ':', 'Color', [0.4 0.4 0.4], 'LineWidth', 1.2, 'HandleVisibility', 'off');   % same style as the lower edge: one legend entry
xlim(ax, tBand); xlabel(ax, 't (s)'); ylabel(ax, 'output x (mm), input y_m step 10 mm');
ylim(ax, [0 15]);                                 % headroom: legend sits top right, clear of the curves
legend(ax, 'Location', 'northeast');
title(ax, sprintf('Step: Coulomb stops %.3f mm from x_{ss}, inside the band; viscous and OFF reach x_{ss}', ...
    abs(mm(rC.x(end) - Bd.x_ss))), 'FontSize', 9);
ax = nexttile(tl); hold(ax, 'on'); grid(ax, 'on');
plot(ax, mm(amps([1 end])), gOff*[1 1], 'k--', 'DisplayName', 'friction OFF, closed-form |H|');
plot(ax, mm(amps), gV, 's-', 'Color', cVf, 'LineWidth', 1.3, 'DisplayName', 'equivalent viscous, FIXED X_{ref} = 3 mm (flat)');
plot(ax, mm(amps), gVa, 'd--', 'Color', cVa, 'LineWidth', 1.1, 'DisplayName', 'equivalent viscous, automatic X_{ref} = |H| A');
plot(ax, mm(amps), gC, 'o-', 'Color', cCo, 'LineWidth', 1.6, 'DisplayName', 'Coulomb (stick-slip)');
xlabel(ax, 'ym sine amplitude A (mm), 1 Hz'); ylabel(ax, 'gain X/Y_m (m/m), input y_m, output x');
legend(ax, 'Location', 'southeast');
title(ax, 'Sine: Coulomb gain depends on amplitude; a fixed-X_{ref} viscous damper does not', 'FontSize', 9);
exportgraphics(fig, fullfile(figDir, 'cp2_friction_step_sine.png'), 'Resolution', 150);
close(fig);
fprintf('      -> %s\n', fullfile(figDir, 'cp2_friction_step_sine.png'));

%% Closing summary (S3.10)
fprintf('\nCheckpoint 2 demo complete (parts 1-7). Figures written to %s:\n', figDir);
fprintf('      cp2_engaged_step.png, cp2_engaged_sine.png, cp2_caseC_vs_required_step.png, cp2_motor_step.png,\n');
fprintf('      cp2_motor_frf.png, cp2_motor_to_cart.png, cp2_lab2_partA.png, cp2_lab2_partA_trial2_c_compare.png,\n');
fprintf('      cp2_friction_step_sine.png\n');
fprintf('Tables written to %s: cp2_partA_metrics.csv, cp2_delta_k_c.csv\n\n', tabDir);

% =========================================================================
function headroom(ax, y)
% Y-limits with a 45 % margin above the data, so a 'northeast' legend never covers
% the curve and a step's top level does not sit on the axes edge. Plotting only.
lo = min(y); hi = max(y);
d = max(hi - lo, eps);
ylim(ax, [lo - 0.08*d, hi + 0.45*d]);
end
