function tests = test_simulate
%TEST_SIMULATE  S1.3 verify: oscar_simulate runs every subsystem and fills res.
%   The plan's S1.3 verify is "runs without error for each subsystem". This adds
%   cheap structural checks (sizes, grid, step count, discontinuity split, the
%   Case C velocity jump, and one steady state). The closed-form accuracy
%   tests live in each phase (test_free_msd, test_engaged, test_motor, ...).
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

function checkCommon(tc, res, tspan, nstates)
tc.verifyEqual(res.solver, 'ode45');
tc.verifyGreaterThan(res.nsteps, 0);
tc.verifyEqual(res.t(1), tspan(1));
tc.verifyEqual(res.t(end), tspan(2), 'AbsTol', 1e-12);
tc.verifyEqual(diff(res.t([1 2])), res.opts.dt, 'AbsTol', 1e-12);
tc.verifySize(res.X, [numel(res.t) nstates]);
tc.verifyTrue(all(isfinite(res.X(:))));
tc.verifyNotEmpty(res.label);
end

function testCartFree(tc)
p = oscar_params('demo_underdamped');
in = make_input('free', 'x0', 0.03);
res = oscar_simulate(p, in, [0 2]);
checkCommon(tc, res, [0 2], 2);
tc.verifyEqual(res.subsystem, 'cart');
tc.verifyEqual(res.x(1), 0.03);
tc.verifyEqual(res.xdd(1), -p.k0*0.03/p.m, 'RelTol', 1e-12);   % xdd from cart_accel at t = 0
tc.verifyLessThan(abs(res.x(end)), 0.03*0.01);                  % decayed (zeta 0.2)
end

function testCartEngagedStepSplitsAtBreak(tc)
p = oscar_params('ta_engaged_required');
in = make_input('step_ym', 'Y0', 0.010, 't_s', 1);
res = oscar_simulate(p, in, [0 30]);
checkCommon(tc, res, [0 30], 2);
tc.verifyEqual(res.segments, [0 1 30]);
tc.verifyEqual(max(abs(res.x(res.t < 1))), 0);                  % nothing happens before the step
xss = p.kc/(p.k0 + p.kc) * 0.010;
tc.verifyEqual(res.x(end), xss, 'RelTol', 1e-4);
tc.verifyEqual(res.ym(res.t >= 1), 0.010*ones(nnz(res.t >= 1), 1));
end

function testCaseCVelocityJump(tc)
p = oscar_params('ta_caseC');
in = make_input('step_ym', 'Y0', 0.010, 't_s', 1);
res = oscar_simulate(p, in, [0 2]);
i1 = find(res.t >= 1, 1);
tc.verifyEqual(res.xd(i1), p.cm*0.010/p.m, 'RelTol', 1e-9);     % xdot(0+) = cm*Y0/m (manual §6.2)
tc.verifyEqual(res.x(i1), 0, 'AbsTol', 1e-15);
end

function testCartForceStep(tc)
p = oscar_params('ta_partA_c4');
in = make_input('step_F', 'F0', 4, 't_s', 1);
res = oscar_simulate(p, in, [0 3]);
checkCommon(tc, res, [0 3], 2);
tc.verifyEqual(res.input_name, 'F');
end

function testCartSineSetsMaxStep(tc)
p = oscar_params('ta_engaged_required');
in = make_input('sine_ym', 'A', 0.010, 'f', 2);
res = oscar_simulate(p, in, [0 1]);
checkCommon(tc, res, [0 1], 2);
tc.verifyLessThanOrEqual(res.opts.MaxStep, 1/(20*2));
end

function testFullTwin(tc)
p = oscar_params('ta_engaged_required');
in = make_input('step_ym', 'Y0', 0.010, 't_s', 0.1);
res = oscar_simulate(p, in, [0 0.5], struct('subsystem', 'full'));
checkCommon(tc, res, [0 0.5], 5);
tc.verifyEqual(numel(res.ahat), numel(res.t));
tc.verifyEqual(numel(res.vf), numel(res.t));
% cart states agree with the 2-state cart run (strict 1e-7 test is S5.5)
rc = oscar_simulate(p, in, [0 0.5]);
tc.verifyLessThan(max(abs(res.x - rc.x)), 1e-6*max(abs(rc.x)));
tc.verifyGreaterThan(res.nsteps, rc.nsteps);                    % stiff sensor -> more steps
end

function testMotor(tc)
p = oscar_params('ta_engaged_required');
in = make_input('step_u', 'u0', 0.2, 't_s', 0);
res = oscar_simulate(p, in, [0 1], struct('subsystem', 'motor'));
checkCommon(tc, res, [0 1], 2);
tc.verifyEqual(res.w(end), p.mot.K*0.2, 'RelTol', 1e-6);       % 20 tau -> settled
end

function testAccelOnly(tc)
p = oscar_params('ta_engaged_required');
in = make_input('sine_xdd', 'amp', 1, 'f', 5);
res = oscar_simulate(p, in, [0 1], struct('subsystem', 'accel_only'));
checkCommon(tc, res, [0 1], 2);
tc.verifyEqual(numel(res.ahat), numel(res.t));
end

function testRcOnly(tc)
p = oscar_params('ta_engaged_required');
in = make_input('step_va', 'amp', 1, 't_s', 0);
res = oscar_simulate(p, in, [0 0.1], struct('subsystem', 'rc_only'));
checkCommon(tc, res, [0 0.1], 1);
tc.verifyEqual(res.vf(end), 1, 'RelTol', 1e-4);                 % 10 RC -> settled
end

function testEqViscousFrictionRuns(tc)
p = oscar_params('demo_underdamped', 'fric.on', true, 'fric.Fc', 0.5);
in = make_input('free', 'x0', 0.03);
res = oscar_simulate(p, in, [0 1]);
checkCommon(tc, res, [0 1], 2);
tc.verifyGreaterThan(res.c_eq, 0);
end

function testRejectsMismatchedInput(tc)
p = oscar_params('demo_underdamped');               % disengaged
in = make_input('step_ym', 'Y0', 0.01, 't_s', 0);
tc.verifyError(@() oscar_simulate(p, in, [0 1]), 'oscar_simulate:badInput');
in = make_input('step_u', 'u0', 0.2);
tc.verifyError(@() oscar_simulate(p, in, [0 1], struct('subsystem', 'accel_only')), 'oscar_simulate:badInput');
tc.verifyError(@() oscar_simulate(p, in, [0 1], struct('subsystem', 'bogus')), 'oscar_simulate:unknownSubsystem');
end
