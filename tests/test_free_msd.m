function tests = test_free_msd
%TEST_FREE_MSD  S2.2 verify: free MSD by ode45 against closed forms (CROSS-CHECK), energy, round trip.
%   - under / critical (zeta exactly 1) / over: max |x_ode45 - x_closed| < 1e-6 * x0
%   - c0 = 0: energy 1/2 k x^2 + 1/2 m xd^2 constant to < 1e-6 relative
%   - round trip: simulate zeta = 0.1, pick peaks, log_decrement returns zeta within 1e-3 (S2.3)
%   The closed forms below are the independent time-domain verification (handout §12).
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

function [res, p, x0] = runFree(name, varargin)
p = oscar_params(name, varargin{:});
x0 = 0.030;
res = oscar_simulate(p, make_input('free', 'x0', x0), [0 2]);
end

function x = closedForm(t, p, x0)
% CROSS-CHECK (analytic): free response from x(0) = x0, xd(0) = 0.
wn = sqrt(p.k0/p.m);
z = p.c0/(2*sqrt(p.m*p.k0));
if abs(z - 1) < 1e-12
    x = x0*(1 + wn*t).*exp(-wn*t);
elseif z < 1
    wd = wn*sqrt(1 - z^2);
    x = exp(-z*wn*t).*(x0*cos(wd*t) + (z*wn*x0/wd)*sin(wd*t));
else
    s1 = -wn*(z - sqrt(z^2 - 1));
    s2 = -wn*(z + sqrt(z^2 - 1));
    x = (-s2*x0*exp(s1*t) + s1*x0*exp(s2*t)) / (s1 - s2);
end
end

function testUnderdampedClosedForm(tc)
[res, p, x0] = runFree('demo_underdamped');
tc.verifyLessThan(max(abs(res.x - closedForm(res.t, p, x0))), 1e-6*x0);
end

function testCriticalClosedForm(tc)
[res, p, x0] = runFree('demo_critical');
tc.verifyEqual(p.c0/(2*sqrt(p.m*p.k0)), 1, 'AbsTol', 1e-14);
tc.verifyLessThan(max(abs(res.x - closedForm(res.t, p, x0))), 1e-6*x0);
end

function testOverdampedClosedForm(tc)
[res, p, x0] = runFree('demo_overdamped');
tc.verifyLessThan(max(abs(res.x - closedForm(res.t, p, x0))), 1e-6*x0);
end

function testEnergyConservedWithoutDamping(tc)
[res, p] = runFree('demo_underdamped', 'c0', 0);
E = 0.5*p.k0*res.x.^2 + 0.5*p.m*res.xd.^2;
tc.verifyLessThan(max(abs(E - E(1)))/E(1), 1e-6);
end

function testRoundTripLogDecrement(tc)
% simulate zeta = 0.1, pick peaks, log_decrement must return zeta within 1e-3 (S2.2/S2.3)
p0 = oscar_params('demo_underdamped');
p = oscar_params('demo_underdamped', 'c0', 2*0.1*sqrt(p0.m*p0.k0));
res = oscar_simulate(p, make_input('free', 'x0', 0.03), [0 2]);
[tp, xp] = find_peaks_simple(res.t, res.x);
tc.verifyGreaterThanOrEqual(numel(tp), 3);
id = log_decrement(tp, xp, p.m);
tc.verifyTrue(id.valid);
tc.verifyEqual(id.zeta, 0.1, 'AbsTol', 1e-3);
tc.verifyEqual(id.wn, sqrt(p.k0/p.m), 'RelTol', 1e-3);
end

function testRhsMatchesStateEquations(tc)
% free_msd_rhs is exactly xd1 = x2, xd2 = -(c0 x2 + k0 x1)/m
p = oscar_params('demo_underdamped');
x = [0.01; -0.2];
dx = free_msd_rhs(0, x, p);
tc.verifyEqual(dx, [x(2); -(p.c0*x(2) + p.k0*x(1))/p.m], 'RelTol', 1e-14);
end
