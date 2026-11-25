function tests = test_friction
%TEST_FRICTION  S5.1 verify: friction models, above all the 'coulomb_stick' stick/slip loop.
%   Reproduces the Week 3 friction lecture (docs/Friction.pdf, slides 7-8) and checks it
%   against closed forms written here, independent of models/ (handout §12, CROSS-CHECK):
%   - lecture example (m 1, k 50, c 0, Fc 0.5, x0 0.25 m): positive peaks drop by exactly
%     4*Fc/k = 0.04 m per cycle (< 1e-6), half-cycle period pi/sqrt(k/m), the cart sticks
%     with a non-zero rest position inside |x| <= Fc/k and stays there
%   - the whole trajectory equals the piecewise closed form x = s_eq + (x_start - s_eq) cos(wn t),
%     s_eq = -s*Fc/k, half cycle by half cycle (< 1e-6 m)
%   - the event loop's bookkeeping: 11 reversals then 1 stick for the lecture example
%   - mixed viscous + Coulomb (slide 8, c = 0.5): decays and ends stuck inside +-Fc/k
%   - forced engaged cart (TA preset) with a ym step: ends stuck inside x_ss +- Fc/(k0+kc);
%     a cart at rest with |applied spring force| <= Fc never moves; with a sine ym it breaks
%     away exactly when |kc*ym| reaches Fc
%   - coulomb_tanh runs and is close to coulomb_stick over the first cycle (creeps, no stick claim)
%   - eqviscous decay is exponential (constant successive-peak ratio, equal to the closed form)
%   - Fc = 0 with friction ON equals friction OFF (every model)
%   Sign convention: docs/Friction.pdf slide 4 (velocity positive: m xdd + k x = -Fc).
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

% ---- helpers --------------------------------------------------------------
function p = lectureParams(c, model)
% Lecture example cart: m 1 kg, k 50 N/m, Fc 0.5 N, disengaged, friction ON.
p = oscar_params('ta_partA_c4', 'm', 1, 'k0', 50, 'c0', c, 'fric.on', true, 'fric.Fc', 0.5);
p.fric.model = model;                 % oscar_params has no units entry for fric.model: set directly
end

function [tp, xp] = freePeaks(res)
% Turning points of the sampled trajectory: velocity sign changes, refined by a parabola
% through the three samples around each (the stuck tail has xd == 0 exactly and is skipped).
v = res.xd;
k = find(v(1:end-1) .* v(2:end) < 0);
tp = zeros(numel(k), 1);
xp = zeros(numel(k), 1);
for i = 1:numel(k)
    j = k(i);
    jj = j + (abs(v(j+1)) < abs(v(j)));              % the sample nearer the turning point
    jj = min(max(jj, 2), numel(res.t) - 1);
    tt = res.t(jj-1:jj+1);
    xx = res.x(jj-1:jj+1);
    c = polyfit(tt - tt(2), xx, 2);
    tp(i) = tt(2) - c(2) / (2*c(1));
    xp(i) = polyval(c, tp(i) - tt(2));
end
end

function x = closedCoulomb(t, x0, k, Fc)
% Free Coulomb response (c = 0, m = 1 absorbed in wn): piecewise half cycles with constant sign s,
% x = s_eq + (x_start - s_eq) cos(wn tau), s_eq = -s*Fc/k, wn = sqrt(k/m); sticks once |x_start| <= Fc/k.
% Written independently of models/ (CROSS-CHECK, analytic). m = 1 here (the lecture example).
wn = sqrt(k / 1);
T2 = pi / wn;
x = zeros(size(t));
xs = x0;
ts = 0;
while true
    if abs(xs) <= Fc/k * (1 + 1e-9)
        x(t >= ts) = xs;                 % stuck for good
        return
    end
    s = -sign(xs);                       % moves toward zero: s = sign of velocity
    seq = -s * Fc / k;
    idx = t >= ts & t < ts + T2;
    x(idx) = seq + (xs - seq) * cos(wn * (t(idx) - ts));
    xs = 2*seq - xs;                     % end of the half cycle
    ts = ts + T2;
    if ts > t(end)
        return
    end
