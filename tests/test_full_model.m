function tests = test_full_model
%TEST_FULL_MODEL  S5.5 full 5-state twin vs the 2-state cart, and S5.6 "changes the reading only".
%   S5.5  The full twin [x xd z zd vf] must reproduce the 2-state cart [x xd] (both call
%         cart_accel), engaged TA step and free OSCAR 7 release, to 1e-7 of max|x|. Both runs use
%         the same ode45 tolerances (1e-8 / 1e-10) and the same uniform deval output grid, so the
%         traces are compared sample by sample. The only difference is ode45 step control, which
%         in the 5-state run also watches the stiff sensor states (wa = 800 rad/s).
%   S5.5  va = sens.g * a_hat, a_hat = -wa^2 z, and vf obeys R C vfdot + vf = va.
%   S5.6  Handout §9: changing the accelerometer (wa) or the RC (R) changes the READING only.
%         The cart trace stays within 1e-6 of max|x| (NOT bit-identical: ode45 chooses steps from
%         the error of all 5 states, so the step sequence, and hence the cart's truncation error,
%         differs between runs) while a_hat / vf change visibly. A control: a cart parameter
%         (friction Fc) DOES move the cart, so the test can fail.
%   Sources: MODEL (TA engaged preset = TA SIMULATION parameters; OSCAR 7 preset = Lab 1 estimate).
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

% ---- helpers ---------------------------------------------------------------------
function [full, cart] = runBoth(p, in, tspan)
full = oscar_simulate(p, in, tspan, struct('subsystem', 'full'));
cart = oscar_simulate(p, in, tspan, struct('subsystem', 'cart'));
end

function r = relDiff(a, b, ref)
r = max(abs(a - b)) / max(abs(ref));
end

function [p, in, tspan] = engagedCase()
p = oscar_params('ta_engaged_required');
in = make_input('step_ym', 'Y0', 0.010, 't_s', 0.1);   % ym step 10 mm [m] at 0.1 s
tspan = [0 3];
end

function [p, in, tspan] = freeCase()
p = oscar_params('oscar7_1200g_medium');
in = make_input('free', 'x0', 0.020);                  % release from 20 mm [m]
tspan = [0 3];
end

% ---- S5.5 ------------------------------------------------------------------------
function testCartConsistencyEngaged(tc)
% Full twin cart states == 2-state engaged cart (input ym step 10 mm), 1e-7 of max|x|.
[p, in, tspan] = engagedCase();
[f, c] = runBoth(p, in, tspan);
ex = relDiff(f.x, c.x, c.x);
ev = relDiff(f.xd, c.xd, c.xd);
fprintf('  [S5.5 engaged] max|dx|/max|x| = %.3g, max|dxd|/max|xd| = %.3g\n', ex, ev);
tc.verifyLessThan(ex, 1e-7, 'x');
tc.verifyLessThan(ev, 1e-7, 'xd');
end

function testCartConsistencyFreeOscar7(tc)
% Same criterion for the free (disengaged) release on the OSCAR 7 preset, x0 = 20 mm.
[p, in, tspan] = freeCase();
[f, c] = runBoth(p, in, tspan);
ex = relDiff(f.x, c.x, c.x);
ev = relDiff(f.xd, c.xd, c.xd);
fprintf('  [S5.5 free OSCAR 7] max|dx|/max|x| = %.3g, max|dxd|/max|xd| = %.3g\n', ex, ev);
tc.verifyLessThan(ex, 1e-7, 'x');
tc.verifyLessThan(ev, 1e-7, 'xd');
end

