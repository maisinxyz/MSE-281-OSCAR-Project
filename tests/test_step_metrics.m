function tests = test_step_metrics
%TEST_STEP_METRICS  S3.6 verify: step-response metrics with applicability checks (Lab 2 manual §6.1).
%   Simulated Lab 2 Part A cases (MODEL with the TA SIMULATION parameters m 1, k 80, F0 4 N):
%   - c 4  (zeta 0.2236): PO 48.64 %, tp = pi/wd, Td = 2 pi/wd, zeta1 and wn1 recovered,
%                         rise (10-90 %) 0.137 s, settling (+/-2 %) 1.890 s (plan S3.6 values)
%   - c 20 (zeta 1.118):  PO / Td / zeta1 "not applicable" with the stated reason;
%                         rise 0.442 s, settling 0.795 s still computed
%   - only one peak -> Td not applicable; tiny overshoot below the noise threshold -> none;
%     negative step gives the same metrics; x_initial from the pre-step samples
%   Closed forms below are CROSS-CHECKs (analytic).
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

function [res, p, ts] = partA(name, varargin)
p = oscar_params(name, varargin{:});
ts = 1;
res = oscar_simulate(p, make_input('step_F', 'F0', 4, 't_s', ts), [0 11]);
end

function testUnderdampedPartA(tc)
[res, p, ts] = partA('ta_partA_c4');
sm = step_metrics(res.t, res.x, ts);
wn = sqrt(p.k0/p.m); z = p.c0/(2*sqrt(p.m*p.k0)); wd = wn*sqrt(1 - z^2);   % CROSS-CHECK
tc.verifyTrue(sm.applicable.PO);
tc.verifyTrue(sm.applicable.Td);
tc.verifyTrue(sm.applicable.zeta);
tc.verifyEqual(sm.x_initial, 0, 'AbsTol', 1e-12);
tc.verifyEqual(sm.x_final, 4/p.k0, 'RelTol', 1e-3);
tc.verifyEqual(sm.PO, 100*exp(-z*pi/sqrt(1 - z^2)), 'AbsTol', 0.05);       % 48.64 %
tc.verifyEqual(sm.tp, pi/wd, 'AbsTol', 2e-3);
tc.verifyEqual(sm.Td, 2*pi/wd, 'AbsTol', 2e-3);                            % 0.721 s
tc.verifyEqual(sm.zeta1, z, 'AbsTol', 2e-3);                               % 0.2236
tc.verifyEqual(sm.wn1, wn, 'AbsTol', 0.02);                                % 8.944
tc.verifyEqual(sm.rise_10_90, 0.137, 'AbsTol', 2e-3);
tc.verifyEqual(sm.settling_2pct, 1.890, 'AbsTol', 3e-3);
tc.verifyTrue(sm.settled_at_end);
end

function testOverdampedPartA(tc)
[res, ~, ts] = partA('ta_partA_c20');
sm = step_metrics(res.t, res.x, ts);
tc.verifyFalse(sm.applicable.PO);
tc.verifyFalse(sm.applicable.Td);
tc.verifyFalse(sm.applicable.zeta);
tc.verifyTrue(isnan(sm.PO) && isnan(sm.zeta1) && isnan(sm.wn1) && isnan(sm.Td));
msg = strjoin(sm.reason, ' ');
tc.verifyTrue(contains(msg, 'no overshoot'));
tc.verifyTrue(contains(msg, 'A monotonic response does not prove overdamping'));
tc.verifyEqual(sm.rise_10_90, 0.442, 'AbsTol', 2e-3);
tc.verifyEqual(sm.settling_2pct, 0.795, 'AbsTol', 3e-3);
end

function testOnePeakOnly(tc)
% zeta 0.8: overshoot 1.5 % (above the 0.5 % threshold) but the 2nd overshoot is ~0.02 %
p0 = oscar_params('ta_partA_c4');
[res, ~, ts] = partA('ta_partA_c4', 'c0', 2*0.8*sqrt(p0.m*p0.k0));
sm = step_metrics(res.t, res.x, ts);
tc.verifyTrue(sm.applicable.PO);
tc.verifyEqual(sm.PO, 100*exp(-0.8*pi/0.6), 'AbsTol', 0.05);
tc.verifyFalse(sm.applicable.Td);
tc.verifyTrue(isnan(sm.Td));
tc.verifyTrue(contains(strjoin(sm.reason, ' '), 'only one peak'));
tc.verifyTrue(sm.applicable.zeta);                     % zeta1 from PO is still defined
tc.verifyEqual(sm.zeta1, 0.8, 'AbsTol', 2e-3);
tc.verifyTrue(isnan(sm.wn1));                          % needs Td
end

function testNoiseThreshold(tc)
% zeta 0.9: true overshoot 0.15 % of the step, below the 0.5 % threshold -> treated as none
p0 = oscar_params('ta_partA_c4');
[res, ~, ts] = partA('ta_partA_c4', 'c0', 2*0.9*sqrt(p0.m*p0.k0));
sm = step_metrics(res.t, res.x, ts);
tc.verifyFalse(sm.applicable.PO);
sm2 = step_metrics(res.t, res.x, ts, struct('noise_frac', 1e-4));
tc.verifyTrue(sm2.applicable.PO);
tc.verifyEqual(sm2.PO, 100*exp(-0.9*pi/sqrt(1 - 0.81)), 'AbsTol', 0.01);
end

function testNegativeStepAndOffset(tc)
[res, ~, ts] = partA('ta_partA_c4');
off = 0.050;                                            % e.g. the TA's x_static
smP = step_metrics(res.t, res.x, ts);
smN = step_metrics(res.t, off - res.x, ts);
tc.verifyEqual(smN.x_initial, off, 'AbsTol', 1e-12);
tc.verifyEqual(smN.step, -smP.step, 'RelTol', 1e-12);
for f = {'PO', 'tp', 'Td', 'zeta1', 'wn1', 'rise_10_90', 'settling_2pct'}
    tc.verifyEqual(smN.(f{1}), smP.(f{1}), 'RelTol', 1e-9, f{1});
end
end

function testDefinitionsStated(tc)
[res, ~, ts] = partA('ta_partA_c4');
sm = step_metrics(res.t, res.x, ts);
d = strjoin(sm.definitions, ' ');
tc.verifyTrue(contains(d, '10 %') && contains(d, '90 %') && contains(d, '2 %'));
tc.verifyError(@() step_metrics(res.t, res.x, 20), 'step_metrics:badStepTime');
end
