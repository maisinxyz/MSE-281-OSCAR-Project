%DEMO_CP4  Checkpoint 4 demo: full digital twin (handout §8).
%   Parts:  Part 1 (S5.2) friction study;  Part 2 (S5.7) accelerometer + RC filter study;
%           closing summary (S5.8) printing the CP4 answers from the variables computed above.
%   Outputs: report/figures/cp4_friction_*.png (4), cp4_sensor_time.png, cp4_sensor_reading_only.png,
%            cp4_sensor_frf.png; tables report/tables/cp4_friction_peaks.csv, cp4_sensor_tradeoff.csv.
%   Part 1 (S5.2): friction study, mirroring the Week 3 friction lecture (docs/Friction.pdf).
%     (a) free decay at two release amplitudes: viscous, Coulomb (coulomb_stick), mixed (slide 8);
%         time plots + positive-peak amplitude vs peak number (straight line = Coulomb, geometric = viscous)
%     (b) phase plane x vs xdot, viscous vs Coulomb, with the +-Fc/k stick band marked
%     (c) step behaviour: cites S3.9 (cp2_friction_step_sine.png), prints the stick band only
%     (d) amplitude effect: apparent zeta (log decrement of successive peaks) vs amplitude
%     (e) REAL OSCAR 7 Lab 1 offset-corrected peaks (1200 g, medium springs) on a normalized
%         peak/first-peak axis next to the normalized lecture curves
%   The lecture example (m 1 kg, k 50 N/m, Fc 0.5 N) is NOT OSCAR: label "lecture example (not OSCAR), MODEL".
%   D9: OSCAR 7's Lab 1 c0 already contains friction, so friction is never switched on with an OSCAR 7
%   preset here; the OSCAR 7 data appear only as measured peaks. All Fc values are ASSUMED/illustrative.
%   Every number is computed by functions in models/ and analysis/; this script calls, prints and plots.
%   Figures: report/figures/cp4_friction_*.png, table: report/tables/cp4_friction_peaks.csv.
%   Part 2 (S5.7): TA engaged preset, 10 mm ym step, full twin (subsystem 'full', ode45):
%     (a) true cart xdd vs a_hat vs vf for za = 0.02/0.7 and R = 1e4/1e5 ohm, with a 50 ms zoom;
%     (b) "changes the reading only": wa 800 -> 300 and R x10 leave the cart x unchanged; control Fc 0 -> 0.05 N moves it;
%     (c) FRFs Ahat/Xdd, Vf/Va, Vf/Xdd (frf_theory lines, frf_by_simulation markers), separate axes per I/O pair;
%     (d) RC trade-off table: fc, lag at the cart frequencies, attenuation at 50 Hz.
%   Sensor and RC values are ILLUSTRATIVE (virtual sensor, not MPU-6050 settings); sens.g = 1 V/(m/s^2) is ASSUMED.
%   Run:  startup_oscar; demo_cp4

root = startup_oscar();
figDir = fullfile(root, 'report', 'figures');
tabDir = fullfile(root, 'report', 'tables');
mm = @(v) unit_conv(v, 'm', 'mm');

%% Part 1 (S5.2): friction study
lecLabel = 'lecture example (not OSCAR), MODEL';
mL = 1; kL = 50; FcL = 0.5; cV = 1.0; cMix = 0.5;      % lecture cart; cV = plain viscous damper (no friction)
x0s = [0.25 0.10];                                      % release amplitudes [m]
names = {'viscous', 'Coulomb', 'mixed'};
cols = [0 0.447 0.741; 0.850 0.325 0.098; 0.494 0.184 0.556];   % viscous blue, Coulomb orange, mixed purple (all panels)
band = FcL/kL;                                          % stick band half width [m]
pm = @(c, on, model) lecParams(mL, kL, c, on, FcL, model);
P = {pm(cV, false, 'coulomb_stick'), pm(0, true, 'coulomb_stick'), pm(cMix, true, 'coulomb_stick')};
tf = 14;
R = cell(numel(x0s), 3); TP = R; XP = R;
for i = 1:numel(x0s)
    for j = 1:3
        R{i, j} = oscar_simulate(P{j}, make_input('free', 'x0', x0s(i)), [0 tf], struct('dt', 1e-3));
        [tpk, xpk] = find_peaks_simple(R{i, j}.t, R{i, j}.x);
        TP{i, j} = [0 tpk]; XP{i, j} = [x0s(i) xpk];     % the release x0 (t = 0, sample endpoint) is peak number 1
    end
end

fprintf('S5.2  Friction study   [%s]\n', lecLabel);
fprintf('      cart m = %g kg, k = %g N/m, Fc = %g N (lecture), viscous c = %g N s/m, mixed c = %g N s/m + Fc; stick band Fc/k = %.4f m\n', ...
    mL, kL, FcL, cV, cMix, band);
fprintf('      (a) positive peaks, drop per cycle and successive-peak ratio:\n');
tabRows = {};
for i = 1:numel(x0s)
    for j = 1:3
        xp = XP{i, j}; n = numel(xp);
        d = -diff(xp); q = xp(2:end)./xp(1:end-1);
        fprintf('      x0 = %.2f m, %-8s %2d peaks, first (release) %.4f m, drop/cycle %s m, ratio %s\n', x0s(i), names{j}, n, xp(1), ...
            vec(d, '%.4f'), vec(q, '%.3f'));
        for k = 1:n
            tabRows(end+1, :) = {x0s(i), names{j}, k, TP{i, j}(k), xp(k), xp(k)/xp(1)}; %#ok<SAGROW>
        end
    end
    dC = -diff(XP{i, 2});
    fprintf('        Coulomb drop = %.6f m (theory 4Fc/k = %.4f m, spread %.1e m); final rest x = %.4f m, |x| <= Fc/k: %d, sticks %d\n', ...
        mean(dC), 4*band, max(dC) - min(dC), R{i, 2}.x(end), abs(R{i, 2}.x(end)) <= band*(1+1e-6), R{i, 2}.stick.n_stick);
    qV = XP{i, 1}(2:end)./XP{i, 1}(1:end-1);
    fprintf('        viscous ratio spread %.1e (constant = geometric; CROSS-CHECK closed form exp(-2 pi zeta/sqrt(1-zeta^2)) = %.4f)\n', ...
        max(qV) - min(qV), exp(-2*pi*(cV/(2*sqrt(mL*kL)))/sqrt(1 - (cV/(2*sqrt(mL*kL)))^2)));
