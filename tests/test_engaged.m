function tests = test_engaged
%TEST_ENGAGED  S3.1 verify: engaged cart (required model) by ode45 against closed forms (CROSS-CHECK).
%   Required model:  m*xdd + c0*xd + (k0+kc)*x = kc*ym(t)   (no cable damping, p.caseC = false)
%   Input = ym(t) [m] (prescribed motor-side displacement), output = x [m].
%   - ym step: max |x_ode45 - x_closed| < 1e-6 * Y0, for the TA engaged cart and OSCAR 7 (assumed kc)
%   - steady state of the step = kc/(k0+kc) * Y0
%   - ym sine from rest: full closed form (transient + steady state) < 1e-6 * A
%   - ym sine steady-state amplitude and phase = |H(jw)|*A, angle H(jw), H = kc/(m s^2 + c0 s + k0 + kc)
%   - engaged_rhs is exactly the state equations; refuses a disengaged p
%   The closed forms below are written here, independently of models/ (handout §12).
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

% ---- closed forms (CROSS-CHECK, analytic) --------------------------------
function [wn, z, keff] = protoParams(p)
keff = p.k0 + p.kc;
wn = sqrt(keff/p.m);
z = p.c0/(2*sqrt(p.m*keff));
end

function x = closedStep(t, p, Y0, ts)
% Underdamped ym step of size Y0 at ts, cart at rest at x = 0 before it.
[wn, z, keff] = protoParams(p);
xss = p.kc/keff * Y0;
wd = wn*sqrt(1 - z^2);
tau = max(t - ts, 0);
x = xss*(1 - exp(-z*wn*tau).*(cos(wd*tau) + (z*wn/wd)*sin(wd*tau)));
end

function [x, G, phi] = closedSine(t, p, A, f)
% ym = A sin(w t) from rest at t = 0: steady state + the homogeneous part that cancels it at t = 0.
[wn, z, keff] = protoParams(p);
w = 2*pi*f;
H = p.kc/(keff - p.m*w^2 + 1i*p.c0*w);
G = abs(H);
phi = angle(H);
xp = A*G*sin(w*t + phi);
xh0 = -A*G*sin(phi);                       % x(0) = 0
xhd0 = -A*G*w*cos(phi);                    % xd(0) = 0
sig = z*wn;
wd = wn*sqrt(1 - z^2);
C1 = xh0;
C2 = (xhd0 + sig*C1)/wd;
x = xp + exp(-sig*t).*(C1*cos(wd*t) + C2*sin(wd*t));
end

% ---- tests ---------------------------------------------------------------
function testStepClosedFormTA(tc)
p = oscar_params('ta_engaged_required');
Y0 = 0.010; ts = 1;
res = oscar_simulate(p, make_input('step_ym', 'Y0', Y0, 't_s', ts), [0 20]);
tc.verifyLessThan(max(abs(res.x - closedStep(res.t, p, Y0, ts))), 1e-6*Y0);
end

function testStepClosedFormOscar7AssumedKc(tc)
p = oscar_params('oscar7_1200g_medium', 'engaged', true);   % kc ASSUMED = k0
Y0 = 0.010; ts = 0.5;
res = oscar_simulate(p, make_input('step_ym', 'Y0', Y0, 't_s', ts), [0 3]);
tc.verifyLessThan(max(abs(res.x - closedStep(res.t, p, Y0, ts))), 1e-6*Y0);
end

function testStepSteadyState(tc)
for name = {'ta_engaged_required', 'illustrative_appendixA'}
    p = oscar_params(name{1});
    Y0 = 0.010;
    res = oscar_simulate(p, make_input('step_ym', 'Y0', Y0, 't_s', 0.5), [0 60]);
    tc.verifyEqual(res.x(end), p.kc/(p.k0 + p.kc)*Y0, 'RelTol', 1e-6, name{1});
end
end

function testSineClosedFormFromRest(tc)
p = oscar_params('ta_engaged_required');
A = 0.010; f = 1;
res = oscar_simulate(p, make_input('sine_ym', 'A', A, 'f', f), [0 10]);
tc.verifyLessThan(max(abs(res.x - closedSine(res.t, p, A, f))), 1e-6*A);
end

function testSineSteadyStateAmplitudeAndPhase(tc)
% OSCAR 7 default (kc assumed = k0): zeta*wn ~ 4.6 1/s, so the transient is gone after 5 s.
p = oscar_params('oscar7_1200g_medium', 'engaged', true);
A = 0.010; f = 2; w = 2*pi*f;
res = oscar_simulate(p, make_input('sine_ym', 'A', A, 'f', f), [0 8]);
k = res.t >= 8 - 5/f;                                   % last 5 cycles
Phi = [sin(w*res.t(k)), cos(w*res.t(k)), ones(nnz(k), 1)];
c = Phi \ res.x(k);                                     % x = a sin + b cos + d
Gsim = hypot(c(1), c(2))/A;
phisim = atan2(c(2), c(1));
[~, G, phi] = closedSine(0, p, A, f);
tc.verifyEqual(Gsim, G, 'RelTol', 1e-6);
tc.verifyEqual(rad2deg(phisim), rad2deg(phi), 'AbsTol', 1e-4);
tc.verifyLessThan(abs(c(3)), 1e-6*A);                   % no offset
end

function testRhsMatchesStateEquations(tc)
p = oscar_params('ta_engaged_required');
in = make_input('step_ym', 'Y0', 0.010, 't_s', 0);
x = [0.002; -0.05];
dx = engaged_rhs(0.3, x, p, in);
expected = [x(2); (p.kc*0.010 - p.c0*x(2) - (p.k0 + p.kc)*x(1))/p.m];
tc.verifyEqual(dx, expected, 'RelTol', 1e-14);
end

function testNoCableDampingInRequiredModel(tc)
% cm must not act unless the Case C extension is switched on
p = oscar_params('ta_engaged_required');
p.cm = 5;                                    % caseC still false
in = make_input('sine_ym', 'A', 0.010, 'f', 1);
x = [0.001; 0.02];
dx = engaged_rhs(0.1, x, p, in);
expected = (p.kc*in.fun(0.1) - p.c0*x(2) - (p.k0 + p.kc)*x(1))/p.m;
tc.verifyEqual(dx(2), expected, 'RelTol', 1e-14);
end

function testRefusesDisengaged(tc)
p = oscar_params('ta_engaged_required');
p.engaged = false;
tc.verifyError(@() engaged_rhs(0, [0; 0], p, make_input('step_ym', 'Y0', 0.01, 't_s', 0)), ...
    'engaged_rhs:notEngaged');
end
