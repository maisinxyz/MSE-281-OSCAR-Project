%DEMO_CP3  Checkpoint 3 demo: FRF, order and identification (handout §7). Ends with a summary (S4.10).
%   Part 1 (S4.6): pointwise wn, zeta at r = 0.25 ... 2 for the ideal TA engaged prototypes (constant at
%                  every frequency) and the 0.1 % magnitude-error sensitivity curve vs r.
%   Part 2 (S4.8): Lab 2 comparison (TA SIMULATION, not hardware), one I/O pair per figure:
%                  X/Ym (Case C sweep, raw 1-6 Hz refitted + summary-only points) vs required and Case C [EXT]
%                  theory; X/F (force sweep, D10) vs 1/(m s^2 + c s + k); pointwise ID on the data points;
%                  X/U row "not available"; s-plane (poles_zeros); order hypothesis (S4.7) for every FRF.
%   Every number printed here is computed by functions in models/ and analysis/;
%   this script only calls them, prints and plots. Figures: report/figures/cp3_*.png,
%   tables: report/tables/cp3_*.csv.
%   Run:  startup_oscar; demo_cp3

root = startup_oscar();
figDir = fullfile(root, 'report', 'figures');
tabDir = fullfile(root, 'report', 'tables');
mm = @(v) unit_conv(v, 'm', 'mm');

pR = oscar_params('ta_engaged_required');   % TA engaged cart, required model (cm = 0)
pC = oscar_params('ta_caseC');              % same cart + cable damping cm (Case C, EXT)
pA = oscar_params('ta_partA_c4');           % TA Case A direct force cart (X/F sweep, D10)