end
Tt = cell2table(tabRows, 'VariableNames', {'x0_m', 'model', 'peak_no', 't_s', 'peak_m', 'peak_over_first'});
Tt.source = repmat({lecLabel}, height(Tt), 1);
writetable(Tt, fullfile(tabDir, 'cp4_friction_peaks.csv'));
fprintf('      -> %s\n', fullfile(tabDir, 'cp4_friction_peaks.csv'));

% ---- Figure 1: time plots + peak vs number
fig = figure('Visible', 'off', 'Position', [100 100 1000 720]);
theme(fig, 'light');
tl = tiledlayout(fig, 2, 2, 'TileSpacing', 'compact');
title(tl, sprintf('Free decay, three friction models: m = %g kg, k = %g N/m, F_c = %g N, viscous c = %g, mixed c = %g N s/m', ...
    mL, kL, FcL, cV, cMix), 'FontSize', 10);
subtitle(tl, ['Source: ' lecLabel ' (ode45)'], 'FontSize', 9);
for i = 1:numel(x0s)
    ax = nexttile(tl); hold(ax, 'on'); grid(ax, 'on');
    for j = 1:3
        plot(ax, R{i, j}.t, mm(R{i, j}.x), 'Color', cols(j, :), 'LineWidth', 1.3, 'DisplayName', names{j});
    end
    xlim(ax, [0 tf]); xlabel(ax, 't (s)'); ylabel(ax, 'x (mm)');
    ylim(ax, mm(x0s(i))*[-1 1.5]);                     % headroom top: legend sits clear of the curves
    legend(ax, 'Location', 'northeast', 'NumColumns', 3);
    title(ax, sprintf('Release x_0 = %g mm', mm(x0s(i))), 'FontSize', 9);
    ax = nexttile(tl); hold(ax, 'on'); grid(ax, 'on');
    for j = 1:3
        plot(ax, 1:numel(XP{i, j}), mm(XP{i, j}), 'o-', 'Color', cols(j, :), 'LineWidth', 1.3, 'MarkerFaceColor', cols(j, :), ...
            'DisplayName', names{j});
    end
    xlabel(ax, 'positive peak number'); ylabel(ax, 'peak amplitude (mm)');
    ylim(ax, [0 mm(x0s(i))*1.45]);
    legend(ax, 'Location', 'northeast', 'NumColumns', 3);
    title(ax, sprintf('Coulomb: straight, %.0f mm per cycle; viscous: geometric', mm(mean(-diff(XP{i, 2})))), 'FontSize', 9);
end
exportgraphics(fig, fullfile(figDir, 'cp4_friction_decay.png'), 'Resolution', 150);
close(fig);
fprintf('      -> %s\n', fullfile(figDir, 'cp4_friction_decay.png'));

% ---- (b) phase plane
fprintf('      (b) phase plane, x0 = %g m: viscous = inward spiral (ellipse family); Coulomb = half-ellipses centred at +-Fc/k = +-%.4f m, ends at x = %.4f m, v = %g\n', ...
    x0s(1), band, R{1, 2}.x(end), R{1, 2}.xd(end));
fig = figure('Visible', 'off', 'Position', [100 100 1000 480]);
theme(fig, 'light');
tl = tiledlayout(fig, 1, 2, 'TileSpacing', 'compact');
title(tl, sprintf('Phase plane x vs dx/dt, release x_0 = %g mm: viscous (c = %g) vs Coulomb (F_c = %g N)', mm(x0s(1)), cV, FcL), 'FontSize', 10);
subtitle(tl, ['Source: ' lecLabel ' (ode45)'], 'FontSize', 9);
pj = [1 2]; tt = {'Viscous: smooth spiral, ends at the origin', 'Coulomb: arcs centred at \pm F_c/k, stuck inside the band'};
for q = 1:2
    ax = nexttile(tl); hold(ax, 'on'); grid(ax, 'on');
    r = R{1, pj(q)};
    if q == 2
        patch(ax, mm(band)*[-1 1 1 -1], [-1.9 -1.9 1.9 1.9], [0.85 0.85 0.85], 'EdgeColor', 'none', 'FaceAlpha', 0.6, ...
            'DisplayName', sprintf('stick band |x| \\leq F_c/k = %.0f mm', mm(band)));
        xline(ax, mm(band), ':', 'Color', [0.3 0.3 0.3], 'HandleVisibility', 'off');
        xline(ax, -mm(band), ':', 'Color', [0.3 0.3 0.3], 'HandleVisibility', 'off');
    end
    plot(ax, mm(r.x), r.xd, 'Color', cols(pj(q), :), 'LineWidth', 1.3, 'DisplayName', names{pj(q)});
    plot(ax, mm(r.x(1)), r.xd(1), 'ko', 'MarkerFaceColor', 'k', 'DisplayName', 'release');
    plot(ax, mm(r.x(end)), r.xd(end), 's', 'Color', 'k', 'MarkerFaceColor', 'w', 'MarkerSize', 8, 'DisplayName', 'end of run');
    xlabel(ax, 'x (mm)'); ylabel(ax, 'dx/dt (m/s)');
    xlim(ax, [-290 290]); ylim(ax, [-2.0 3.1]);
    legend(ax, 'Location', 'north', 'NumColumns', 2, 'FontSize', 8);
    title(ax, tt{q}, 'FontSize', 9);