end
end

% ---- lecture example (slide 7) --------------------------------------------
function testLectureExamplePeakDropAndPeriod(tc)
p = lectureParams(0, 'coulomb_stick');
res = oscar_simulate(p, make_input('free', 'x0', 0.25), [0 8], struct('dt', 1e-4));
[tp, xp] = freePeaks(res);
pos = xp(xp > 0);                                    % positive peaks, one per cycle
drops = -diff(pos);
tc.verifyGreaterThan(numel(drops), 3);
tc.verifyEqual(drops, 4*0.5/50 * ones(size(drops)), 'AbsTol', 1e-6);   % 4 Fc/k = 0.04 m per cycle
half = diff(tp);
tc.verifyEqual(half, pi/sqrt(50) * ones(size(half)), 'AbsTol', 1e-5);  % half-cycle period pi/wn
end

function testLectureExampleSticksOffCentre(tc)
p = lectureParams(0, 'coulomb_stick');
res = oscar_simulate(p, make_input('free', 'x0', 0.25), [0 8], struct('dt', 1e-3));
band = 0.5/50;
tc.verifyLessThanOrEqual(abs(res.x(end)), band*(1 + 1e-6));   % inside |x| <= Fc/k
tc.verifyGreaterThan(abs(res.x(end)), 0.5*band);              % non-zero final rest position
tstick = 13 * pi/sqrt(50);                                    % well after the 12th half cycle
late = res.t > tstick;
tc.verifyEqual(res.xd(late), zeros(nnz(late), 1), 'AbsTol', 1e-12);
tc.verifyEqual(res.x(late), res.x(end) * ones(nnz(late), 1), 'AbsTol', 1e-12);
tc.verifyEqual(res.xdd(late), zeros(nnz(late), 1), 'AbsTol', 1e-12);
end

function testLectureEventBookkeeping(tc)
p = lectureParams(0, 'coulomb_stick');
res = oscar_simulate(p, make_input('free', 'x0', 0.25), [0 8]);
% 0.25 - n*0.02 reaches 0.01 = Fc/k after 12 half cycles: 11 reversals, then 1 stick
tc.verifyEqual(res.stick.n_reverse, 11);
tc.verifyEqual(res.stick.n_stick, 1);
tc.verifyEqual(res.stick.t_stick(1), 12*pi/sqrt(50), 'AbsTol', 1e-6);
end

function testLectureOffBoundaryRestPosition(tc)
% x0 = 0.235: half-cycle stops at 0.235 - 0.02 n; 0.015 > Fc/k reverses, then -0.005 sticks.
p = lectureParams(0, 'coulomb_stick');
res = oscar_simulate(p, make_input('free', 'x0', 0.235), [0 8]);
tc.verifyEqual(res.x(end), -0.005, 'AbsTol', 1e-7);
tc.verifyEqual(res.stick.n_stick, 1);
tc.verifyEqual(res.stick.n_reverse, 11);
end

function testClosedFormHalfCycles(tc)
for x0 = [0.25 0.235]
    p = lectureParams(0, 'coulomb_stick');
    res = oscar_simulate(p, make_input('free', 'x0', x0), [0 8]);
    xc = closedCoulomb(res.t, x0, 50, 0.5);
    tc.verifyLessThan(max(abs(res.x - xc)), 1e-6);
end
end

% ---- mixed viscous + Coulomb (slide 8) --------------------------------------
function testMixedViscousCoulombDecaysAndSticks(tc)
p = lectureParams(0.5, 'coulomb_stick');
res = oscar_simulate(p, make_input('free', 'x0', 0.25), [0 30]);
[~, xp] = freePeaks(res);
tc.verifyGreaterThan(numel(xp), 4);
tc.verifyTrue(all(diff(abs(xp)) < 0));                         % peaks shrink every half cycle
tc.verifyLessThanOrEqual(abs(res.x(end)), 0.5/50 * (1 + 1e-6));
tc.verifyEqual(res.xd(end), 0);
late = res.t > res.t(end) - 2;
tc.verifyEqual(res.x(late), res.x(end) * ones(nnz(late), 1), 'AbsTol', 1e-12);
tc.verifyEqual(res.stick.n_stick, 1);
% mixed decay is faster than Coulomb alone: first-cycle drop exceeds 0.04 m
pos = xp(xp > 0);
tc.verifyGreaterThan(0.25 - pos(1), 0.04);
end

