function tests = test_log_decrement
%TEST_LOG_DECREMENT  S2.3 verify: hand values from the Lab 1 peaks, refusals, n-cycle form, peak picking.
%   Hand values (IMPLEMENTATION_PLAN S2.3): B2 zeta_raw 0.080 / zeta_corr 0.173, wd 26.18;
%   D1 0.071 / 0.128; D2 (Fig 9) pair 1 0.111, pair 2 0.130; overdamped trace -> refusal.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
tc.TestData.L1 = load_lab1_peaks();
end

function tr = trial(tc, label)
L1 = tc.TestData.L1;
tr = L1.trials(strcmp({L1.trials.label}, label));
end

function testB2(tc)
tr = trial(tc, 'B2');
raw = log_decrement(tr.t_s, tr.peaks_raw_mm, 1.374);
cor = log_decrement(tr.t_s, tr.peaks_corr_mm, 1.374);
tc.verifyEqual(raw.zeta, 0.080, 'AbsTol', 5e-4);
tc.verifyEqual(cor.zeta, 0.173, 'AbsTol', 5e-4);
tc.verifyEqual(cor.wd, 26.18, 'AbsTol', 5e-3);
tc.verifyTrue(cor.valid);
end

function testD1(tc)
tr = trial(tc, 'D1');
tc.verifyEqual(log_decrement(tr.t_s, tr.peaks_raw_mm, 1).zeta, 0.071, 'AbsTol', 5e-4);
tc.verifyEqual(log_decrement(tr.t_s, tr.peaks_corr_mm, 1).zeta, 0.128, 'AbsTol', 5e-4);
end

function testD2Pairs(tc)
tr = trial(tc, 'D2');
p1 = log_decrement(tr.t_s(1:2), tr.peaks_corr_mm(1:2), 1);
p2 = log_decrement(tr.t_s(2:3), tr.peaks_corr_mm(2:3), 1);
tc.verifyEqual(p1.zeta, 0.111, 'AbsTol', 5e-4);
tc.verifyEqual(p2.zeta, 0.130, 'AbsTol', 5e-4);
end

function testNCycleForm(tc)
% geometric peaks with ratio r over 3 cycles: delta = -ln r exactly
r = 0.6;
id = log_decrement([0 0.25 0.5 0.75], 10*r.^(0:3), 2);
tc.verifyEqual(id.n_cycles, 3);
tc.verifyEqual(id.delta, -log(r), 'RelTol', 1e-12);
tc.verifyEqual(id.Td, 0.25, 'RelTol', 1e-12);
z = -log(r)/sqrt(4*pi^2 + log(r)^2);
wn = (2*pi/0.25)/sqrt(1 - z^2);
tc.verifyEqual(id.zeta, z, 'RelTol', 1e-12);
tc.verifyEqual(id.wn, wn, 'RelTol', 1e-12);
tc.verifyEqual(id.k, 2*wn^2, 'RelTol', 1e-12);
tc.verifyEqual(id.c, 2*2*z*wn, 'RelTol', 1e-12);
end

function testNoMassGivesNaNkc(tc)
id = log_decrement([0 0.25], [10 6], []);
tc.verifyTrue(id.valid);
tc.verifyTrue(isnan(id.k) && isnan(id.c));
end

function testFewerThanTwoPeaksRefused(tc)
id = log_decrement(1, 10, 1);
tc.verifyFalse(id.valid);
tc.verifySubstring(id.reason, 'not reliably identifiable: fewer than 2 peaks');
tc.verifyTrue(isnan(id.zeta));
end

function testNonDecayingRefused(tc)
id = log_decrement([0 0.25], [10 10.5], 1);
tc.verifyFalse(id.valid);
tc.verifySubstring(id.reason, 'not reliably identifiable: non-decaying peaks');
id = log_decrement([0 0.25], [10 -2], 1);              % not measured from rest
tc.verifyFalse(id.valid);
end

function testClippedFlaggedButComputed(tc)
tr = trial(tc, 'A2');
id = log_decrement(tr.t_s, tr.peaks_corr_mm, 1.374, 'clipped', tr.clipped);
tc.verifyTrue(id.valid);
tc.verifyTrue(isfinite(id.zeta));
tc.verifyTrue(any(contains(id.warnings, 'first peak clipped')));
end

function testOverdampedTraceRefused(tc)
p = oscar_params('demo_overdamped');
res = oscar_simulate(p, make_input('free', 'x0', 0.03), [0 2]);
[tp, xp] = find_peaks_simple(res.t, res.x);
tc.verifyEmpty(tp);
id = log_decrement(tp, xp, p.m);
tc.verifyFalse(id.valid);
tc.verifySubstring(id.reason, 'fewer than 2 peaks');
end

function testFindPeaksOnSine(tc)
t = (0:1e-3:2)';
x = 3*sin(2*pi*1.3*t + 0.4);
[tp, xp] = find_peaks_simple(t, x);
tTrue = ((pi/2 - 0.4) + 2*pi*(0:2))/(2*pi*1.3);
tc.verifyEqual(tp(:)', tTrue, 'AbsTol', 1e-5);         % parabolic refinement beats the 1 ms grid
tc.verifyEqual(xp(:)', 3*ones(1, 3), 'RelTol', 1e-5);
end

function testFindPeaksIgnoresEndpointsAndTinyWiggles(tc)
t = (0:1e-3:1)';
x = exp(-3*t) + 1e-9*sin(200*t);                         % decaying, numerically wiggly tail
[tp, ~] = find_peaks_simple(t, x);
tc.verifyEmpty(tp);
end