end
exportgraphics(fig, fullfile(figDir, 'cp4_friction_phase_plane.png'), 'Resolution', 150);
close(fig);
fprintf('      -> %s\n', fullfile(figDir, 'cp4_friction_phase_plane.png'));

% ---- (c) step behaviour: cited, not redone
pS = oscar_params('ta_engaged_required', 'fric.on', true, 'fric.Fc', 0.05); pS.fric.model = 'coulomb_stick';
Bd = friction_stick_band(pS, 0.010);
fprintf('      (c) step behaviour: see S3.9 / report/figures/cp2_friction_step_sine.png [%s]; TA engaged preset, Fc = 0.05 N ASSUMED:\n', source_label('MODEL_ASSUMED'));
fprintf('          ym step 10 mm: x_ss = %.4f mm, Coulomb stick band x_ss +- %.4f mm = [%.4f, %.4f] mm (cart can move: %d)\n', ...
    mm(Bd.x_ss), mm(Bd.half_width), mm(Bd.lo), mm(Bd.hi), Bd.moves);

% ---- (d) amplitude effect: apparent zeta vs amplitude
fig = figure('Visible', 'off', 'Position', [100 100 860 520]);
theme(fig, 'light');
ax = axes(fig); hold(ax, 'on'); grid(ax, 'on');
mk = {'o', 's'}; zr = cell(numel(x0s), 3); ar = zr;
for j = 1:3
    A = []; Z = [];
    for i = 1:numel(x0s)
        a = []; z = [];
        for k = 1:numel(XP{i, j}) - 1
            id = log_decrement(TP{i, j}(k:k+1), XP{i, j}(k:k+1), []);
            if id.valid; a(end+1) = XP{i, j}(k); z(end+1) = id.zeta; end %#ok<SAGROW>
        end
        zr{i, j} = z; ar{i, j} = a;
        plot(ax, mm(a), z, [mk{i} '-'], 'Color', cols(j, :), 'LineWidth', 1.3, 'MarkerFaceColor', cols(j, :), ...
            'HandleVisibility', 'off');
    end
    plot(ax, NaN, NaN, 'o-', 'Color', cols(j, :), 'MarkerFaceColor', cols(j, :), 'LineWidth', 1.3, 'DisplayName', names{j});
end
plot(ax, NaN, NaN, 'ko', 'DisplayName', sprintf('release %g mm', mm(x0s(1))));
plot(ax, NaN, NaN, 'ks', 'DisplayName', sprintf('release %g mm', mm(x0s(2))));
set(ax, 'XScale', 'log'); xlim(ax, [1 300]);
xlabel(ax, 'amplitude of the first peak of the pair (mm), log scale'); ylabel(ax, 'apparent \zeta (log decrement of successive peaks)');
legend(ax, 'Location', 'northeast');
title(ax, {'Apparent \zeta vs amplitude: constant for viscous, grows as amplitude falls for Coulomb', ...
    ['Source: ' lecLabel ' (ode45)']}, 'FontSize', 9);
exportgraphics(fig, fullfile(figDir, 'cp4_friction_zeta_vs_amplitude.png'), 'Resolution', 150);
close(fig);
fprintf('      (d) apparent zeta (successive peaks), first and last pair, x0 = %g m:\n', x0s(1));
for j = 1:3
    fprintf('          %-8s zeta %.4f at %.1f mm  ->  %.4f at %.2f mm   (range %.4f)\n', names{j}, zr{1, j}(1), mm(ar{1, j}(1)), ...
        zr{1, j}(end), mm(ar{1, j}(end)), max(zr{1, j}) - min(zr{1, j}));
end
fprintf('          x0 = %g m run: Coulomb zeta %s at amplitudes %s mm; viscous %s\n', x0s(2), vec(zr{2, 2}, '%.4f'), vec(mm(ar{2, 2}), '%.0f'), vec(zr{2, 1}(1), '%.4f'));
fprintf('      -> %s\n', fullfile(figDir, 'cp4_friction_zeta_vs_amplitude.png'));

% ---- (e) REAL OSCAR 7 Lab 1 peaks on a normalized axis
L1 = load_lab1_peaks();
tr = L1.trials;
isSel = strcmp({tr.springs}, 'medium') & [tr.load_kg] == 1.2;
sel = tr(isSel);
fprintf('      (e) %s: offset-corrected peaks, 1200 g medium springs (trial, peaks [mm], peak/first):\n', L1.label);
for i = 1:numel(sel)
    fprintf('          %-3s %s -> %s\n', sel(i).label, vec(sel(i).peaks_corr_mm, '%.2f'), vec(sel(i).peaks_corr_mm/sel(i).peaks_corr_mm(1), '%.3f'));
end
maxN = max(arrayfun(@(s) numel(s.peaks_corr_mm), sel));
minPeaksForShape = 4;
fprintf('          fit comparison (linear vs log-linear in peak number, residual rms of peak/first):\n');
for i = 1:numel(sel)
    y = sel(i).peaks_corr_mm(:)/sel(i).peaks_corr_mm(1); n = (1:numel(y))';
    if numel(y) < 3
        fprintf('          %-3s only %d peaks: any 2-parameter fit passes through both points, no shape information\n', sel(i).label, numel(y));
        continue
    end
    pl = polyfit(n, y, 1); rl = rms(y - polyval(pl, n));
    pe = polyfit(n, log(y), 1); re = rms(y - exp(polyval(pe, n)));
    fprintf('          %-3s %d peaks: linear rms %.4f (slope %.3f per peak), exponential rms %.4f (ratio %.3f per peak)\n', ...
        sel(i).label, numel(y), rl, pl(1), re, exp(pe(1)));
