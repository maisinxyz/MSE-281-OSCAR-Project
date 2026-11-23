function tests = test_lab1_identification
%TEST_LAB1_IDENTIFICATION  S2.5-S2.7 checks: identification table, overlay residuals, dry-friction evidence.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
tc.TestData.L1 = load_lab1_peaks();
tc.TestData.fk = fit_k_mextra(tc.TestData.L1);
end

% ---------------- S2.5 table ----------------
function testTableShapeAndValues(tc)
T = lab1_id_table(tc.TestData.L1, tc.TestData.fk);
tc.verifyEqual(height(T), 6);
tc.verifyEqual(T.trial', {'A1_C1', 'A2', 'A3', 'B2', 'D1', 'D2'});
need = {'load_kg', 'springs', 'm_kg', 'Td_s', 'wd_rad_s', 'delta_raw', 'zeta_raw', 'delta_corr', ...
    'zeta_corr', 'wn_raw_rad_s', 'wn_corr_rad_s', 'k_raw_N_m', 'k_corr_N_m', 'c_raw_N_s_m', ...
    'c_corr_N_s_m', 'n_peaks', 'flags', 'source'};
tc.verifyTrue(all(ismember(need, T.Properties.VariableNames)));
b2 = strcmp(T.trial, 'B2');
tc.verifyEqual(T.zeta_raw(b2), 0.080, 'AbsTol', 5e-4);
tc.verifyEqual(T.zeta_corr(b2), 0.173, 'AbsTol', 5e-4);
tc.verifyEqual(T.m_kg(b2), 1.2 + tc.TestData.fk.m_extra, 'AbsTol', 1e-12);
tc.verifyEqual(T.k_corr_N_m(b2), tc.TestData.fk.k0_medium, 'RelTol', 1e-12);
tc.verifyEqual(T.n_peaks(strcmp(T.trial, 'D2')), 3);
tc.verifyTrue(all(contains(T.flags(1:3), 'clipped')));
tc.verifyTrue(contains(T.flags{strcmp(T.trial, 'D2')}, 'Fig 9'));
tc.verifyTrue(all(strcmp(T.source, source_label('REAL_OSCAR7'))));
end

% ---------------- S2.6 overlay ----------------
function testOverlayAdjustB2(tc)
p = oscar7_from_fit(tc.TestData.fk);
L1 = tc.TestData.L1;
ov = lab1_overlay(L1.trials(strcmp({L1.trials.label}, 'B2')), p);
% c0 was adjusted on B2, so the model's second peak reproduces B2's
tc.verifyEqual(ov.peaks_model_mm(1), ov.peaks_meas_mm(1), 'AbsTol', 1e-9);   % start at the first peak
tc.verifyLessThan(abs(ov.resid_mm(2)), 0.05);
tc.verifyLessThan(abs(ov.resid_t_s(2)), 0.002);
tc.verifyEqual(ov.label_model, source_label('MODEL'));
end

function testOverlayEvaluateD1D2(tc)
p = oscar7_from_fit(tc.TestData.fk);
L1 = tc.TestData.L1;
ovD1 = lab1_overlay(L1.trials(strcmp({L1.trials.label}, 'D1')), p);
ovD2 = lab1_overlay(L1.trials(strcmp({L1.trials.label}, 'D2')), p);
tc.verifyNumElements(ovD1.resid_mm, 2);
tc.verifyNumElements(ovD2.resid_mm, 3);
% B2's zeta (0.173) is larger than D1's (0.128), so the model under-predicts D1's 2nd peak
tc.verifyLessThan(ovD1.resid_mm(2), 0);
tc.verifyEqual(ovD1.zeta_meas, 0.128, 'AbsTol', 5e-4);
tc.verifyEqual(ovD1.zeta_model, 0.173, 'AbsTol', 5e-4);
end

% ---------------- S2.7 dry friction ----------------
function testDryFrictionEvidence(tc)
df = lab1_dry_friction(tc.TestData.L1);
% amplitude-sorted points from the plan: 31.0->0.111, 15.6->0.128, 15.4->0.130, 12.4->0.173
tc.verifyEqual(df.amp_mm', [30.98 15.58 15.35 12.35], 'AbsTol', 0.01);
tc.verifyEqual(df.zeta_corr', [0.111 0.128 0.130 0.173], 'AbsTol', 5e-4);
tc.verifyEqual(df.pair_label', {'D2 (1-2)', 'D1', 'D2 (2-3)', 'B2'});
tc.verifyTrue(all(diff(df.zeta_corr) > 0));          % zeta rises as amplitude falls
tc.verifyEqual(df.trend, 'zeta_corr increases as amplitude decreases');
end

function testEquivalentViscousFormula(tc)
% c_eq = 4 Fc / (pi w X)
tc.verifyEqual(c_eq_coulomb(0.5, 26, 0.01), 4*0.5/(pi*26*0.01), 'RelTol', 1e-14);
end

% ---------------- helpers ----------------
function p = oscar7_from_fit(fk)
% OSCAR 7, 1200 g medium, c0 from B2 corrected zeta (what S2.9 will package as a preset)
p = oscar_params('demo_underdamped', 'm', fk.m_1200, 'k0', fk.k0_medium, ...
    'c0', 2*fk.m_1200*fk.zeta_medium*fk.wn_medium);
end

function c = c_eq_coulomb(Fc, w, X)
p = oscar_params('demo_underdamped', 'fric.on', true, 'fric.Fc', Fc, 'fric.wref', w, 'fric.Xref', X);
[~, c] = friction_force(0, p, []);
end
