function tests = test_lab2_partA
%TEST_LAB2_PARTA  S3.7 verify: Lab 2 Part A step files (TA SIMULATION, not hardware) vs the model.
%   Part A is a direct-force step (Case A) on a two-spring cart, not the motor-engaged OSCAR.
%   Input = force F [N] (column F_N), output = cart displacement x [m].
%   - step_metrics on the TA files: trial 1 (c 4) PO 48.639 %, zeta1 0.2236, Td 0.721 s, wn1 8.944,
%     rise 0.137 s, settling 1.891 s; trial 2 (c 20) PO not applicable, rise 0.442 s, settling 0.795 s
%   - the model (ode45, the file's own m, k, c, F0, onset) matches each file: RMSE < 0.1 mm
%   - trial 2 "compare trial simulations": of c = 10, 20, 30 the whole-curve RMSE picks c = 20
%   - compare_model_data on synthetic data (residual sign, RMSE, units)
%   Needs readtable (MATLAB). The TA files repeat the sample at t = 1.000 s (step logged as
%   extra rows); nothing here interpolates the data in time, so the repeats are harmless.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
root = fileparts(fileparts(mfilename('fullpath')));
addpath(root);
startup_oscar();
d = fullfile(root, 'data', 'lab2', 'partA_step');
tc.TestData.L1 = load_lab2_sim(fullfile(d, 'partA_step_trial1_c4.csv'));
tc.TestData.L2 = load_lab2_sim(fullfile(d, 'partA_step_trial2_c20.csv'));
end

function [res, p] = modelFor(L, c)
% Case A model with the file's own configuration (c overridable).
if nargin < 2; c = L.params.c_N_s_m; end
p = oscar_params('ta_partA_c4', 'm', L.params.m_kg, 'k0', L.params.k_total_N_m, 'c0', c);
in = make_input('step_F', 'F0', L.params.step_force_N, 't_s', L.params.step_onset_s);
res = oscar_simulate(p, in, [L.t_s(1) L.t_s(end)]);
end

function testOnsetMatchesForceColumn(tc)
for L = {tc.TestData.L1, tc.TestData.L2}
    i = find(L{1}.F_N ~= L{1}.F_N(1), 1);
    tc.verifyEqual(L{1}.t_s(i), L{1}.params.step_onset_s, 'AbsTol', 1e-12);
    tc.verifyEqual(L{1}.F_N(end), L{1}.params.step_force_N);
end
end

function testMetricsTrial1(tc)
L = tc.TestData.L1;
sm = step_metrics(L.t_s, L.x_m, L.params.step_onset_s);
tc.verifyTrue(sm.applicable.PO && sm.applicable.Td);
tc.verifyEqual(sm.PO, 48.639, 'AbsTol', 0.05);
tc.verifyEqual(sm.zeta1, 0.2236, 'AbsTol', 0.002);
tc.verifyEqual(sm.Td, 0.721, 'AbsTol', 0.005);
tc.verifyEqual(sm.wn1, 8.944, 'AbsTol', 0.02);
tc.verifyEqual(sm.rise_10_90, 0.137, 'AbsTol', 0.003);
tc.verifyEqual(sm.settling_2pct, 1.891, 'AbsTol', 0.005);
end

function testMetricsTrial2(tc)
L = tc.TestData.L2;
sm = step_metrics(L.t_s, L.x_m, L.params.step_onset_s);
tc.verifyFalse(sm.applicable.PO);
tc.verifyTrue(isnan(sm.zeta1));
tc.verifyTrue(contains(strjoin(sm.reason, ' '), 'A monotonic response does not prove overdamping'));
tc.verifyEqual(sm.rise_10_90, 0.442, 'AbsTol', 0.003);
tc.verifyEqual(sm.settling_2pct, 0.795, 'AbsTol', 0.005);
end

function testModelMatchesTA(tc)
for L = {tc.TestData.L1, tc.TestData.L2}
    res = modelFor(L{1});
    cmp = compare_model_data(res, L{1});
    tc.verifyLessThan(cmp.rmse_mm, 0.1, L{1}.file);
    tc.verifyEqual(cmp.n, L{1}.n);
    tc.verifyEqual(cmp.data_label, source_label('TA_SIM'));
end
end

function testTrial2CSweepPicksTwenty(tc)
L = tc.TestData.L2;
cs = [10 20 30];
r = zeros(size(cs));
for i = 1:numel(cs)
    r(i) = compare_model_data(modelFor(L, cs(i)), L).rmse_mm;
end
[~, k] = min(r);
tc.verifyEqual(cs(k), 20);
tc.verifyGreaterThan(min(r([1 3])), 10*r(2));          % clearly separated, not a tie
end

function testCompareModelDataSynthetic(tc)
% Pure function check with made-up numbers (no files): residual = model - data.
res = struct('t', (0:0.01:1)', 'x', 0.002*(0:0.01:1)', 'label', 'MODEL');
D = struct('t_s', [0.005; 0.5; 0.995], 'x_m', [0; 0.001; 0.001], 'label', 'ILLUSTRATIVE (Appendix A)');
cmp = compare_model_data(res, D);
tc.verifyEqual(cmp.r_m, 0.002*D.t_s - D.x_m, 'AbsTol', 1e-15);
tc.verifyEqual(cmp.rmse_m, sqrt(mean(cmp.r_m.^2)), 'RelTol', 1e-12);
tc.verifyEqual(cmp.rmse_mm, 1000*cmp.rmse_m, 'RelTol', 1e-12);
tc.verifyEqual(cmp.maxabs_mm, 1000*max(abs(cmp.r_m)), 'RelTol', 1e-12);
tc.verifyEqual(cmp.model_label, 'MODEL');
D.t_s(end) = 2;                                        % outside the model run
tc.verifyError(@() compare_model_data(res, D), 'compare_model_data:outsideModel');
end