end
% per-pair successive ratios and drops of the longest run, in mm: constant ratio = viscous, constant drop = Coulomb
[~, iL] = max(arrayfun(@(s) numel(s.peaks_corr_mm), sel));
pk = sel(iL).peaks_corr_mm(:);
fprintf('          %s successive-peak ratio %s, drop per cycle %s mm (viscous: ratio constant; Coulomb: drop constant)\n', ...
    sel(iL).label, vec(pk(2:end)./pk(1:end-1), '%.3f'), vec(-diff(pk), '%.2f'));
if maxN < minPeaksForShape
    fprintf('          Verdict: not reliably identifiable: too few peaks (at most %d per run, %d needed to tell a straight line from a geometric decay).\n', maxN, minPeaksForShape);
    fprintf('          What the numbers do show: the ratio of successive peaks falls from %.3f to %.3f as the amplitude falls, the Coulomb-like direction (viscous would keep it constant), but one 3-peak run cannot confirm it.\n', ...
        pk(2)/pk(1), pk(3)/pk(2));
else
    fprintf('          Verdict: see fit residuals above.\n');
end

fig = figure('Visible', 'off', 'Position', [100 100 900 560]);
theme(fig, 'light');
ax = axes(fig); hold(ax, 'on'); grid(ax, 'on');
nn = XP{1, 1}; kmax = 9;
for j = 1:3
    y = XP{1, j}/XP{1, j}(1);
    plot(ax, 1:min(kmax, numel(y)), y(1:min(kmax, numel(y))), '-', 'Color', cols(j, :), 'LineWidth', 1.3, ...
        'DisplayName', sprintf('%s, %s', names{j}, lecLabel));
end
rc = lines(7); mkr = {'o', 's', '^', 'd', 'v', 'p'}; hRealDone = false;
for i = 1:numel(sel)
    y = sel(i).peaks_corr_mm/sel(i).peaks_corr_mm(1);
    plot(ax, 1:numel(y), y, [mkr{i} '-'], 'Color', 'k', 'LineWidth', 1.6, 'MarkerFaceColor', 'k', 'MarkerSize', 7, ...
        'DisplayName', sprintf('%s: run %s, 1200 g medium', L1.label, sel(i).label));
end
% clipped small-spring runs (first raw peak = 41.08 mm sensor ceiling): flagged, normalization biased
cl = tr([tr.clipped]);
for i = 1:numel(cl)
    y = cl(i).peaks_corr_mm/cl(i).peaks_corr_mm(1);
    plot(ax, 1:numel(y), y, 'x:', 'Color', [0.45 0.45 0.45], 'LineWidth', 1.2, 'MarkerSize', 9, ...
        'DisplayName', sprintf('%s: run %s (%s springs, %g g) CLIPPED first peak 41.08 mm', L1.label, cl(i).label, cl(i).springs, 1000*cl(i).load_kg));
end
xlabel(ax, 'positive peak number'); ylabel(ax, 'peak / first peak (normalized: different carts comparable)');
xlim(ax, [0.8 kmax]); ylim(ax, [0 1.7]);
legend(ax, 'Location', 'northeast', 'FontSize', 7, 'Interpreter', 'none');
title(ax, {'Normalized peak vs peak number: real OSCAR 7 (2 to 3 peaks per run only) vs lecture models', ...
    'Black: offset-corrected readings; grey x: clipped first peaks (ratio unreliable). Lecture curves are NOT OSCAR.'}, 'FontSize', 9);
exportgraphics(fig, fullfile(figDir, 'cp4_friction_lab1_overlay.png'), 'Resolution', 150);
close(fig);
fprintf('      -> %s\n', fullfile(figDir, 'cp4_friction_lab1_overlay.png'));

fprintf('\nCheckpoint 4 demo part 1 complete (S5.2). Figures written to %s:\n', figDir);
fprintf('      cp4_friction_decay.png, cp4_friction_phase_plane.png, cp4_friction_zeta_vs_amplitude.png, cp4_friction_lab1_overlay.png\n');
fprintf('      table: %s\n', fullfile(tabDir, 'cp4_friction_peaks.csv'));

%% Part 2 (S5.7): accelerometer + RC filter study
sensLabel = sprintf('%s (illustrative sensor values, not MPU-6050 settings); cart = TA engaged preset (%s parameters)', ...
    source_label('MODEL'), source_label('TA_SIM'));
Y0 = 0.010; tStep = 0.1; tEnd = 1.5; dtOut = 1e-4;      % 10 mm ym step at 0.1 s; fine grid resolves the 127 Hz ringing
inStep = make_input('step_ym', 'Y0', Y0, 't_s', tStep);
runFull = @(varargin) oscar_simulate(oscar_params('ta_engaged_required', varargin{:}), inStep, [0 tEnd], ...
    struct('subsystem', 'full', 'dt', dtOut));
p0 = oscar_params('ta_engaged_required');
pzE = poles_zeros(p0, 'engaged'); pzA = poles_zeros(p0, 'accel'); pzR = poles_zeros(p0, 'rc');
p7 = oscar_params('oscar7_1200g_medium'); pz7 = poles_zeros(p7, 'free');
fTA = pzE.wn(1)/(2*pi); f7 = pz7.wn(1)/(2*pi); fa = pzA.wn(1)/(2*pi); fcBase = 1/(2*pi*p0.rc.R*p0.rc.C);
fprintf('\nS5.7  Sensor and RC filter study   [%s]\n', sensLabel);
fprintf('      TA engaged cart wn = %.3f Hz (zeta %.3f); OSCAR 7 free cart wn = %.3f Hz; accelerometer wa = %.1f rad/s = %.2f Hz, za = %g; RC base R = %g ohm, C = %g F, fc = %.2f Hz; sens.g = %g V/(m/s^2) (ASSUMED)\n', ...
    fTA, pzE.zeta(1), f7, pzA.wn(1), fa, p0.acc.za, p0.rc.R, p0.rc.C, fcBase, p0.sens.g);