% ---- forced engaged cart ----------------------------------------------------
function testForcedStepEndsStuckInsideBand(tc)
p = oscar_params('ta_engaged_required', 'fric.on', true, 'fric.Fc', 0.5);
p.fric.model = 'coulomb_stick';
Y0 = 0.1;
res = oscar_simulate(p, make_input('step_ym', 'Y0', Y0, 't_s', 1), [0 30]);
xss = p.kc/(p.k0 + p.kc) * Y0;
band = 0.5/(p.k0 + p.kc);
tc.verifyLessThanOrEqual(abs(res.x(end) - xss), band*(1 + 1e-6));
tc.verifyEqual(res.xd(end), 0);
late = res.t > 25;
tc.verifyEqual(res.x(late), res.x(end) * ones(nnz(late), 1), 'AbsTol', 1e-12);
tc.verifyGreaterThan(res.x(end), 0);                           % moved toward the step
tc.verifyEqual(res.x(res.t < 1), zeros(nnz(res.t < 1), 1));    % rest before the step
tc.verifyEqual(res.stick.n_stick, 1);
end

function testSubThresholdStepNeverMoves(tc)
p = oscar_params('ta_engaged_required', 'fric.on', true, 'fric.Fc', 0.5);
p.fric.model = 'coulomb_stick';
Y0 = 0.010;                                                    % kc*Y0 = 0.4 N < Fc
res = oscar_simulate(p, make_input('step_ym', 'Y0', Y0, 't_s', 1), [0 10]);
tc.verifyEqual(res.x, zeros(size(res.x)));
tc.verifyEqual(res.xd, zeros(size(res.x)));
tc.verifyEqual(res.xdd, zeros(size(res.x)));
tc.verifyEqual(res.stick.n_reverse, 0);
end

function testSineBreakawayWhenForceReachesFc(tc)
p = oscar_params('ta_engaged_required', 'fric.on', true, 'fric.Fc', 0.5);
p.fric.model = 'coulomb_stick';
A = 0.02; f = 0.25;                                            % kc*A = 0.8 N > Fc
res = oscar_simulate(p, make_input('sine_ym', 'A', A, 'f', f), [0 3]);
tb = asin(0.5/(p.kc*A)) / (2*pi*f);                            % |kc ym| = Fc
before = res.t < tb - 1e-3;
tc.verifyEqual(res.x(before), zeros(nnz(before), 1));          % held still until breakaway
moved = find(abs(res.x) > 1e-9, 1);
tc.verifyTrue(~isempty(moved));
tc.verifyGreaterThan(res.t(moved), tb);
tc.verifyLessThan(res.t(moved), tb + 5e-3);
tc.verifyGreaterThan(res.x(res.t == 1.5), 0);                  % it is following the drive afterwards
end

% ---- smooth Coulomb ---------------------------------------------------------
function testTanhRunsAndMatchesStickFirstCycle(tc)
ps = lectureParams(0, 'coulomb_stick');
pt = lectureParams(0, 'coulomb_tanh');
in = make_input('free', 'x0', 0.25);
rs = oscar_simulate(ps, in, [0 1]);
rt = oscar_simulate(pt, in, [0 1]);
tc.verifyTrue(all(isfinite(rt.x)));
tc.verifyLessThan(max(abs(rt.x - rs.x)), 5e-3);                % loose: smoothing near v = 0
[~, xps] = min(rs.x); [~, xpt] = min(rt.x);
tc.verifyEqual(rt.x(xpt), rs.x(xps), 'AbsTol', 2e-3);           % first (negative) peak, -0.23 m
% no stick claim: the tanh model does not report stick events
tc.verifyTrue(isempty(rt.stick));
end

