function tests = test_motor
%TEST_MOTOR  S3.4 verify: DC motor module on its own, tau*wdot + w = K*u, thetadot = w.
%   Input = u(t), unit command (dimensionless); outputs = w [rad/s], theta [rad].
%   tau, K are ASSUMED (D8): the test uses whatever the preset holds.
%   - u step: ode45 vs closed forms for w and theta (CROSS-CHECK, written here)
%   - motor_rhs is exactly the state equations
%   - theta keeps ramping under a sustained command: not a position servo
%   - frf_from_timeseries recovers a known gain/phase from a synthetic sine
%   - FRF by ode45 sine runs (frf_by_simulation) vs frf_theory for Omega/U and Theta/U,
%     and frf_theory vs the hand formulas
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

function p = motorParams()
p = oscar_params('ta_engaged_required');               % every preset carries the motor defaults
end

% ---- time response -----------------------------------------------------------
function testStepClosedForm(tc)
p = motorParams();
K = p.mot.K; tau = p.mot.tau;
u0 = 0.2; ts = 0.1;
res = oscar_simulate(p, make_input('step_u', 'u0', u0, 't_s', ts), [0 1], struct('subsystem', 'motor'));
tp = max(res.t - ts, 0);
w = K*u0*(1 - exp(-tp/tau));                           % CROSS-CHECK (analytic)
th = K*u0*(tp - tau*(1 - exp(-tp/tau)));
tc.verifyLessThan(max(abs(res.w - w)), 1e-6*K*u0);
tc.verifyLessThan(max(abs(res.theta - th)), 1e-6*abs(th(end)));
tc.verifyEqual(max(abs([res.w(res.t < ts); res.theta(res.t < ts)])), 0);
end

function testRhsMatchesStateEquations(tc)
p = motorParams();
in = make_input('sine_u', 'amp', 0.3, 'f', 2);
t = 0.07; x = [3.1; 0.4];
expected = [(p.mot.K*in.fun(t) - x(1))/p.mot.tau; x(1)];
tc.verifyEqual(motor_rhs(t, x, p, in), expected, 'RelTol', 1e-14);
end

function testNotAPositionServo(tc)
% Sustained command: w settles at K u0, theta ramps at that slope and never settles.
p = motorParams();
u0 = 0.2;
res = oscar_simulate(p, make_input('step_u', 'u0', u0, 't_s', 0), [0 2], struct('subsystem', 'motor'));
mid = find(res.t >= 1, 1);
tc.verifyGreaterThan(res.theta(end), res.theta(mid) + 0.9*p.mot.K*u0*1);
late = res.t >= 1.5;
slope = (res.theta(end) - res.theta(find(late, 1))) / (res.t(end) - res.t(find(late, 1)));
tc.verifyEqual(slope, p.mot.K*u0, 'RelTol', 1e-6);
end

% ---- FRF tools -----------------------------------------------------------------
function testFrfFromTimeseriesSynthetic(tc)
f = 3.7; w = 2*pi*f;
t = (0:1e-3:2)';
G = 2.5; phi = -1.1;                                   % rad
u = 0.4*sin(w*t);
y = 0.4*G*sin(w*t + phi) + 0.123;
[Gest, phiDeg, fit] = frf_from_timeseries(t, u, y, f);
tc.verifyEqual(Gest, G, 'RelTol', 1e-10);
tc.verifyEqual(phiDeg, rad2deg(phi), 'AbsTol', 1e-8);
tc.verifyEqual(fit.y_offset, 0.123, 'AbsTol', 1e-10);
tc.verifyLessThan(fit.y_rms_resid, 1e-10);
end

function testFrfTheoryMotorFormulas(tc)
p = motorParams();
K = p.mot.K; tau = p.mot.tau;
w = [0.1 1 1/tau 100 1000]';
Fo = frf_theory(p, w, 'Omega/U');
Ft = frf_theory(p, w, 'Theta/U');
tc.verifyEqual(Fo.mag, K./sqrt(1 + (w*tau).^2), 'RelTol', 1e-12);
tc.verifyEqual(Fo.phase_deg, -atand(w*tau), 'AbsTol', 1e-10);
tc.verifyEqual(Fo.phase_deg(3), -45, 'AbsTol', 1e-10);            % corner at 1/tau
tc.verifyEqual(Fo.mag(3), K/sqrt(2), 'RelTol', 1e-12);
tc.verifyEqual(Ft.mag, K./(w.*sqrt(1 + (w*tau).^2)), 'RelTol', 1e-12);
tc.verifyEqual(Ft.phase_deg, -90 - atand(w*tau), 'AbsTol', 1e-10);  % stays in (-180, -90]
tc.verifyEqual(Fo.H0, K);
tc.verifyEqual(Ft.H0, Inf);
tc.verifyNotEmpty(Fo.units);
tc.verifyFalse(strcmp(Fo.units, Ft.units));                         % different outputs, different units
tc.verifyError(@() frf_theory(p, w, 'X/U'), 'frf_theory:unknownIoType');
end

function testFrfBySimulationMatchesTheory(tc)
p = motorParams();
f = [0.5 1 1/(2*pi*p.mot.tau) 10 30];
for io = {'Omega/U', 'Theta/U'}
    S = frf_by_simulation(p, io{1}, f);
    T = frf_theory(p, 2*pi*f(:), io{1});
    tc.verifyEqual(S.mag, T.mag, 'RelTol', 1e-4, io{1});
    tc.verifyEqual(S.phase_deg, T.phase_deg, 'AbsTol', 0.05, io{1});
    tc.verifyEqual(S.units, T.units, io{1});
end
end