fprintf('      poles accel: %s rad/s (wn %.1f, zeta %.3f); poles rc: %s rad/s (pole at fc = %.2f Hz)\n', ...
    cpx(pzA.poles), pzA.wn(1), pzA.zeta(1), cpx(pzR.poles), abs(pzR.poles(1))/(2*pi));

% ---- (a) time domain
cases = struct('za', {0.02, 0.7, 0.02, 0.7}, 'R', {1e4, 1e4, 1e5, 1e5});
cN = numel(cases); RT = cell(1, cN);
cXdd = [0 0 0]; cAh = [0.850 0.325 0.098]; cVf = [0 0.447 0.741];   % xdd black, a_hat orange, vf blue (all panels)
fig = figure('Visible', 'off', 'Position', [100 100 1100 1100]);
theme(fig, 'light');
tl = tiledlayout(fig, cN, 2, 'TileSpacing', 'compact');
title(tl, sprintf('Accelerometer + RC reading of a 10 mm y_m step: true cart acceleration, a\\_hat (m/s^2) and v_f (V, g = %g V/(m/s^2) ASSUMED; both y axes share the same numeric scale)', p0.sens.g), 'FontSize', 10);
subtitle(tl, sensLabel, 'FontSize', 8);
fprintf('      (a) time domain, 10 mm ym step at %g s (peak |xdd| = kc Y0/m = %.3f m/s^2 at the step):\n', tStep, p0.kc*Y0/p0.m);
for i = 1:cN
    RT{i} = runFull('acc.za', cases(i).za, 'rc.R', cases(i).R);
    r = RT{i}; tauR = cases(i).R*p0.rc.C;
    for c = 1:2
        ax = nexttile(tl); hold(ax, 'on'); grid(ax, 'on');
        if c == 1; tx = r.t; xl = [0 tEnd]; xlab = 't (s)'; else; tx = 1000*(r.t - tStep); xl = [-5 50]; xlab = 't - t_{step} (ms)'; end
        yyaxis(ax, 'left');
        plot(ax, tx, r.xdd, '-', 'Color', cXdd, 'LineWidth', 1.4, 'DisplayName', 'true cart xdd (m/s^2)');
        plot(ax, tx, r.ahat, '-', 'Color', cAh, 'LineWidth', 1.0, 'DisplayName', 'a\_hat (m/s^2)');
        ylabel(ax, 'xdd, a\_hat (m/s^2)'); ax.YAxis(1).Color = cXdd;
        yyaxis(ax, 'right');
        plot(ax, tx, r.vf, '-', 'Color', cVf, 'LineWidth', 1.6, 'DisplayName', 'v_f (V)');
        ylabel(ax, 'v_f (V)'); ax.YAxis(2).Color = cVf;
        xlim(ax, xl); xlabel(ax, xlab);
        % same numeric limits on both y axes (g = 1 V/(m/s^2) is ASSUMED) so the zero lines coincide; units still differ
        lo = min([r.xdd(:); r.ahat(:); r.vf(:)]); hi = max([r.xdd(:); r.ahat(:); r.vf(:)]);
        if c == 2; kk = r.t >= tStep - 0.005 & r.t <= tStep + 0.05; lo = min([r.xdd(kk); r.ahat(kk); r.vf(kk)]); hi = max([r.xdd(kk); r.ahat(kk); r.vf(kk)]); end
        yl = [lo - 0.05*(hi - lo), lo + 1.5*(hi - lo)];
        yyaxis(ax, 'left'); ylim(ax, yl); yyaxis(ax, 'right'); ylim(ax, yl);
        legend(ax, 'Location', 'north', 'NumColumns', 3, 'FontSize', 7);
        title(ax, sprintf('\\zeta_a = %g, R = %g \\Omega (RC \\tau = %g ms, f_c = %.1f Hz)%s', cases(i).za, cases(i).R, 1000*tauR, ...
            1/(2*pi*tauR), ternary(c == 2, ', zoom', '')), 'FontSize', 8);
    end
    seg = r.t >= tStep & r.t <= tStep + 0.05; late = r.t >= tStep + 0.02 & r.t <= tStep + 0.2;
    fprintf('          za %-4g R %-6g: first 50 ms: max xdd %.3f, max a_hat %.3f m/s^2, max vf %.3f V; ringing (max|a_hat - xdd| from +20 to +200 ms) %.3f m/s^2; vf at +5 ms %.3f, +50 ms %.3f V\n', ...
        cases(i).za, cases(i).R, max(r.xdd(seg)), max(r.ahat(seg)), max(r.vf(seg)), max(abs(r.ahat(late) - r.xdd(late))), ...
        interp1(r.t, r.vf, tStep + 0.005), interp1(r.t, r.vf, tStep + 0.05));
end
exportgraphics(fig, fullfile(figDir, 'cp4_sensor_time.png'), 'Resolution', 150);
close(fig);
fprintf('      -> %s\n', fullfile(figDir, 'cp4_sensor_time.png'));

