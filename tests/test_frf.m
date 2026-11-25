function tests = test_frf
%TEST_FRF  S4.2 / S4.3 verify: the FRF tools against each other and against the TA data.
%   S4.2  frf_by_simulation (ode45 sine runs + sine-cosine fit, no transfer function used)
%         vs frf_theory (closed-form factors) for X/Ym, X/Ym_caseC, X/F, Ahat/Xdd, Vf/Va:
%         gain within 1e-4 relative, phase within 0.05 deg. CROSS-CHECK: two independent routes.
%   S4.2  frf_theory sanity: DC gains, phase limits (never wrapped), units differ between
%         X/F (m/N) and X/Ym (m/m), unknown ioType errors; frf_by_simulation rejects X/U, Vf/Xdd.
%   S4.3  frf_from_timeseries on the TA raw files 1-6 Hz (TA SIMULATION, not hardware; Case C,
%         input = ym, output = x) reproduces the TA summary (X/Ym in mm/mm) within 0.5 % gain
%         and 0.5 deg, using the TA's own fit window; frf_theory 'X/Ym_caseC' matches it too.
%         The 1.25 / 1.5 / 1.75 Hz summary rows have no raw file and are never recomputed.
%   Every X/Ym number here has input ym [m] and output x [m]; X/F has input F [N] (rule 8).
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

% ---- helpers ---------------------------------------------------------------------
function checkSimVsTheory(tc, p, io, f)
% CROSS-CHECK: ode45 sine runs vs closed-form H(jw). Gain 1e-4 relative, phase 0.05 deg.
S = frf_by_simulation(p, io, f);
T = frf_theory(p, 2*pi*f(:), io);                      % p.engaged/caseC are irrelevant to frf_theory
tc.verifyEqual(S.mag, T.mag, 'RelTol', 1e-4, [io ' gain']);
tc.verifyLessThan(max(abs(S.phase_deg - T.phase_deg)), 0.05);
tc.verifyEqual(S.units, T.units, [io ' units']);
tc.verifyEqual(S.ioType, io);
end

function p = paramsFor(io)
switch io
    case 'X/Ym',       p = oscar_params('ta_engaged_required');
    case 'X/Ym_caseC', p = oscar_params('ta_caseC');
    case 'X/F',        p = oscar_params('ta_partA_c4');
    otherwise,         p = oscar_params('ta_engaged_required');   % sensor/RC defaults live in every preset
end
end

% ---- S4.2: simulation vs theory ---------------------------------------------------
function testSimVsTheoryXYm(tc)
% required engaged model (cm = 0): wn = sqrt((k0+kc)/m) = 8.944 rad/s = 1.4235 Hz; tau = 2.5 s
p = paramsFor('X/Ym');
fn = sqrt((p.k0 + p.kc)/p.m)/(2*pi);
checkSimVsTheory(tc, p, 'X/Ym', [0.5 fn 3]);           % below / at / above resonance
end

function testSimVsTheoryXYmCaseC(tc)
% Case C EXT (adds cm): zero at -kc/cm, resonance near 1.42 Hz
p = paramsFor('X/Ym_caseC');
fn = sqrt((p.k0 + p.kc)/p.m)/(2*pi);
checkSimVsTheory(tc, p, 'X/Ym_caseC', [1 fn 5]);
end

function testSimVsTheoryXF(tc)
% Case A direct force, m 1, k 80, c 4: units m/N (input is a FORCE, not ym)
p = paramsFor('X/F');
fn = sqrt(p.k0/p.m)/(2*pi);
checkSimVsTheory(tc, p, 'X/F', [0.5 fn 4]);
end

function testSimVsTheoryAccelerometer(tc)
% sensor wa = 800 rad/s (127.3 Hz), za = 0.02: sharp resonance, so sample on both sides of it
p = paramsFor('Ahat/Xdd');
fa = p.acc.wa/(2*pi);
checkSimVsTheory(tc, p, 'Ahat/Xdd', [20 100 fa 150]);
end

