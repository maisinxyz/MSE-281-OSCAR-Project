function tests = test_motor_to_ym
%TEST_MOTOR_TO_YM  S3.5 verify: idealized motor -> crank -> prescribed ym -> cart.
%   ym(t) = A sin(theta(t)), theta from the motor model (tau w' + w = K u, theta' = w).
%   ym is PRESCRIBED: no cable-load feedback on the motor. No PWM -> cart claim.
%   - ym matches A sin(theta) on the motor grid and the closed-form theta(t) (CROSS-CHECK)
%   - steady crank frequency = K u0 / 2 pi (zero-crossing spacing pi / (K u0))
%   - the cart driven by the interpolated crank ym equals the cart driven by the exact
%     closed-form ym handle (interpolation does not change the answer)
%   - crank at the cart's natural frequency: late cart amplitude = |X/Ym(j K u0)| * A
%   - non-u input refused; make_input('motor_crank') points to motor_to_ym
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

function th = thetaClosed(t, p, u0)
% CROSS-CHECK (analytic): theta for a u step of u0 at t = 0 from rest.
tau = p.mot.tau;
th = p.mot.K*u0*(t - tau*(1 - exp(-t/tau)));
end

function testYmIsCrankOfTheta(tc)
p = oscar_params('ta_engaged_required');
u0 = 0.2;
[in_ym, mres] = motor_to_ym(p, make_input('step_u', 'u0', u0, 't_s', 0), [0 2]);
tc.verifyEqual(in_ym.signal, 'ym');
tc.verifyEqual(in_ym.fun(mres.t), p.mot.A*sin(mres.theta), 'AbsTol', 1e-12*p.mot.A);
tc.verifyLessThan(max(abs(in_ym.fun(mres.t) - p.mot.A*sin(thetaClosed(mres.t, p, u0)))), 1e-6*p.mot.A);
dymExact = p.mot.A*cos(mres.theta).*mres.w;
tc.verifyEqual(in_ym.dfun(mres.t), dymExact, 'AbsTol', 1e-12*max(abs(dymExact)));
tc.verifyTrue(contains(in_ym.desc, 'crank'));
tc.verifyTrue(contains(in_ym.desc, 'prescribed'));
tc.verifyTrue(isnan(in_ym.f));                          % not a pure sine
end

function testSteadyCrankFrequency(tc)
p = oscar_params('ta_engaged_required');
u0 = 0.2;                                                 % K u0 = 10 rad/s
[in_ym, mres] = motor_to_ym(p, make_input('step_u', 'u0', u0, 't_s', 0), [0 5]);
late = mres.t > 10*p.mot.tau;
t = mres.t(late);
y = in_ym.fun(t);
i = find(y(1:end-1).*y(2:end) < 0);
tz = t(i) - y(i).*(t(i+1) - t(i))./(y(i+1) - y(i));       % linear zero-crossing times
tc.verifyEqual(mean(diff(tz)), pi/(p.mot.K*u0), 'RelTol', 1e-3);
end

function testCartSeesSameYmAsExactHandle(tc)
p = oscar_params('ta_engaged_required');
u0 = 0.2;
tspan = [0 5];
in_ym = motor_to_ym(p, make_input('step_u', 'u0', u0, 't_s', 0), tspan);
r1 = oscar_simulate(p, in_ym, tspan);
% same ym written as a closed-form handle (CROSS-CHECK)
A = p.mot.A; K = p.mot.K; tau = p.mot.tau;
ex = make_input('sine_ym', 'A', A, 'f', 1);               % borrow the struct, replace the signal
ex.fun = @(t) A*sin(thetaClosed(t, p, u0));
ex.dfun = @(t) A*cos(thetaClosed(t, p, u0)).*K*u0.*(1 - exp(-t/tau));
ex.ym = ex.fun; ex.dym = ex.dfun; ex.f = NaN;
r2 = oscar_simulate(p, ex, tspan, struct('MaxStep', 1e-2));
tc.verifyLessThan(max(abs(r1.x - r2.x)), 1e-5*A);
end

function testResonantCrankAmplitude(tc)
p = oscar_params('ta_engaged_required');
wn = sqrt((p.k0 + p.kc)/p.m);
u0 = wn/p.mot.K;                                          % crank speed K u0 = wn (f = 1.42 Hz)
tspan = [0 40];                                           % 16 cart time constants (1/(zeta wn) = 2.5 s)
in_ym = motor_to_ym(p, make_input('step_u', 'u0', u0, 't_s', 0), tspan);
res = oscar_simulate(p, in_ym, tspan);
late = res.t >= tspan(2) - 2*2*pi/wn;                      % last two cycles
Xamp = (max(res.x(late)) - min(res.x(late)))/2;
expected = frf_theory(p, wn, 'X/Ym').mag * p.mot.A;       % kc/(c0 wn) * A = 55.9 mm
tc.verifyEqual(Xamp, expected, 'RelTol', 2e-3);
early = res.t <= 2;
tc.verifyLessThan(max(abs(res.x(early))), 0.6*expected);  % amplitude builds up (resonance)
end

function testRefusesNonU(tc)
p = oscar_params('ta_engaged_required');
tc.verifyError(@() motor_to_ym(p, make_input('step_ym', 'Y0', 0.01), [0 1]), 'motor_to_ym:badInput');
end

function testMakeInputPointsToMotorToYm(tc)
tc.verifyError(@() make_input('motor_crank', 'u0', 0.2, 't_s', 0), 'make_input:needsMotorToYm');
end