function testVaIsGainTimesAhatThroughRC(tc)
% (a) a_hat = -wa^2 z and va = g * a_hat with g changed from 1 to 2.5 (so the relation is not
%     trivially identity); dist_amp = 0 by default. (b) vf follows R C vfdot + vf = va: checked
%     by re-integrating the RC exactly (piecewise-linear va on a 0.1 ms output grid, closed-form
%     update) from the sampled va and comparing with the ode45 vf; tolerance 1e-3 of max|vf|
%     covers the linear-interpolation error of va between grid samples.
[p, in, tspan] = freeCase();
p = oscar_params('oscar7_1200g_medium', 'sens.g', 2.5);
res = oscar_simulate(p, in, [0 1], struct('subsystem', 'full', 'dt', 1e-4));   % fine grid: the 800 rad/s ringing
tc.verifyEqual(res.ahat, -p.acc.wa^2 * res.z, 'AbsTol', 1e-9 * max(abs(res.ahat)), 'ahat = -wa^2 z');
tc.verifyEqual(res.va, p.sens.g * res.ahat, 'AbsTol', 1e-9 * max(abs(res.va)), 'va = g ahat');
tau = p.rc.R * p.rc.C;
h = res.t(2) - res.t(1);
e = exp(-h/tau);
vfRef = zeros(size(res.vf));                        % exact RC update for piecewise-linear va
for k = 1:numel(res.t)-1
    s = (res.va(k+1) - res.va(k)) / h;
    vfRef(k+1) = res.va(k+1) - tau*s + (vfRef(k) - res.va(k) + tau*s) * e;
end
resid = max(abs(vfRef - res.vf)) / max(abs(res.vf));
fprintf('  [S5.5 RC] max|vf_ref - vf| / max|vf| = %.3g (tau = %.3g s)\n', resid, tau);
tc.verifyLessThan(resid, 1e-3, 'RC relation');
end

% ---- S5.6 ------------------------------------------------------------------------
function testChangeAccelerometerChangesReadingOnly(tc)
% wa 800 -> 300 rad/s: cart unchanged (1e-6 max|x|; not bit-identical, see header), a_hat differs.
[p, in, tspan] = engagedCase();
a = oscar_simulate(p, in, tspan, struct('subsystem', 'full'));
p2 = oscar_params('ta_engaged_required', 'acc.wa', 300);
b = oscar_simulate(p2, in, tspan, struct('subsystem', 'full'));
ex = relDiff(a.x, b.x, a.x);
da = max(abs(a.ahat - b.ahat)) / max(abs(a.ahat));
fprintf('  [S5.6 wa] cart max|dx|/max|x| = %.3g, a_hat max diff/max|a_hat| = %.3g\n', ex, da);
tc.verifyLessThan(ex, 1e-6, 'cart x');
tc.verifyLessThan(relDiff(a.xd, b.xd, a.xd), 1e-6, 'cart xd');
tc.verifyGreaterThan(da, 0.01, 'a_hat must change visibly');
end

function testChangeRcChangesReadingOnly(tc)
% RC resistor x10 (tau 10 ms -> 100 ms): cart unchanged within 1e-6 max|x|, vf differs visibly.
[p, in, tspan] = engagedCase();
a = oscar_simulate(p, in, tspan, struct('subsystem', 'full'));
p2 = oscar_params('ta_engaged_required', 'rc.R', 10*p.rc.R);
b = oscar_simulate(p2, in, tspan, struct('subsystem', 'full'));
ex = relDiff(a.x, b.x, a.x);
dv = max(abs(a.vf - b.vf)) / max(abs(a.vf));
fprintf('  [S5.6 R] cart max|dx|/max|x| = %.3g, vf max diff/max|vf| = %.3g\n', ex, dv);
tc.verifyLessThan(ex, 1e-6, 'cart x');
tc.verifyGreaterThan(dv, 0.01, 'vf must change visibly');
end

function testControlFrictionChangesCart(tc)
% Control for S5.6: a cart parameter (Coulomb friction Fc 0 -> 0.05 N, coulomb_stick) DOES move
% the cart (> 1e-3 of max|x|). Friction ON only on the TA engaged cart (D9: OSCAR 7's c0 already
% holds friction). kc*Y0 = 0.4 N > Fc, so the cart moves.
[~, in, tspan] = engagedCase();
p0 = oscar_params('ta_engaged_required', 'fric.on', true, 'fric.model', 'coulomb_stick', 'fric.Fc', 0);
p1 = oscar_params('ta_engaged_required', 'fric.on', true, 'fric.model', 'coulomb_stick', 'fric.Fc', 0.05);
a = oscar_simulate(p0, in, tspan, struct('subsystem', 'full'));
b = oscar_simulate(p1, in, tspan, struct('subsystem', 'full'));
ex = relDiff(a.x, b.x, a.x);
fprintf('  [S5.6 control] friction Fc 0 -> 0.05 N: cart max|dx|/max|x| = %.3g\n', ex);
tc.verifyGreaterThan(ex, 1e-3);
end