function testSimVsTheoryRC(tc)
% RC = 10 kOhm * 1 uF -> corner 1/RC = 100 rad/s = 15.9 Hz
p = paramsFor('Vf/Va');
fc = 1/(p.rc.R*p.rc.C)/(2*pi);
checkSimVsTheory(tc, p, 'Vf/Va', [2 fc 80]);
end

function testSimRejectsUnsupportedIoType(tc)
p = paramsFor('X/Ym');
tc.verifyError(@() frf_by_simulation(p, 'X/U', 1), 'frf_by_simulation:unsupportedIoType');
tc.verifyError(@() frf_by_simulation(p, 'Vf/Xdd', 1), 'frf_by_simulation:unsupportedIoType');
tc.verifyError(@() frf_by_simulation(p, 'X/F', 0), 'frf_by_simulation:badFrequency');
end

% ---- frf_theory sanity ------------------------------------------------------------
function testTheoryDcGains(tc)
pe = oscar_params('ta_engaged_required');
pa = oscar_params('ta_partA_c4');
w0 = 0;                                                % DC (exercises the integrator branch too)
Fx = frf_theory(pa, w0, 'X/F');
tc.verifyEqual(Fx.H0, 1/pa.k0, 'RelTol', 1e-14);
tc.verifyEqual(Fx.mag, 1/pa.k0, 'RelTol', 1e-12);      % H(j0) equals H0
Fy = frf_theory(pe, w0, 'X/Ym');
tc.verifyEqual(Fy.H0, pe.kc/(pe.k0 + pe.kc), 'RelTol', 1e-14);
tc.verifyEqual(Fy.mag, Fy.H0, 'RelTol', 1e-12);
Fc = frf_theory(oscar_params('ta_caseC'), w0, 'X/Ym_caseC');
tc.verifyEqual(Fc.mag, Fc.H0, 'RelTol', 1e-12);        % cm does not change the DC gain
tc.verifyEqual(Fc.H0, Fy.H0, 'RelTol', 1e-14);
Fo = frf_theory(pe, w0, 'Omega/U');
tc.verifyEqual(Fo.H0, pe.mot.K);
tc.verifyEqual(Fo.mag, pe.mot.K, 'RelTol', 1e-12);
Fa = frf_theory(pe, w0, 'Ahat/Xdd');
tc.verifyEqual(Fa.H0, 1);
tc.verifyEqual(Fa.mag, 1, 'RelTol', 1e-12);
Fr = frf_theory(pe, w0, 'Vf/Va');
tc.verifyEqual(Fr.H0, 1);
tc.verifyEqual(Fr.mag, 1, 'RelTol', 1e-12);
Fs = frf_theory(pe, w0, 'Vf/Xdd');
tc.verifyEqual(Fs.H0, pe.sens.g);
tc.verifyEqual(Fs.mag, pe.sens.g, 'RelTol', 1e-12);
tc.verifyEqual([Fx.phase_deg Fy.phase_deg Fa.phase_deg Fr.phase_deg Fs.phase_deg], zeros(1, 5), 'AbsTol', 1e-12);
end

