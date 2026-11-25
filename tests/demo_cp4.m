%DEMO_CP4  Checkpoint 4 demo: full digital twin (handout §8).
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
