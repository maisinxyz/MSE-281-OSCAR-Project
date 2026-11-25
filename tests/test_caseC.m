function tests = test_caseC
%TEST_CASEC  S3.2 verify [EXT]: Lab 2 Case C, cable damping cm added to the coupling.
%   m xdd + (c0+cm) xd + (k0+km) x = km ym + cm dym      (km = p.kc, p.caseC = true)
%   Input = ym(t) [m] (prescribed motor-side displacement), output = x [m].
%   - ideal ym step: ode45 (with the xd(0+) = cm*Y0/m jump applied by oscar_simulate
%     at the step, Lab 2 manual §6.2) vs closed form, max error < 1e-6 * Y0
%   - the first peak differs from the zero-free 2nd-order prediction with the same
%     zeta1, wn1 (the numerator zero km + cm s), so PO-based identification is not exact
%   - sine steady state vs H = (km + j cm w) / (k1 - m w^2 + j c1 w)
%   - with cm = 0, Case C reduces exactly to the required model
%   Closed forms are CROSS-CHECKs (analytic), written here independently of oscar_simulate.
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

% ---- helpers ---------------------------------------------------------------
function [k1, c1, wn, z] = caseCcoeffs(p)
k1 = p.k0 + p.kc;
c1 = p.c0 + p.cm;
wn = sqrt(k1/p.m);
z = c1/(2*sqrt(p.m*k1));
end

function x = stepClosedForm(t, p, Y0, ts)
% CROSS-CHECK (analytic), underdamped only: for tau = t - ts > 0,
% m xdd + c1 xd + k1 x = km Y0 with x(0+) = 0, xd(0+) = v0 = cm Y0 / m.
[k1, ~, wn, z] = caseCcoeffs(p);
xss = p.kc/k1 * Y0;
v0 = p.cm*Y0/p.m;
wd = wn*sqrt(1 - z^2);
tau = max(t - ts, 0);
A = -xss;
B = (v0 + z*wn*A)/wd;
x = xss + exp(-z*wn*tau).*(A*cos(wd*tau) + B*sin(wd*tau));
x(t < ts) = 0;
end

function [G, phi] = sineFit(t, u, y, f)
w = 2*pi*f;
A = [sin(w*t), cos(w*t), ones(size(t))];
cu = A \ u;
cy = A \ y;
U = cu(1) + 1i*cu(2);
Y = cy(1) + 1i*cy(2);
G = abs(Y)/abs(U);
phi = angle(Y/U);
end

% ---- tests -----------------------------------------------------------------
function testPresetIsTA(tc)
p = oscar_params('ta_caseC');
tc.verifyTrue(p.caseC);
[k1, c1, wn, z] = caseCcoeffs(p);
tc.verifyEqual([k1 c1], [80 2.0], 'AbsTol', 1e-12);
tc.verifyEqual(wn, 8.944, 'AbsTol', 1e-3);
tc.verifyEqual(z, 0.1118, 'AbsTol', 1e-4);
end

function testStepClosedForm(tc)
p = oscar_params('ta_caseC');
Y0 = 0.010;
ts = 1;
res = oscar_simulate(p, make_input('step_ym', 'Y0', Y0, 't_s', ts), [0 8]);
tc.verifyLessThan(max(abs(res.x - stepClosedForm(res.t, p, Y0, ts))), 1e-6*Y0);
i1 = find(res.t >= ts, 1);
tc.verifyEqual(res.xd(i1), p.cm*Y0/p.m, 'RelTol', 1e-9);       % the velocity jump
tc.verifyEqual(res.x(end), p.kc/(p.k0 + p.kc)*Y0, 'RelTol', 1e-3);
end

function testFirstPeakDiffersFromZeroFreePrediction(tc)
% Same zeta1, wn1 without the zero would give PO = 100 exp(-zeta pi / sqrt(1 - zeta^2)).
p = oscar_params('ta_caseC');
Y0 = 0.010;
res = oscar_simulate(p, make_input('step_ym', 'Y0', Y0, 't_s', 0), [0 3]);
[~, xp] = find_peaks_simple(res.t, res.x);
xss = p.kc/(p.k0 + p.kc)*Y0;
PO_sim = 100*(xp(1) - xss)/xss;
[~, ~, ~, z] = caseCcoeffs(p);
PO_zero_free = 100*exp(-z*pi/sqrt(1 - z^2));
tc.verifyGreaterThan(PO_sim - PO_zero_free, 1);                 % percentage points
% and the zeta you would back out from PO_sim is too low
zPO = -log(PO_sim/100)/sqrt(pi^2 + log(PO_sim/100)^2);
tc.verifyLessThan(zPO, z - 0.01);
end

function testSineSteadyStateMatchesH(tc)
p = oscar_params('ta_caseC');
[k1, c1] = caseCcoeffs(p);
for f = [0.5, 1.4, 3]
    res = oscar_simulate(p, make_input('sine_ym', 'A', 0.010, 'f', f), [0 40]);
    keep = res.t >= res.t(end) - 5/f;
    [G, phi] = sineFit(res.t(keep), res.ym(keep), res.x(keep), f);
    w = 2*pi*f;
    H = (p.kc + 1i*p.cm*w) / (k1 - p.m*w^2 + 1i*c1*w);
    msg = sprintf('f = %.3g Hz', f);
    tc.verifyEqual(G, abs(H), 'RelTol', 1e-4, msg);
    tc.verifyEqual(phi, angle(H), 'AbsTol', 1e-4, msg);
end
end

function testCmZeroReducesToRequired(tc)
in = make_input('step_ym', 'Y0', 0.010, 't_s', 0.5);
rC = oscar_simulate(oscar_params('ta_caseC', 'cm', 0), in, [0 3]);
rR = oscar_simulate(oscar_params('ta_engaged_required'), in, [0 3]);
tc.verifyLessThan(max(abs(rC.x - rR.x)), 1e-12);
end
