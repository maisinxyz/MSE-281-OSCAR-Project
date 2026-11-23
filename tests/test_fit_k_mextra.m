function tests = test_fit_k_mextra
%TEST_FIT_K_MEXTRA  S2.4 verify: k_small, m_extra and their bands; k0_medium.
%   Plan values (S2.4): k ~ 419 N/m, m_extra ~ 0.174 kg; Td +/-0.005 s band k 390-455 N/m,
%   m_extra 0.11-0.27 kg; two-point fits 0.12 / 0.17 / 0.22 kg; k0_medium ~ 948 N/m.
%   The plan's 419 / 0.174 / 948 use wn from the RAW (biased) zeta. The twin uses wn from
%   the OFFSET-CORRECTED zeta (DESIGN_LOG S2.4 ruling), giving ~421.7 / 0.173 / ~970; the
%   raw-zeta alternative is still computed and must reproduce the plan's numbers.
%   The plan's k band 390-455 is reproduced by moving ONE run's Td at a time (395-452);
%   the worst case (all runs at once) is reported separately. The plan's two-point values
%   0.12/0.17/0.22 come from wn = wd (damping ignored): alt_wd_only reproduces them.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
tc.TestData.fk = fit_k_mextra(load_lab1_peaks());
end

function testCentralValues(tc)
fk = tc.TestData.fk;
tc.verifyEqual(fk.k_small, 421.7, 'AbsTol', 0.5);
tc.verifyEqual(fk.m_extra, 0.1733, 'AbsTol', 5e-4);
tc.verifyEqual(fk.units.k_small, 'N/m');
tc.verifyEqual(fk.used_trials, {'A3', 'A1_C1', 'A2'});
end

function testRawZetaAlternativeMatchesPlan(tc)
fk = tc.TestData.fk;
tc.verifyEqual(fk.alt_raw_zeta.k_small, 419, 'AbsTol', 1);
tc.verifyEqual(fk.alt_raw_zeta.m_extra, 0.174, 'AbsTol', 1e-3);
tc.verifyEqual(fk.alt_raw_zeta.k0_medium, 948, 'AbsTol', 1);
end

function testTimingBand(tc)
fk = tc.TestData.fk;
tc.verifyEqual(fk.k_band, [395 452], 'AbsTol', 2);             % inside the plan's 390-455
tc.verifyEqual(fk.m_extra_band, [0.119 0.235], 'AbsTol', 0.003);
tc.verifyEqual(fk.k_band_worst, [377 479], 'AbsTol', 2);
tc.verifyLessThan(fk.k_band_worst(1), fk.k_band(1));
tc.verifyGreaterThan(fk.m_extra_band_worst(2), fk.m_extra_band(2));
tc.verifyLessThan(fk.k_band(1), fk.k_small);
tc.verifyGreaterThan(fk.k_band(2), fk.k_small);
end

function testTwoPointFits(tc)
fk = tc.TestData.fk;
tc.verifyEqual(fk.two_point.m_extra, [0.105 0.162 0.219], 'AbsTol', 0.002);
tc.verifyNumElements(fk.two_point.pairs, 3);
% plan's rough values come from wn = wd
tc.verifyEqual(fk.alt_wd_only.two_point_m_extra, [0.12 0.17 0.22], 'AbsTol', 0.005);
end

function testMediumSprings(tc)
fk = tc.TestData.fk;
tc.verifyEqual(fk.medium_trial, 'B2');
tc.verifyEqual(fk.m_1200, 1.2 + fk.m_extra, 'AbsTol', 1e-12);
tc.verifyEqual(fk.k0_medium, 970, 'AbsTol', 2);
tc.verifyEqual(fk.k0_medium, fk.m_1200*fk.wn_medium^2, 'RelTol', 1e-12);
tc.verifyLessThan(fk.k0_band(1), fk.k0_medium);
tc.verifyGreaterThan(fk.k0_band(2), fk.k0_medium);
tc.verifyLessThan(fk.k0_band_worst(1), fk.k0_band(1));
% model built from these numbers reproduces the measured B2 period
zeta = fk.zeta_medium;
tc.verifyEqual(sqrt(fk.k0_medium/fk.m_1200)*sqrt(1 - zeta^2), 2*pi/0.24, 'RelTol', 1e-12);
end

function testAssumptionsStated(tc)
fk = tc.TestData.fk;
txt = strjoin(fk.assumptions, ' ');
tc.verifySubstring(txt, 'same springs');
tc.verifySubstring(txt, 'massless');
tc.verifySubstring(txt, 'clipped');
end