% ---- (b) changes the reading only (S5.6)
base = RT{1};                                            % za 0.02, R 1e4, wa 800: the baseline run
bW = runFull('acc.wa', 300);
bR = runFull('rc.R', 10*p0.rc.R);
pF0 = {'fric.on', true, 'fric.model', 'coulomb_stick', 'fric.Fc', 0};
cF0 = runFull(pF0{:});
cF1 = runFull('fric.on', true, 'fric.model', 'coulomb_stick', 'fric.Fc', 0.05);
rd = @(a, b) max(abs(a - b))/max(abs(a));
exW = rd(base.x, bW.x); exR = rd(base.x, bR.x); exF = rd(cF0.x, cF1.x);
daW = rd(base.ahat, bW.ahat); dvR = rd(base.vf, bR.vf);
fprintf('      (b) changes the reading only (S5.6), max|difference| / max|x| of the cart (ode45 step choice differs between runs, not bit-identical):\n');
fprintf('          wa 800 -> 300 rad/s : cart x %.3g (xd %.3g), a_hat differs by %.3g of max|a_hat|\n', exW, rd(base.xd, bW.xd), daW);
fprintf('          R x10 (1e4 -> 1e5)  : cart x %.3g (xd %.3g), vf differs by %.3g of max|vf|\n', exR, rd(base.xd, bR.xd), dvR);
fprintf('          control, Fc 0 -> 0.05 N (coulomb_stick, TA engaged preset, Fc ASSUMED, D9): cart x differs by %.3g of max|x| (moves the cart)\n', exF);
fig = figure('Visible', 'off', 'Position', [100 100 1100 800]);
theme(fig, 'light');
tl = tiledlayout(fig, 2, 2, 'TileSpacing', 'compact');
title(tl, 'Changing the accelerometer or the RC changes the reading only; changing a cart parameter moves the cart', 'FontSize', 10);
subtitle(tl, sensLabel, 'FontSize', 8);
cB = [0 0 0]; cW = [0.850 0.325 0.098]; cR = [0 0.447 0.741];
ax = nexttile(tl); hold(ax, 'on'); grid(ax, 'on');
plot(ax, base.t, mm(base.x), '-', 'Color', cB, 'LineWidth', 2.4, 'DisplayName', 'baseline (wa 800, R 1e4)');
plot(ax, bW.t, mm(bW.x), '--', 'Color', cW, 'LineWidth', 1.4, 'DisplayName', 'wa = 300 rad/s');
plot(ax, bR.t, mm(bR.x), ':', 'Color', cR, 'LineWidth', 1.8, 'DisplayName', 'R x10 = 1e5 \Omega');
xlabel(ax, 't (s)'); ylabel(ax, 'cart x (mm)'); xlim(ax, [0 tEnd]); headroom(ax, 0, 1.45);
legend(ax, 'Location', 'north', 'NumColumns', 3, 'FontSize', 7);
title(ax, sprintf('Cart x overlaid: max diff %.1e (wa) and %.1e (R) of peak x', exW, exR), 'FontSize', 9);
ax = nexttile(tl); hold(ax, 'on'); grid(ax, 'on');
plot(ax, 1000*(base.t - tStep), base.xdd, '-', 'Color', cB, 'LineWidth', 1.6, 'DisplayName', 'true cart xdd');
plot(ax, 1000*(base.t - tStep), base.ahat, '-', 'Color', cB*0 + [0.5 0.5 0.5], 'LineWidth', 1.2, 'DisplayName', 'a\_hat, wa = 800');
plot(ax, 1000*(bW.t - tStep), bW.ahat, '-', 'Color', cW, 'LineWidth', 1.4, 'DisplayName', 'a\_hat, wa = 300');
xlabel(ax, 't - t_{step} (ms)'); ylabel(ax, 'xdd, a\_hat (m/s^2)'); xlim(ax, [-5 80]); headroom(ax, 0, 1.45);
legend(ax, 'Location', 'north', 'NumColumns', 3, 'FontSize', 7);
title(ax, sprintf('a\\_hat changes: max diff %.2g of its peak (ringing %.0f Hz vs %.0f Hz)', daW, fa, sqrt(1 - 0.02^2)*300/(2*pi)), 'FontSize', 9);
ax = nexttile(tl); hold(ax, 'on'); grid(ax, 'on');
plot(ax, 1000*(base.t - tStep), base.vf, '-', 'Color', cB, 'LineWidth', 1.6, 'DisplayName', sprintf('v_f, R 1e4 (\\tau = %g ms)', 1e3*p0.rc.R*p0.rc.C));
plot(ax, 1000*(bR.t - tStep), bR.vf, '-', 'Color', cR, 'LineWidth', 1.6, 'DisplayName', sprintf('v_f, R 1e5 (\\tau = %g ms)', 1e4*p0.rc.R*p0.rc.C));
plot(ax, 1000*(base.t - tStep), p0.sens.g*base.xdd, ':', 'Color', [0.5 0.5 0.5], 'LineWidth', 1.2, 'DisplayName', 'g * true xdd');
xlabel(ax, 't - t_{step} (ms)'); ylabel(ax, 'v_f (V), g = 1 V/(m/s^2) ASSUMED'); xlim(ax, [-20 400]); headroom(ax, 0, 1.45);
legend(ax, 'Location', 'north', 'NumColumns', 3, 'FontSize', 7);
title(ax, sprintf('v_f changes: max diff %.2g of its peak', dvR), 'FontSize', 9);
ax = nexttile(tl); hold(ax, 'on'); grid(ax, 'on');
plot(ax, cF0.t, mm(cF0.x), '-', 'Color', cB, 'LineWidth', 1.6, 'DisplayName', 'F_c = 0');
plot(ax, cF1.t, mm(cF1.x), '--', 'Color', [0.494 0.184 0.556], 'LineWidth', 1.6, 'DisplayName', 'F_c = 0.05 N (ASSUMED)');
xlabel(ax, 't (s)'); ylabel(ax, 'cart x (mm)'); xlim(ax, [0 tEnd]); headroom(ax, 0, 1.45);
legend(ax, 'Location', 'north', 'NumColumns', 2, 'FontSize', 7);
title(ax, sprintf('Control: friction moves the cart, max diff %.1e of peak x', exF), 'FontSize', 9);
exportgraphics(fig, fullfile(figDir, 'cp4_sensor_reading_only.png'), 'Resolution', 150);
close(fig);
fprintf('      -> %s\n', fullfile(figDir, 'cp4_sensor_reading_only.png'));