function testTheoryPhaseLimitsNeverWrap(tc)
pa = oscar_params('ta_partA_c4');
pe = oscar_params('ta_engaged_required');
w = logspace(-2, 6, 400)';
Fx = frf_theory(pa, w, 'X/F');
tc.verifyEqual(Fx.phase_deg(1), 0, 'AbsTol', 0.1);
tc.verifyEqual(Fx.phase_deg(end), -180, 'AbsTol', 0.01);       % approaches -180 from above
tc.verifyTrue(all(Fx.phase_deg <= 0) && all(Fx.phase_deg >= -180));
tc.verifyTrue(all(diff(Fx.phase_deg) <= 1e-9));                % monotone lag, no jump to +180
Fy = frf_theory(pe, w, 'X/Ym');
tc.verifyEqual(Fy.phase_deg(end), -180, 'AbsTol', 0.01);
tc.verifyTrue(all(Fy.phase_deg <= 0));
Fs = frf_theory(pe, w, 'Vf/Xdd');
tc.verifyEqual(Fs.phase_deg(end), -270, 'AbsTol', 0.1);        % -180 (sensor) - 90 (RC), not +90
tc.verifyTrue(all(Fs.phase_deg <= 0));
tc.verifyTrue(all(diff(Fs.phase_deg) <= 1e-9));
% Case C has a zero at -kc/cm. Since cm/kc > (c0+cm)/(k0+kc) here, the zero's lead slightly
% exceeds the pole lag at very low frequency (small genuine positive phase, < 1 deg), then the
% curve goes to -90 (relative degree 1) with no 360 deg jump.
Fc = frf_theory(oscar_params('ta_caseC'), w, 'X/Ym_caseC');
tc.verifyLessThan(max(Fc.phase_deg), 1);
tc.verifyLessThan(max(abs(diff(Fc.phase_deg))), 30);
tc.verifyEqual(Fc.phase_deg(end), -90, 'AbsTol', 0.01);        % relative degree 1
end

function testTheoryUnitsAndInputNamesDiffer(tc)
% rule 8: X/F (m/N, input force) must never be mistaken for X/Ym (m/m, input motor displacement)
pa = oscar_params('ta_partA_c4');
pe = oscar_params('ta_engaged_required');
Fx = frf_theory(pa, 1, 'X/F');
Fy = frf_theory(pe, 1, 'X/Ym');
tc.verifyEqual(Fx.units, 'm/N');
tc.verifyEqual(Fy.units, 'm/m');
tc.verifyFalse(strcmp(Fx.units, Fy.units));
tc.verifyFalse(strcmp(Fx.input_name, Fy.input_name));
tc.verifyEqual(Fx.ioType, 'X/F');
tc.verifyEqual(Fy.ioType, 'X/Ym');
tc.verifyEqual(Fy.label, source_label('MODEL'));
end

function testTheoryUnknownIoType(tc)
p = oscar_params('ta_engaged_required');
tc.verifyError(@() frf_theory(p, 1, 'X/U'), 'frf_theory:unknownIoType');
tc.verifyError(@() frf_theory(p, -1, 'X/F'), 'frf_theory:badFrequency');
end

function testTheoryClosedFormXYm(tc)
% hand formula for the required model, CROSS-CHECK against the factor-angle implementation
p = oscar_params('ta_engaged_required');
w = [0.3 2 8.944 20 100]';
k = p.k0 + p.kc;
H = p.kc ./ (k - p.m*w.^2 + 1i*p.c0*w);
F = frf_theory(p, w, 'X/Ym');
tc.verifyEqual(F.mag, abs(H), 'RelTol', 1e-12);
tc.verifyEqual(F.phase_deg, rad2deg(unwrap(angle(H))), 'AbsTol', 1e-9);
tc.verifyEqual(F.H, H, 'RelTol', 1e-12);
end