%% Part 1 (S4.6): pointwise estimates at several frequencies, ideal prototypes
% (a) normalized prototype with the Case C denominator (the TA engaged cart's poles):
%     wn1 = sqrt((k0+kc)/m), zeta1 = (c0+cm)/(2 sqrt(m (k0+kc)))  -> 8.944 rad/s, 0.1118
% (b) required model X/Ym with the TA settings (cm = 0): zeta = c0/(2 sqrt(m (k0+kc))) -> 0.0447
r = [0.25 0.5 0.75 1 1.25 1.5 2]';
pzC = poles_zeros(pC, 'caseC');
wn1 = pzC.wn(1); z1 = pzC.zeta(1);
pzR = poles_zeros(pR, 'engaged');
wnR = pzR.wn(1); zR = pzR.zeta(1);

Fa = frf_theory(pC, r, 'normalized', z1);
pwA = pointwise_id(Fa.H, r*wn1, 1, 'normalized');
Fb = frf_theory(pR, r*wnR, 'X/Ym');
pwB = pointwise_id(Fb.H, Fb.w, Fb.H0, 'X/Ym');

fprintf('S4.6  Pointwise identification at several frequencies   [%s, ideal linear 2nd order]\n', source_label('MODEL'));
fprintf('      (a) normalized prototype, true wn = %.4f rad/s, zeta = %.4f (TA Case C denominator)\n', wn1, z1);
fprintf('      (b) X/Ym required model (cm = 0), TA settings, true wn = %.4f rad/s, zeta = %.4f\n', wnR, zR);
fprintf('        r     f[Hz]   1-a(a)   wn(a)    zeta(a)   wn(b)    zeta(b)   note\n');
for i = 1:numel(r)
    fprintf('      %5.2f  %6.3f  %7.4f  %7.4f  %7.4f  %7.4f  %7.4f   %s\n', r(i), pwA.f_Hz(i), ...
        pwA.one_minus_a(i), pwA.wn(i), pwA.zeta(i), pwB.wn(i), pwB.zeta(i), pwA.reason{i});
end
fprintf(['      Constant in r: an ideal linear 2nd-order system has one wn and one zeta, so every\n' ...
    '      frequency returns the same pair (to round-off). Spread in real data = model or data error.\n']);
T1 = table(r, pwA.f_Hz, pwA.w, pwA.M, pwA.phi_deg, pwA.one_minus_a, pwA.wn, pwA.zeta, pwB.wn, pwB.zeta, pwA.reason, ...
    'VariableNames', {'r', 'f_Hz', 'w_rad_s', 'M_a', 'phi_deg_a', 'one_minus_a', 'wn_a_rad_s', 'zeta_a', ...
    'wn_b_rad_s', 'zeta_b', 'note'});
T1.source = repmat({sprintf('%s: (a) normalized prototype wn %.4f zeta %.4f; (b) X/Ym required, TA settings', ...
    source_label('MODEL'), wn1, z1)}, height(T1), 1);
writetable(T1, fullfile(tabDir, 'cp3_pointwise_ideal.csv'));
fprintf('      -> %s\n', fullfile(tabDir, 'cp3_pointwise_ideal.csv'));

% sensitivity: |H| measured 0.1 % high, phase exact -> error of the estimates vs r
rs = logspace(log10(0.1), log10(3), 400)';
Fs = frf_theory(pC, rs, 'normalized', z1);
pwS = pointwise_id(1.001*Fs.H, rs*wn1, 1, 'normalized');
eWn = 100*(pwS.wn/wn1 - 1);
eZ = 100*(pwS.zeta/z1 - 1);
pwT = pointwise_id(1.001*Fa.H, r*wn1, 1, 'normalized');
fprintf('      Sensitivity, |H| 0.1 %% high: wn error %+.3f %% at r = 0.25, %+.4f %% at r = 1, %+.3f %% at r = 2\n', ...
    100*(pwT.wn([1 4 7])/wn1 - 1));
fprintf('                                zeta error %+.3f %% at r = 0.25, %+.4f %% at r = 1, %+.3f %% at r = 2\n', ...
    100*(pwT.zeta([1 4 7])/z1 - 1));

fig = figure('Visible', 'off', 'Position', [100 100 820 520]);
theme(fig, 'light');
ax = axes(fig); hold(ax, 'on'); grid(ax, 'on');
set(ax, 'XScale', 'log', 'YScale', 'log');
rlo = rs(find(pwS.one_minus_a >= 0.05, 1));
patch(ax, [rs(1) rlo rlo rs(1)], [1e-4 1e-4 1e3 1e3], [0.9 0.9 0.9], 'EdgeColor', 'none', ...
    'DisplayName', '1 - a < 0.05: flagged "numerically sensitive"');
plot(ax, rs, abs(eWn), 'Color', [0 0.45 0.74], 'LineWidth', 1.6, 'DisplayName', '|error in \omega_n| (%)');
plot(ax, rs, abs(eZ), 'Color', [0.85 0.33 0.10], 'LineWidth', 1.6, 'DisplayName', '|error in \zeta| (%)');
plot(ax, r, abs(100*(pwT.wn/wn1 - 1)), 'o', 'Color', [0 0.45 0.74], 'MarkerFaceColor', [0 0.45 0.74], ...
    'HandleVisibility', 'off');
plot(ax, r, abs(100*(pwT.zeta/z1 - 1)), 's', 'Color', [0.85 0.33 0.10], 'MarkerFaceColor', [0.85 0.33 0.10], ...
    'DisplayName', 'table frequencies r = 0.25 ... 2');
xlim(ax, rs([1 end])); ylim(ax, [1e-4 1e3]);
xlabel(ax, 'frequency ratio r = \omega / \omega_n'); ylabel(ax, 'estimate error (%), magnitude 0.1 % high');
legend(ax, 'Location', 'northeast');
title(ax, {'Pointwise identification: sensitivity to a 0.1 % magnitude error', ...
    sprintf('normalized prototype \\omega_n = %.3f rad/s, \\zeta = %.4f;  Source: %s', wn1, z1, source_label('MODEL'))}, ...
    'FontSize', 10);
exportgraphics(fig, fullfile(figDir, 'cp3_pointwise_sensitivity.png'), 'Resolution', 150);
close(fig);
fprintf('      -> %s\n', fullfile(figDir, 'cp3_pointwise_sensitivity.png'));

%% Part 2a (S4.8): X/Ym, TA Case C sweep vs required and Case C theory
D = lab2_xym_points();
fth = logspace(log10(0.3), log10(10), 600)';
FR = frf_theory(pR, 2*pi*fth, 'X/Ym');
FC = frf_theory(pC, 2*pi*fth, 'X/Ym_caseC');
[gCpk, iC] = max(FC.mag);
[gRpk, iR] = max(FR.mag);
k90 = find(D.phase_deg(1:end-1) > -90 & D.phase_deg(2:end) <= -90, 1);

fprintf('\nS4.8  Lab 2 comparison, X/Ym: input ym (motor side) [mm], output x (cart) [mm]   [%s]\n', D.label);
fprintf('       f[Hz]   gain[mm/mm]  phase[deg]  | required   phase  | Case C     phase  | source\n');
FRd = frf_theory(pR, D.w_rad_s, 'X/Ym');
FCd = frf_theory(pC, D.w_rad_s, 'X/Ym_caseC');
for i = 1:numel(D.f_Hz)
    fprintf('      %5.2f   %9.4f   %9.2f   | %8.4f %8.2f | %8.4f %8.2f | %s\n', D.f_Hz(i), D.gain_mm_per_mm(i), ...
        D.phase_deg(i), FRd.mag(i), FRd.phase_deg(i), FCd.mag(i), FCd.phase_deg(i), D.method{i});
end
fprintf('      Case C theory peak %.3f mm/mm at %.3f Hz; required model (cm = 0) peak %.3f at %.3f Hz.\n', ...
    gCpk, fth(iC), gRpk, fth(iR));
fprintf('      Data phase crosses -90 deg between %.2f and %.2f Hz; data phase at 6 Hz %.1f deg (Case C %.1f, required %.1f).\n', ...
    D.f_Hz(k90), D.f_Hz(k90 + 1), D.phase_deg(end), FCd.phase_deg(end), FRd.phase_deg(end));
fprintf(['      The required model omits cm: its peak is too high and narrow and its phase falls to -180 deg,\n' ...
    '      while the data (Case C, zero at -kc/cm = %.1f rad/s) recover toward -90 deg above resonance.\n'], -pzC.zeros(1));

cR = [0.47 0.67 0.19]; cC = [0 0.45 0.74]; cD = [0.85 0.33 0.10];
fig = figure('Visible', 'off', 'Position', [100 100 860 720]);
theme(fig, 'light');
tl = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact');
title(tl, {'Lab 2 X/Y_m FRF: input y_m (motor-side displacement), output x (cart);  gain in mm/mm', ...
    sprintf('Data: %s, Case C sweep.  Lines: %s', D.label, source_label('MODEL'))}, 'FontSize', 10);
ax1 = nexttile(tl); hold(ax1, 'on'); grid(ax1, 'on'); set(ax1, 'XScale', 'log', 'YScale', 'log');
plot(ax1, fth, FR.mag, '--', 'Color', cR, 'LineWidth', 1.4, 'DisplayName', 'required model k_c/(m s^2 + c_0 s + k_0 + k_c), c_m = 0');
plot(ax1, fth, FC.mag, '-', 'Color', cC, 'LineWidth', 1.6, 'DisplayName', 'Case C [EXT] (c_m s + k_c)/(m s^2 + (c_0+c_m) s + k_0 + k_c)');
raw = ~D.summary_only;
plot(ax1, D.f_Hz(raw), D.gain_mm_per_mm(raw), 'o', 'Color', cD, 'MarkerFaceColor', cD, 'MarkerSize', 7, ...
    'DisplayName', 'TA raw 1-6 Hz, refitted here (sine-cosine LS)');
plot(ax1, D.f_Hz(~raw), D.gain_mm_per_mm(~raw), 'd', 'Color', cD, 'LineWidth', 1.4, 'MarkerSize', 8, ...
    'DisplayName', 'TA summary only 1.25/1.5/1.75 Hz (no raw file)');
ylabel(ax1, '|X/Y_m| (mm/mm)'); legend(ax1, 'Location', 'southwest', 'FontSize', 8);
ylim(ax1, [0.01 10]);
ax2 = nexttile(tl); hold(ax2, 'on'); grid(ax2, 'on'); set(ax2, 'XScale', 'log');
plot(ax2, fth, FR.phase_deg, '--', 'Color', cR, 'LineWidth', 1.4);
plot(ax2, fth, FC.phase_deg, '-', 'Color', cC, 'LineWidth', 1.6);
plot(ax2, D.f_Hz(raw), D.phase_deg(raw), 'o', 'Color', cD, 'MarkerFaceColor', cD, 'MarkerSize', 7);
plot(ax2, D.f_Hz(~raw), D.phase_deg(~raw), 'd', 'Color', cD, 'LineWidth', 1.4, 'MarkerSize', 8);
yline(ax2, -90, 'k:'); yline(ax2, -180, 'k:');
ylim(ax2, [-190 10]); yticks(ax2, -180:45:0);
xlabel(ax2, 'frequency f (Hz)'); ylabel(ax2, 'phase of x relative to y_m (deg)');
linkaxes([ax1 ax2], 'x'); xlim(ax1, fth([1 end]));
exportgraphics(fig, fullfile(figDir, 'cp3_lab2_XYm.png'), 'Resolution', 150);
close(fig);
fprintf('      -> %s\n', fullfile(figDir, 'cp3_lab2_XYm.png'));

%% Part 2b (S4.8): X/F, TA force sweep (D10, summary only) vs 1/(m s^2 + c s + k)
SF = load_lab2_summary('XF');
FA = frf_theory(pA, 2*pi*fth, 'X/F');
FAd = frf_theory(pA, SF.w_rad_s, 'X/F');
fprintf('\nS4.8  Lab 2 comparison, X/F: input F (force on cart) [N], output x (cart) [mm]   [%s, summary only]\n', ...
    source_label('TA_SIM'));
fprintf('      TA settings m %.3g kg, k %.3g N/m, c %.3g N*s/m (theory uses the same: %s)\n', ...
    SF.params.m_kg, SF.params.k_N_m, SF.params.c_N_s_m, pA.name);
fprintf('       f[Hz]   gain[mm/N]  theory   dG[%%]   phase[deg]  theory   dph[deg]\n');
gTh = unit_conv(FAd.mag, 'm/N', 'mm/N');
for i = 1:numel(SF.f_Hz)
    fprintf('      %5.2f   %9.3f  %8.3f  %+6.2f   %9.2f  %8.2f  %+6.2f\n', SF.f_Hz(i), SF.gain_mm_per_N(i), gTh(i), ...
        100*(SF.gain_mm_per_N(i)/gTh(i) - 1), SF.phase_deg(i), FAd.phase_deg(i), SF.phase_deg(i) - FAd.phase_deg(i));
end
fig = figure('Visible', 'off', 'Position', [100 100 860 720]);
theme(fig, 'light');
tl = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact');
title(tl, {'Lab 2 X/F FRF: input F (force on the cart), output x (cart);  gain in mm/N', ...
    sprintf('Data: %s, Case A force sweep (summary only, D10).  Line: %s', source_label('TA_SIM'), source_label('MODEL'))}, ...
    'FontSize', 10);
ax1 = nexttile(tl); hold(ax1, 'on'); grid(ax1, 'on'); set(ax1, 'XScale', 'log', 'YScale', 'log');
plot(ax1, fth, unit_conv(FA.mag, 'm/N', 'mm/N'), '-', 'Color', cC, 'LineWidth', 1.6, ...
    'DisplayName', sprintf('1/(m s^2 + c s + k), m %g, c %g, k %g', pA.m, pA.c0, pA.k0));
plot(ax1, SF.f_Hz, SF.gain_mm_per_N, 'd', 'Color', cD, 'LineWidth', 1.4, 'MarkerSize', 8, ...
    'DisplayName', 'TA summary (transcribed, no raw files)');
ylabel(ax1, '|X/F| (mm/N)'); legend(ax1, 'Location', 'southwest', 'FontSize', 8);
ax2 = nexttile(tl); hold(ax2, 'on'); grid(ax2, 'on'); set(ax2, 'XScale', 'log');
plot(ax2, fth, FA.phase_deg, '-', 'Color', cC, 'LineWidth', 1.6);
plot(ax2, SF.f_Hz, SF.phase_deg, 'd', 'Color', cD, 'LineWidth', 1.4, 'MarkerSize', 8);
yline(ax2, -90, 'k:'); yline(ax2, -180, 'k:');
ylim(ax2, [-190 10]); yticks(ax2, -180:45:0);
xlabel(ax2, 'frequency f (Hz)'); ylabel(ax2, 'phase of x relative to F (deg)');
linkaxes([ax1 ax2], 'x'); xlim(ax1, fth([1 end]));
exportgraphics(fig, fullfile(figDir, 'cp3_lab2_XF.png'), 'Resolution', 150);
close(fig);
fprintf('      -> %s\n', fullfile(figDir, 'cp3_lab2_XF.png'));

%% Part 2c (S4.8): pointwise identification applied to the data points
HF = SF.gain_m_per_N .* exp(1i*deg2rad(SF.phase_deg));
pwF = pointwise_id(HF, SF.w_rad_s, 1/pA.k0, 'X/F');                       % valid: k X/F is the prototype
H0Ym = pR.kc/(pR.k0 + pR.kc);
pwY = pointwise_id(D.H, D.w_rad_s, H0Ym, 'X/Ym');                          % ASSUMES cm = 0 (wrong for Case C)
pwYc = pointwise_id(D.H, D.w_rad_s, H0Ym, 'X/Ym_caseC');                   % honest label: refused
pzA = poles_zeros(pA, 'caseA');
fprintf('\nS4.8  Pointwise ID on the data points   [%s]\n', source_label('TA_SIM'));
fprintf('      X/F (H0 = 1/k = %.4f m/N, TA setting): truth wn %.4f rad/s, zeta %.4f\n', 1/pA.k0, pzA.wn(1), pzA.zeta(1));
fprintf('       f[Hz]    M      1-a      wn       zeta   note\n');
for i = 1:numel(SF.f_Hz)
    fprintf('      %5.2f  %6.3f  %7.4f  %7.4f  %7.4f   %s\n', SF.f_Hz(i), pwF.M(i), pwF.one_minus_a(i), ...
        pwF.wn(i), pwF.zeta(i), pwF.reason{i});
end
fprintf(['      X/Ym data treated AS IF it were the required model (H0 = kc/(k0+kc) = %.2f): Case C denominator\n' ...
    '      wn1 %.4f, zeta1 %.4f; required-model zeta %.4f\n'], H0Ym, wn1, z1, zR);
fprintf('       f[Hz]    M      1-a      wn       zeta   source\n');
for i = 1:numel(D.f_Hz)
    fprintf('      %5.2f  %6.3f  %7.4f  %7.4f  %7.4f   %s\n', D.f_Hz(i), pwY.M(i), pwY.one_minus_a(i), ...
        pwY.wn(i), pwY.zeta(i), D.method{i});
end
fprintf('      Drift: wn %.2f -> %.2f rad/s, zeta %.3f -> %.3f across %g-%g Hz. Cause: numerator zero (cm s + kc).\n', ...
    min(pwY.wn), max(pwY.wn), min(pwY.zeta), max(pwY.zeta), D.f_Hz(1), D.f_Hz(end));
fprintf('      With the honest ioType X/Ym_caseC, pointwise_id refuses: "%s"\n', pwYc.reason{1});
try
    load_lab2_summary('XU');
catch ME
    fprintf('      X/U: %s\n', ME.message);
end
xuNote = 'not available: no PWM data in the TA simulation adaptation (X/U is mm per PWM count)';
nF = numel(SF.f_Hz); nY = numel(D.f_Hz);
T2 = table([repmat({'X/F (mm/N)'}, nF, 1); repmat({'X/Ym (mm/mm), assuming required model'}, nY, 1); {'X/U (mm/PWM count)'}], ...
    [SF.f_Hz; D.f_Hz; NaN], [pwF.M; pwY.M; NaN], [pwF.phi_deg; pwY.phi_deg; NaN], ...
    [pwF.one_minus_a; pwY.one_minus_a; NaN], [pwF.wn; pwY.wn; NaN], [pwF.zeta; pwY.zeta; NaN], ...
    [pwF.reason; repmat({'prototype assumed (cm = 0) but data are Case C: numerator zero, estimates drift'}, nY, 1); {xuNote}], ...
    [repmat({'TA summary only (D10)'}, nF, 1); D.method; {'-'}], ...
    'VariableNames', {'io', 'f_Hz', 'M', 'phi_deg', 'one_minus_a', 'wn_rad_s', 'zeta', 'note', 'data_points'});
T2.source = repmat({source_label('TA_SIM')}, height(T2), 1);
writetable(T2, fullfile(tabDir, 'cp3_pointwise_lab2.csv'));
fprintf('      -> %s\n', fullfile(tabDir, 'cp3_pointwise_lab2.csv'));

fig = figure('Visible', 'off', 'Position', [100 100 860 640]);
theme(fig, 'light');
tl = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact');
title(tl, {'Pointwise \omega_n, \zeta from each TA data point (one estimate per frequency)', ...
    sprintf('Data: %s.  X/F: valid (k X/F is the prototype).  X/Y_m: prototype assumed, data are Case C', ...
    source_label('TA_SIM'))}, 'FontSize', 10);
ax1 = nexttile(tl); hold(ax1, 'on'); grid(ax1, 'on');
yline(ax1, pzA.wn(1), 'k:', 'LineWidth', 1.2, 'DisplayName', sprintf('true \\omega_n = %.3f rad/s (both carts)', pzA.wn(1)));
plot(ax1, SF.f_Hz, pwF.wn, 'd-', 'Color', cC, 'LineWidth', 1.3, 'MarkerSize', 7, 'DisplayName', 'X/F data');
plot(ax1, D.f_Hz, pwY.wn, 'o-', 'Color', cD, 'LineWidth', 1.3, 'MarkerSize', 7, 'DisplayName', 'X/Y_m data, c_m = 0 assumed');
ylabel(ax1, '\omega_n estimate (rad/s)'); legend(ax1, 'Location', 'northwest');
ax2 = nexttile(tl); hold(ax2, 'on'); grid(ax2, 'on');
yline(ax2, pzA.zeta(1), ':', 'Color', cC, 'LineWidth', 1.2, 'DisplayName', sprintf('X/F truth \\zeta = %.4f', pzA.zeta(1)));
yline(ax2, z1, ':', 'Color', cD, 'LineWidth', 1.2, 'DisplayName', sprintf('Case C denominator \\zeta_1 = %.4f', z1));
plot(ax2, SF.f_Hz, pwF.zeta, 'd-', 'Color', cC, 'LineWidth', 1.3, 'MarkerSize', 7, 'DisplayName', 'X/F data');
plot(ax2, D.f_Hz, pwY.zeta, 'o-', 'Color', cD, 'LineWidth', 1.3, 'MarkerSize', 7, 'DisplayName', 'X/Y_m data, c_m = 0 assumed');
xlabel(ax2, 'frequency f (Hz)'); ylabel(ax2, '\zeta estimate (-)'); legend(ax2, 'Location', 'northwest');
linkaxes([ax1 ax2], 'x');
exportgraphics(fig, fullfile(figDir, 'cp3_pointwise_lab2.png'), 'Resolution', 150);
close(fig);
fprintf('      -> %s\n', fullfile(figDir, 'cp3_pointwise_lab2.png'));

%% Part 2d (S4.4/S4.8): s-plane
p7 = oscar_params('oscar7_1200g_medium');
sets = {pA, 'caseA', 'TA Case A cart, X/F', 'd', cC; ...
        pR, 'engaged', 'TA engaged, required model X/Y_m (c_m = 0)', 's', cR; ...
        pC, 'caseC', 'TA Case C [EXT], X/Y_m', 'o', cD; ...
        p7, 'free', 'OSCAR 7 disengaged (Lab 1), X/F', '^', [0.49 0.18 0.56]};
fprintf('\nS4.4  s-plane   [%s]\n', source_label('MODEL'));
fig = figure('Visible', 'off', 'Position', [100 100 820 640]);
theme(fig, 'light');
ax = axes(fig); hold(ax, 'on'); grid(ax, 'on');
for j = 1:size(sets, 1)
    pz = poles_zeros(sets{j, 1}, sets{j, 2});
    plot(ax, real(pz.poles), imag(pz.poles), sets{j, 4}, 'Color', sets{j, 5}, 'MarkerFaceColor', sets{j, 5}, ...
        'MarkerSize', 8, 'DisplayName', sprintf('%s: poles, \\omega_n %.2f rad/s, \\zeta %.4f', sets{j, 3}, pz.wn(1), pz.zeta(1)));
    if ~isempty(pz.zeros)
        plot(ax, real(pz.zeros), imag(pz.zeros), 'o', 'Color', sets{j, 5}, 'LineWidth', 1.6, 'MarkerSize', 10, ...
            'DisplayName', sprintf('%s: zero at %.2f rad/s (-k_c/c_m)', sets{j, 3}, real(pz.zeros(1))));
    end
    fprintf('      %-46s poles %s; zeros %s\n', strrep(sets{j, 3}, '_', ''), ...
        strjoin(arrayfun(@(s) sprintf('%.3f%+.3fj', real(s), imag(s)), pz.poles, 'UniformOutput', false), ', '), ...
        strjoin(arrayfun(@(s) sprintf('%.3f', real(s)), pz.zeros, 'UniformOutput', false), ', '));
end
xline(ax, 0, 'k-', 'HandleVisibility', 'off'); yline(ax, 0, 'k-', 'HandleVisibility', 'off');
xlim(ax, [-40 5]); ylim(ax, [-30 30]);
xlabel(ax, 'Re(s) (rad/s)'); ylabel(ax, 'Im(s) (rad/s)');
legend(ax, 'Location', 'southwest', 'FontSize', 8);
title(ax, {'s-plane: poles (filled) and zeros (open circle)', ...
    sprintf('Source: %s (TA presets = TA SIMULATION settings; OSCAR 7 from Lab 1 peaks)', source_label('MODEL'))}, 'FontSize', 10);
exportgraphics(fig, fullfile(figDir, 'cp3_splane.png'), 'Resolution', 150);
close(fig);
fprintf('      -> %s\n', fullfile(figDir, 'cp3_splane.png'));

%% Part 2e (S4.7): order hypothesis for every theoretical FRF and for both data sets
fprintf('\nS4.7  Likely order (hypothesis, with limits)\n');
cases = {pA, 'X/F'; pR, 'X/Ym'; pC, 'X/Ym_caseC'; pR, 'Omega/U'; pR, 'Theta/U'; pR, 'Ahat/Xdd'; pR, 'Vf/Va'};
rows = cell(0, 9);
for j = 1:size(cases, 1)
    oh = order_hypothesis(cases{j, 1}, cases{j, 2});
    rows(end + 1, :) = {oh.ioType, oh.label, oh.slope_hf_dB_dec, oh.phase_start_deg, oh.phase_min_deg, ...
        oh.phase_end_deg, oh.n_poles, oh.n_zeros, oh.hypothesis}; %#ok<SAGROW>
    fprintf('      %-11s hf %6.1f dB/dec, phase %7.1f -> min %7.1f -> %7.1f deg: %s\n', oh.ioType, ...
        oh.slope_hf_dB_dec, oh.phase_start_deg, oh.phase_min_deg, oh.phase_end_deg, oh.hypothesis);
end
dsets = {struct('w', D.w_rad_s, 'H', D.H, 'ioType', 'X/Ym (TA data)', 'label', D.label); ...
         struct('w', SF.w_rad_s, 'H', HF, 'ioType', 'X/F (TA data)', 'label', source_label('TA_SIM'))};
for j = 1:numel(dsets)
    oh = order_hypothesis(dsets{j}, []);
    rows(end + 1, :) = {oh.ioType, oh.label, oh.slope_hf_dB_dec, oh.phase_start_deg, oh.phase_min_deg, ...
        oh.phase_end_deg, oh.n_poles, oh.n_zeros, oh.hypothesis}; %#ok<SAGROW>
    fprintf('      %-15s %s\n', oh.ioType, oh.hypothesis);
end
T3 = cell2table(rows, 'VariableNames', {'io', 'source', 'slope_hf_dB_dec', 'phase_start_deg', 'phase_min_deg', ...
    'phase_end_deg', 'n_poles', 'n_zeros', 'hypothesis'});
writetable(T3, fullfile(tabDir, 'cp3_order_hypothesis.csv'));
fprintf('      -> %s\n', fullfile(tabDir, 'cp3_order_hypothesis.csv'));

%% Closing summary (S4.10): the Checkpoint 3 answers in one place (values computed above)
ohC = order_hypothesis(pC, 'X/Ym_caseC');
ohR = order_hypothesis(pR, 'X/Ym');
fprintf('\nCheckpoint 3 summary\n');
fprintf(['  1. Input/output pairs (never on one gain axis):\n' ...
    '     X/Ym  input ym (motor-side displacement) -> output x, mm/mm   [%s, Case C sweep]\n' ...
    '     X/F   input F (force on the cart)        -> output x, mm/N    [%s, D10 summary]\n' ...
    '     X/U   %s\n'], D.label, source_label('TA_SIM'), xuNote);
fprintf(['  2. Likely order: required X/Ym model %.1f dB/dec -> two poles, no zeros; Case C %.1f dB/dec with the phase\n' ...
    '     dipping to %.1f deg and recovering to %.1f deg -> two poles and one zero (zero at %.1f rad/s).\n' ...
    '     The TA data alone span %.2f decades (1-6 Hz): slope "not reliably identifiable"; the order comes from\n' ...
    '     the model + phase shape, stated as a hypothesis.\n'], ohR.slope_hf_dB_dec, ohC.slope_hf_dB_dec, ...
    ohC.phase_min_deg, ohC.phase_end_deg, real(pzC.zeros(1)), log10(D.f_Hz(end)/D.f_Hz(1)));
fprintf(['  3. Pointwise ID: X/F data -> wn %.3f-%.3f rad/s, zeta %.4f-%.4f at every point (valid: k X/F is the\n' ...
    '     prototype; truth %.3f / %.4f). X/Ym data -> NOT valid (numerator zero): assuming cm = 0 the estimates drift\n' ...
    '     %.2f -> %.2f rad/s, zeta %.3f -> %.3f. A 0.1 %% magnitude error moves wn by %.2f %% at r = 0.25 but ~0 at r = 1:\n' ...
    '     use points near or above resonance (r >= 0.5) and check 1 - a > 0.\n'], min(pwF.wn), max(pwF.wn), ...
    min(pwF.zeta), max(pwF.zeta), pzA.wn(1), pzA.zeta(1), min(pwY.wn), max(pwY.wn), min(pwY.zeta), max(pwY.zeta), ...
    abs(100*(pwT.wn(1)/wn1 - 1)));
fprintf(['  4. Model vs data: Case C theory matches the X/Ym data; the required model (cm = 0) peaks at %.2f mm/mm\n' ...
    '     instead of %.2f and its phase ends at %.1f deg instead of %.1f deg at 6 Hz (cable damping omitted).\n' ...
    '     X/F model vs data: max gain error %.2f %%.\n'], gRpk, gCpk, FRd.phase_deg(end), D.phase_deg(end), ...
    max(abs(100*(SF.gain_mm_per_N./gTh - 1))));

fprintf('\nCheckpoint 3 demo complete. Figures: cp3_pointwise_sensitivity.png, cp3_lab2_XYm.png,\n');
fprintf('      cp3_lab2_XF.png, cp3_pointwise_lab2.png, cp3_splane.png. Tables: cp3_pointwise_ideal.csv,\n');
fprintf('      cp3_pointwise_lab2.csv, cp3_order_hypothesis.csv\n\n');