% ---- (c) frequency domain: theory lines + ode45 sine-run markers
fTh = logspace(-1, 3, 400)';
fSim = [1 5 15 50 127.3 300];
io = {'Ahat/Xdd', 'Vf/Va', 'Vf/Xdd'};
FT = cell(1, 3); FS = cell(1, 3);
fig = figure('Visible', 'off', 'Position', [100 100 1200 720]);
theme(fig, 'light');
tl = tiledlayout(fig, 2, 3, 'TileSpacing', 'compact');
title(tl, 'Sensor chain frequency responses (three different input/output pairs, one axis pair each)', 'FontSize', 10);
subtitle(tl, [sensLabel '; lines = frf\_theory, markers = ode45 sine runs (frf\_by\_simulation)'], 'FontSize', 8);
for q = 1:3
    FT{q} = frf_theory(p0, 2*pi*fTh, io{q});
    axM = nexttile(tl, q); hold(axM, 'on'); grid(axM, 'on');
    axP = nexttile(tl, q + 3); hold(axP, 'on'); grid(axP, 'on');
    plot(axM, FT{q}.f, FT{q}.mag, '-', 'Color', cols(1, :), 'LineWidth', 1.5, 'DisplayName', 'theory');
    plot(axP, FT{q}.f, FT{q}.phase_deg, '-', 'Color', cols(1, :), 'LineWidth', 1.5, 'DisplayName', 'theory');
    if q < 3
        FS{q} = frf_by_simulation(p0, io{q}, fSim);
        plot(axM, FS{q}.f, FS{q}.mag, 'o', 'Color', cols(2, :), 'MarkerFaceColor', cols(2, :), 'DisplayName', 'ode45 sine runs');
        plot(axP, FS{q}.f, FS{q}.phase_deg, 'o', 'Color', cols(2, :), 'MarkerFaceColor', cols(2, :), 'DisplayName', 'ode45 sine runs');
        FTs = frf_theory(p0, 2*pi*fSim(:), io{q});      % theory at exactly the simulated frequencies
        fprintf('      (c) %s [%s]: max |sim/theory - 1| = %.2e, max phase difference = %.3f deg over %s Hz\n', io{q}, FT{q}.units, ...
            max(abs(FS{q}.mag./FTs.mag - 1)), max(abs(FS{q}.phase_deg - FTs.phase_deg)), vec(fSim, '%g'));
    else
        fprintf('      (c) %s [%s]: theory only (the product of the two blocks; frf_by_simulation has no combined pair); |H(1.42 Hz)| = %.3f, phase at 50 Hz = %.1f deg\n', ...
            io{q}, FT{q}.units, interp1(FT{q}.f, FT{q}.mag, fTA), interp1(FT{q}.f, FT{q}.phase_deg, 50));
    end
    set(axM, 'XScale', 'log', 'YScale', 'log'); set(axP, 'XScale', 'log');
    xlim(axM, [0.1 1000]); xlim(axP, [0.1 1000]);
    for a = [axM axP]
        xline(a, fTA, ':', 'Color', [0.4 0.4 0.4], 'HandleVisibility', 'off');
        xline(a, fa, '--', 'Color', [0.4 0.4 0.4], 'HandleVisibility', 'off');
        xline(a, fcBase, '-.', 'Color', [0.4 0.4 0.4], 'HandleVisibility', 'off');
    end
    ylabel(axM, sprintf('|%s| (%s)', io{q}, FT{q}.units)); ylabel(axP, 'phase (deg)');
    xlabel(axP, 'f (Hz)');
    title(axM, sprintf('%s: %s', io{q}, FT{q}.input_name), 'FontSize', 8, 'Interpreter', 'none');
    legend(axM, 'Location', 'southwest', 'FontSize', 7);
end
annotation(fig, 'textbox', [0.01 0.005 0.98 0.04], 'String', sprintf(['Grey lines: dotted = TA cart %.2f Hz, dashed = accelerometer %.1f Hz (wa %g rad/s, \\zeta_a %g), dash-dot = RC corner %.1f Hz. ' ...
    'Poles: accel %s rad/s; RC %s rad/s. Sensor values ILLUSTRATIVE; V_f/Xdd uses g = %g V/(m/s^2) ASSUMED.'], fTA, fa, p0.acc.wa, p0.acc.za, ...
    fcBase, cpx(pzA.poles), cpx(pzR.poles), p0.sens.g), 'EdgeColor', 'none', 'FontSize', 7, 'FitBoxToText', 'off');
exportgraphics(fig, fullfile(figDir, 'cp4_sensor_frf.png'), 'Resolution', 150);
close(fig);
fprintf('      -> %s\n', fullfile(figDir, 'cp4_sensor_frf.png'));

% ---- (d) RC trade-off table
Rs = [1e4 3e4 1e5]; fAtt = 50;
fprintf('      (d) RC trade-off, C = %g F, accelerometer ignored (RC block only, Vf/Va); lag in ms = -phase/360/f*1000:\n', p0.rc.C);
fprintf('          %8s %8s %8s | %10s %10s | %10s %10s | %9s %8s\n', 'R (ohm)', 'tau ms', 'fc Hz', 'lag@TA ms', 'lag@OS7 ms', 'ph@TA deg', 'ph@OS7 deg', 'att@50 dB', 'ratio');
trRows = {};
for i = 1:numel(Rs)
    pr = oscar_params('ta_engaged_required', 'rc.R', Rs(i));
    Hq = frf_theory(pr, 2*pi*[fTA; f7; fAtt], 'Vf/Va');
    lag = -Hq.phase_deg(1:2)./360./[fTA; f7]*1000;
    attDb = 20*log10(Hq.mag(3));
    fcR = 1/(2*pi*Rs(i)*p0.rc.C);
    fprintf('          %8g %8.1f %8.2f | %10.2f %10.2f | %10.2f %10.2f | %9.2f %8.4f\n', Rs(i), 1000*Rs(i)*p0.rc.C, fcR, lag(1), lag(2), ...
        Hq.phase_deg(1), Hq.phase_deg(2), attDb, Hq.mag(3));
    trRows(end+1, :) = {Rs(i), p0.rc.C, 1000*Rs(i)*p0.rc.C, fcR, fTA, lag(1), f7, lag(2), fAtt, attDb, Hq.mag(3)}; %#ok<SAGROW>