% ---- S4.3: frf_from_timeseries vs the TA summary ----------------------------------
function testTaRawFilesReproduceSummary(tc)
% TA SIMULATION (not hardware). Case C, input ym [m], output x [m]; gain in mm/mm = m/m.
% Window: the TA's own fit window (summary window_start_s/window_end_s). The 2 and 3 Hz
% raw exports end BEFORE the TA's window does (9.97 s vs 12.2 s; 10.39 s vs 11.0 s), so the
% TA window cannot be reproduced there: use the last 5 whole cycles of the raw file instead
% (still steady state: the engaged cart's slowest decay is 1 s, so > 9 time constants).
S = load_lab2_summary('XYm');
root = fileparts(fileparts(mfilename('fullpath')));
rawFreq = 1:6;
errG = zeros(size(rawFreq)); errP = zeros(size(rawFreq));
fprintf('\nS4.3  TA raw (Case C, X/Ym) vs TA summary   [TA SIMULATION, not hardware]\n');
fprintf('  f[Hz]  window                  n   G_fit    G_TA    dG[%%]   ph_fit    ph_TA   dph[deg]\n');
for j = 1:numel(rawFreq)
    f = rawFreq(j);
    i = find(S.f_Hz == f);
    tc.verifyFalse(S.summary_only(i));                  % never recompute summary-only rows
    L = load_lab2_sim(fullfile(root, 'data', 'lab2', 'partB_sweep', sprintf('partB_caseC_%dHz_raw.csv', f)));
    tc.verifyEqual(L.input_name, 'ym_m');
    tc.verifyEqual(L.params.frequency_Hz, f);
    w0 = S.window_start_s(i); w1 = S.window_end_s(i);
    if w1 <= L.t_s(end) + 1e-9
        k = L.t_s >= w0 - 1e-9 & L.t_s <= w1 + 1e-9;    % the TA's window
        tag = sprintf('TA %.2f-%.2f s', w0, w1);
        tc.verifyEqual(nnz(k), S.window_samples(i));    % same samples as the TA used
    else
        k = L.t_s >= L.t_s(end) - 5/f - 1e-9;           % last 5 whole cycles of the export
        tag = sprintf('last 5 cyc %.2f-%.2f', L.t_s(find(k, 1)), L.t_s(end));
    end
    [G, ph, fit] = frf_from_timeseries(L.t_s(k), L.ym_m(k), L.x_m(k), f);
    Gmm = G;                                            % x[m]/ym[m] = mm/mm, no conversion needed
    errG(j) = abs(Gmm/S.gain_mm_per_mm(i) - 1);
    errP(j) = abs(ph - S.phase_deg(i));
    fprintf('  %4g   %-22s %5d  %.5f  %.5f  %+.3f  %8.3f  %8.3f  %+.3f\n', f, tag, fit.n, Gmm, ...
        S.gain_mm_per_mm(i), 100*(Gmm/S.gain_mm_per_mm(i) - 1), ph, S.phase_deg(i), ph - S.phase_deg(i));
    tc.verifyLessThan(errG(j), 0.005);
    tc.verifyLessThan(errP(j), 0.5);
    tc.verifyLessThan(fit.y_rms_resid, 0.01*fit.y_amp);  % TA's own "residual < 1 %" statement
end
fprintf('  max |dG| = %.4f %%   max |dphi| = %.4f deg\n', 100*max(errG), max(errP));
end

function testTheoryCaseCMatchesTaSummary(tc)
% frf_theory('X/Ym_caseC') with the TA settings vs the TA summary (all 9 rows, incl. summary-only).
% Tolerance 0.5 % gain, 0.5 deg: the same budget as the fit (the TA fits a window that is not a
% whole number of cycles at some frequencies, which biases the TA gain by up to ~0.15 %, 1 Hz).
% The summary phase is unwrapped and starts near 0, as does frf_theory's, so they compare directly.
S = load_lab2_summary('XYm');
p = oscar_params('ta_caseC');
tc.verifyEqual(S.params.m_kg, p.m);
tc.verifyEqual(S.params.k0_N_m, p.k0);
tc.verifyEqual(S.params.km_N_m, p.kc);                 % TA km is the handout's kc
tc.verifyEqual(S.params.c0_N_s_m, p.c0);
tc.verifyEqual(S.params.cm_N_s_m, p.cm);
T = frf_theory(p, 2*pi*S.f_Hz, 'X/Ym_caseC');
tc.verifyEqual(T.mag, S.gain, 'RelTol', 0.005);
tc.verifyLessThan(max(abs(T.phase_deg - S.phase_deg)), 0.5);
tc.verifyEqual(T.units, 'm/m');
end