% ---- equivalent viscous -----------------------------------------------------
function testEqViscousDecayIsExponential(tc)
p = lectureParams(0, 'eqviscous');
res = oscar_simulate(p, make_input('free', 'x0', 0.25), [0 12], struct('dt', 1e-4));
[~, xp] = freePeaks(res);
ap = abs(xp);
r = ap(2:end) ./ ap(1:end-1);
tc.verifyGreaterThan(numel(r), 5);
tc.verifyLessThan(max(abs(r - mean(r))), 1e-3);                % constant successive ratio
% closed form: half-cycle ratio exp(-pi*zeta/sqrt(1-zeta^2)), zeta = c_eq/(2 sqrt(m k))
zeta = res.c_eq / (2*sqrt(50));
tc.verifyEqual(mean(r), exp(-pi*zeta/sqrt(1 - zeta^2)), 'AbsTol', 1e-5);
tc.verifyEqual(res.c_eq, 4*0.5/(pi*sqrt(50)*0.25), 'RelTol', 1e-12);   % c_eq = 4 Fc/(pi wn X0)
end

% ---- Fc = 0 equals friction off ---------------------------------------------
function testZeroFcEqualsFrictionOff(tc)
models = {'eqviscous', 'coulomb_stick', 'coulomb_tanh'};
in = make_input('free', 'x0', 0.25);
poff = oscar_params('ta_partA_c4', 'm', 1, 'k0', 50, 'c0', 0.5);
roff = oscar_simulate(poff, in, [0 3]);
for i = 1:numel(models)
    p = oscar_params('ta_partA_c4', 'm', 1, 'k0', 50, 'c0', 0.5, 'fric.on', true, 'fric.Fc', 0);
    p.fric.model = models{i};
    r = oscar_simulate(p, in, [0 3]);
    tc.verifyLessThan(max(abs(r.x - roff.x)), 1e-9);
    tc.verifyLessThan(max(abs(r.xd - roff.xd)), 1e-9);
end
% and for the forced engaged cart
pe = oscar_params('ta_engaged_required');
pf = oscar_params('ta_engaged_required', 'fric.on', true, 'fric.Fc', 0);
pf.fric.model = 'coulomb_stick';
ine = make_input('step_ym', 'Y0', 0.01, 't_s', 1);
tc.verifyLessThan(max(abs(oscar_simulate(pf, ine, [0 5]).x - oscar_simulate(pe, ine, [0 5]).x)), 1e-9);
end

% ---- friction_force / events units -------------------------------------------
function testFrictionForceSignConvention(tc)
p = lectureParams(0, 'coulomb_stick');
tc.verifyEqual(friction_force(1, p, +1), 0.5);
tc.verifyEqual(friction_force(-1, p, -1), -0.5);
tc.verifyError(@() friction_force(1, p, []), 'friction_force:noSign');
end

function testFrictionEventsSlipAndStick(tc)
p = lectureParams(0, 'coulomb_stick');
in = make_input('free', 'x0', 0.25);
in.fric_mode = 'slip';
in.fric_sgn = -1;
[val, term, dir] = friction_events(0, [0.25; -2], p, in);
tc.verifyEqual(val, 2);                    % sgn*xd: positive while moving with the sign
tc.verifyEqual(term, 1);
tc.verifyEqual(dir, -1);
in.fric_mode = 'stick';
[val, term, dir, Fnet] = friction_events(0, [0.25; 0], p, in);
tc.verifyEqual(Fnet, -50*0.25, 'AbsTol', 1e-12);            % -k x at rest
tc.verifyEqual(val, 12.5 - 0.5, 'AbsTol', 1e-12);           % |Fnet| - Fc > 0: would slip
tc.verifyEqual(term, 1);
tc.verifyEqual(dir, 1);
end