end
Ttr = cell2table(trRows, 'VariableNames', {'R_ohm', 'C_F', 'tau_ms', 'fc_Hz', 'f_TA_cart_Hz', 'lag_at_TA_cart_ms', 'f_OSCAR7_cart_Hz', ...
    'lag_at_OSCAR7_cart_ms', 'f_att_Hz', 'attenuation_dB', 'gain_ratio'});
Ttr.source = repmat({sprintf('%s illustrative RC values, Vf/Va (frf_theory); cart frequencies from poles_zeros (TA engaged preset, OSCAR 7 1200 g medium Lab 1 estimate)', source_label('MODEL'))}, height(Ttr), 1);
writetable(Ttr, fullfile(tabDir, 'cp4_sensor_tradeoff.csv'));
fprintf('          lower fc: more attenuation of the 50 Hz tone but more lag at the cart frequency. Cart frequencies: TA %.2f Hz, OSCAR 7 %.2f Hz.\n', fTA, f7);
fprintf('      -> %s\n', fullfile(tabDir, 'cp4_sensor_tradeoff.csv'));
fprintf('\nCheckpoint 4 demo part 2 complete (S5.7). Figures: cp4_sensor_time.png, cp4_sensor_reading_only.png, cp4_sensor_frf.png\n');

%% Closing summary (S5.8): the CP4 answers, from the variables computed above
dCoul = mean(-diff(XP{1, 2})); qVisc = XP{1, 1}(2)/XP{1, 1}(1);
fprintf('\n=== CP4 closing summary ===\n');
fprintf('Friction [%s]:\n', lecLabel);
fprintf('  Coulomb: peaks fall by a constant %.6f m per cycle (4 Fc/k), the decay is a straight line, apparent zeta grows as amplitude falls (%.4f -> %.4f), the phase plane is half-ellipses centred at +-Fc/k and the cart sticks in |x| <= %.4f m.\n', ...
    dCoul, zr{1, 2}(1), zr{1, 2}(end), band);
fprintf('  Viscous: successive-peak ratio constant at %.4f (geometric decay), apparent zeta constant at %.4f, the phase plane is a smooth inward spiral.\n', qVisc, zr{1, 1}(1));
fprintf('  Lab 1 (%s): not reliably identifiable: too few peaks (at most %d per run, %d needed to tell a straight line from a geometric decay); no friction model is fitted.\n', ...
    L1.label, maxN, minPeaksForShape);
fprintf('Sensor [%s]:\n', sensLabel);
fprintf('  Changes the reading only: wa 800 -> 300 moves cart x by %.1e of max|x| but a_hat by %.2g of max|a_hat|; R x10 moves cart x by %.1e but vf by %.2g of max|vf|; control Fc 0 -> 0.05 N moves cart x by %.2g.\n', ...
    exW, daW, exR, dvR, exF);
fprintf('  Accelerometer: za = 0.02 rings at %.1f Hz on a_hat (accelerometer gain at resonance 1/(2 za) = %g); za = 0.7 does not.\n', fa, 1/(2*p0.acc.za));
fprintf('RC trade-off (C = %g F):\n', p0.rc.C);
for i = 1:size(trRows, 1)
    fprintf('  R = %-6g fc = %5.2f Hz: lag %.2f ms at TA cart %.2f Hz, %.2f ms at OSCAR 7 %.2f Hz; 50 Hz gain %.2f dB (x%.4f).\n', ...
        trRows{i, 1}, trRows{i, 4}, trRows{i, 6}, fTA, trRows{i, 8}, f7, trRows{i, 10}, trRows{i, 11});
end
fprintf('  Sensor and RC values are ILLUSTRATIVE (not MPU-6050 settings); sens.g ASSUMED; no hardware sensor data were used.\n');
fprintf('Checkpoint 4 demo complete (S5.2 + S5.7 + S5.8).\n');

%% local helpers (formatting and parameter set-up only, no physics)
function p = lecParams(m, k, c, on, Fc, model)
% Lecture cart: disengaged, mass m, spring k, damper c, optional Coulomb friction Fc.
p = oscar_params('ta_partA_c4', 'm', m, 'k0', k, 'c0', c, 'fric.on', on, 'fric.Fc', Fc);
p.fric.model = model;
end

function s = vec(v, fmt)
% Compact bracketed list of numbers, e.g. [0.040 0.040 0.040].
parts = arrayfun(@(a) sprintf(fmt, a), v(:)', 'UniformOutput', false);
s = ['[' strjoin(parts, ' ') ']'];
end

function s = cpx(z)
% Compact list of complex numbers, e.g. [-16+799.8i -16-799.8i].
parts = arrayfun(@(a) sprintf('%.4g%+.4gi', real(a), imag(a)), z(:)', 'UniformOutput', false);
s = ['[' strjoin(parts, ' ') ']'];
end

function headroom(ax, side, factor)
% Raise the top y limit so a legend at the top sits clear of the curves (side 0 = plain axes, 1/2 = yyaxis left/right).
if side > 0; yyaxis(ax, ternary(side == 1, 'left', 'right')); end
yl = ylim(ax); ylim(ax, [yl(1), yl(1) + factor*(yl(2) - yl(1))]);
end

function v = ternary(c, a, b)
if c; v = a; else; v = b; end
end
