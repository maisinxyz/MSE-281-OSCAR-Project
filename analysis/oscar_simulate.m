function res = oscar_simulate(p, in, tspan, opts)
%OSCAR_SIMULATE  The single entry point: pick the RHS, integrate with ode45, return results.
%   res = oscar_simulate(p, in, tspan)
%   res = oscar_simulate(p, in, tspan, opts)
%
%   Inputs:
%     p      params struct (oscar_params)
%     in     input struct (make_input)
%     tspan  [t0 tf] [s]
%     opts   struct, all fields optional:
%              subsystem  'cart' (default) | 'full' | 'motor' | 'accel_only' | 'rc_only'
%              RelTol 1e-8, AbsTol 1e-10      ode45 tolerances
%              dt 1e-3 [s]                    uniform output grid step
%              MaxStep []                     ode45 MaxStep (sine inputs force <= 1/(20 f))
%              x0 []                          override the initial state vector
%
%   Subsystems, states and right-hand sides:
%     cart        [x; xd]                  free_msd_rhs | engaged_rhs | force_msd_rhs (by p.engaged, in.signal)
%     full        [x; xd; z; zd; vf]       full_rhs (cart + accelerometer + RC)
%     motor       [w; theta]               motor_rhs, input u
%     accel_only  [z; zd]                  accel_rhs, input prescribed xdd(t)
%     rc_only     vf                       rc_rhs, input prescribed va(t)
%
%   Numerical method (IMPLEMENTATION_PLAN §4.7):
%     - ode45 only. Integration is SPLIT at every in.t_breaks (step onsets); each
%       segment restarts from the last state. Inside a segment the input is evaluated
%       with t clamped just inside the segment, so a step is never seen from the wrong side.
%     - Case C ideal ym step (p.caseC, cm ~= 0): at the restart xd(0+) = xd(0-) + cm*dY/m
%       (Lab 2 manual §6.2), dY = in.break_jumps.
%     - Sine inputs: MaxStep <= 1/(20 f).
%     - eqviscous friction: wref, Xref resolved here when NaN (free: wn, |x0|;
%       step: wn, |x_ss|; sine: forcing w, |H(jw)|*A of the friction-free model).
%     - Output resampled with deval on a uniform grid (step opts.dt).
%     - 'coulomb_stick' (S5.1) runs the stick/slip event loop inside every segment: ode45 with
%       constant friction sign s and odeset('Events', friction_events), which stops at xd = 0.
%       There the net non-friction force Fnet (spring + coupling + applied, at rest) decides:
%       |Fnet| <= Fc*(1+1e-6)  -> STICK: x held, xd = 0 (ode45 on the stuck RHS, xdd = 0) until
%                                 an event on |Fnet| - Fc rises through zero (breakaway), or the
%                                 segment ends (a step input never breaks away again);
%       |Fnet| >  Fc           -> REVERSE: sign = sign(Fnet), ode45 restarts from xd = 0.
%       Pieces are stitched per segment, then resampled with deval onto the uniform grid
%       (stuck pieces give constant x, xd = 0, xdd = 0). res.stick counts the events.
%       Fc = 0 skips the loop (it is the friction-free model). MaxStep for sine inputs still applies.
%
%   Output res: t, X, x, xd, xdd, ahat, va, vf, w, theta, z, zd, input, input_name, ym,
%     nsteps (ode45 steps, all segments), segments (edges), c_eq, p (resolved), in, label,
%     solver = 'ode45', opts, subsystem, states, stick. Fields not produced by a subsystem are [].
%     stick = [] unless 'coulomb_stick' ran; then a struct with n_stick (slip -> stick),
%     n_reverse, n_breakaway (stick -> slip) and the event times t_stick, t_reverse, t_breakaway [s].

if nargin < 4 || isempty(opts)
    opts = struct();
end
opts = fill_opts(opts);
t0 = tspan(1);
tf = tspan(2);
if ~(tf > t0)
    error('oscar_simulate:badTspan', 'tspan must be [t0 tf] with tf > t0.');
end
sig = in.signal;

% ---- choose RHS and initial state ---------------------------------------
switch opts.subsystem
    case 'cart'
        rhs = cart_rhs(p, sig);
        X0 = in.x0;
        states = {'x', 'xd'};
    case 'full'
        cart_rhs(p, sig);                     % same input validation as the cart
        rhs = @full_rhs;
        X0 = [in.x0; 0; 0; 0];
        states = {'x', 'xd', 'z', 'zd', 'vf'};
    case 'motor'
        need(sig, 'u', 'motor');
        rhs = @motor_rhs;
        X0 = [0; 0];
        states = {'w', 'theta'};
    case 'accel_only'
        need(sig, 'xdd', 'accel_only');
        rhs = @(t, z, p, in) accel_rhs(z, in.fun(t), p);
        X0 = [0; 0];
        states = {'z', 'zd'};
    case 'rc_only'
        need(sig, 'va', 'rc_only');
        rhs = @(t, v, p, in) rc_rhs(v, in.fun(t), p);
        X0 = 0;
        states = {'vf'};
    otherwise
        error('oscar_simulate:unknownSubsystem', 'Unknown subsystem "%s".', opts.subsystem);
end
if ~isempty(opts.x0)
    X0 = opts.x0(:);
end
isCart = any(strcmp(opts.subsystem, {'cart', 'full'}));

% ---- friction set-up ----------------------------------------------------
c_eq = 0;
if isCart && p.fric.on
    switch p.fric.model
        case 'eqviscous'
            p = resolve_eqviscous(p, in);
            [~, c_eq] = friction_force(0, p, []);
        case 'coulomb_stick'
            c_eq = NaN;                       % piecewise constant force, no equivalent viscous
        case 'coulomb_tanh'
            c_eq = NaN;
    end
end

useStick = isCart && p.fric.on && strcmp(p.fric.model, 'coulomb_stick') && p.fric.Fc > 0;
if useStick
    if strcmp(opts.subsystem, 'cart')         % same equations as free/engaged/force_msd_rhs, but the
        rhs = @(t, x, p, in) [x(2); cart_accel(t, x(1), x(2), p, in)];   % input struct carries fric_sgn
    end
end
stickInfo = [];

% ---- ode45 options ------------------------------------------------------
maxStep = opts.MaxStep;
if isfinite(in.f) && in.f > 0
    maxStep = min([maxStep, 1/(20*in.f)]);
end
odeopts = odeset('RelTol', opts.RelTol, 'AbsTol', opts.AbsTol);
if ~isempty(maxStep)
    odeopts = odeset(odeopts, 'MaxStep', maxStep);
end
opts.MaxStep = maxStep;

% ---- output grid and segments -------------------------------------------
t = (t0:opts.dt:tf)';
if tf - t(end) > 1e-9*opts.dt
    t(end+1) = tf;
end
brk = in.t_breaks(:)';
jmp = in.break_jumps(:)';
inside = brk > t0 & brk < tf;
edges = [t0, brk(inside), tf];
startJump = sum(jmp(brk == t0));            % step exactly at t0
segJump = [startJump, jmp(inside)];         % jump applied at the start of each segment

X = zeros(numel(t), numel(X0));
nsteps = 0;
xdd = [];
inputGrid = zeros(numel(t), 1);
Xs = X0;
for s = 1:numel(edges) - 1
    ta = edges(s);
    tb = edges(s+1);
    segIn = clamp_input(in, ta, tb);
    if isCart && p.engaged && p.caseC && strcmp(sig, 'ym') && segJump(s) ~= 0
        Xs(2) = Xs(2) + p.cm * segJump(s) / p.m;          % Case C velocity jump
    end
    if useStick
        [parts, Xs, ns, stickInfo] = stick_slip_segment(rhs, p, segIn, ta, tb, Xs, odeopts, stickInfo);
        nsteps = nsteps + ns;
    else
        sol = ode45(@(tt, xx) rhs(tt, xx, p, segIn), [ta tb], Xs, odeopts);
        nsteps = nsteps + sol.stats.nsteps;
        parts = struct('sol', sol, 'ta', ta, 'tb', tb, 'in', segIn);
        Xs = sol.y(:, end);
    end
    for j = 1:numel(parts)                     % one piece, or the stick/slip pieces of this segment
        if s == numel(edges) - 1 && j == numel(parts)
            idx = t >= parts(j).ta;
        else
            idx = t >= parts(j).ta & t < parts(j).tb;
        end
        if any(idx)
            X(idx, :) = deval(parts(j).sol, t(idx))';
            inputGrid(idx) = parts(j).in.fun(t(idx));
            if isCart
                xdd(idx, 1) = cart_accel(t(idx), X(idx, 1), X(idx, 2), p, parts(j).in); %#ok<AGROW>
            end
        end
    end
end

% ---- results -------------------------------------------------------------
res = struct('t', t, 'X', X, 'x', [], 'xd', [], 'xdd', [], 'ahat', [], 'va', [], 'vf', [], ...
    'w', [], 'theta', [], 'z', [], 'zd', [], 'input', inputGrid, 'input_name', sig, 'ym', [], ...
    'nsteps', nsteps, 'segments', edges, 'c_eq', c_eq, 'p', p, 'in', in, 'label', p.label, ...
    'solver', 'ode45', 'opts', opts, 'subsystem', opts.subsystem, 'states', {states}, ...
    'stick', stickInfo);
if strcmp(sig, 'ym')
    res.ym = inputGrid;
end
switch opts.subsystem
    case 'cart'
        res.x = X(:, 1); res.xd = X(:, 2); res.xdd = xdd;
    case 'full'
        res.x = X(:, 1); res.xd = X(:, 2); res.xdd = xdd;
        res.z = X(:, 3); res.zd = X(:, 4); res.vf = X(:, 5);
        res.ahat = -p.acc.wa^2 * res.z;
        res.va = p.sens.g * res.ahat + p.sens.dist_amp * sin(2*pi*p.sens.dist_f*t);
    case 'motor'
        res.w = X(:, 1); res.theta = X(:, 2);
    case 'accel_only'
        res.z = X(:, 1); res.zd = X(:, 2); res.xdd = inputGrid;
        res.ahat = -p.acc.wa^2 * res.z;
    case 'rc_only'
        res.vf = X(:, 1); res.va = inputGrid;
end
end

% =========================================================================
function opts = fill_opts(opts)
d = struct('subsystem', 'cart', 'RelTol', 1e-8, 'AbsTol', 1e-10, 'dt', 1e-3, 'MaxStep', [], 'x0', []);
f = fieldnames(d);
for i = 1:numel(f)
    if ~isfield(opts, f{i})
        opts.(f{i}) = d.(f{i});
    end
end
end

function [parts, Xs, nsteps, info] = stick_slip_segment(rhs, p, segIn, ta, tb, Xs, odeopts, info)
% coulomb_stick: integrate [ta, tb] as a chain of pieces with constant friction state (S5.1).
%   Piece kinds (segF.fric_mode): 'slip' with fric_sgn = +-1, or 'stick' with fric_sgn = 0.
%   Each piece is one ode45 call that ends at tb or at a friction_events terminal event.
%   parts(j): sol (ode45 solution), ta/tb (piece time span), in (segment input incl. fric_sgn).
Fc = p.fric.Fc;
tolStick = 1e-6;                              % stick if |Fnet| <= Fc*(1 + tolStick) (boundary cases)
maxPieces = 1e5;
if isempty(info)
    info = struct('n_stick', 0, 'n_reverse', 0, 'n_breakaway', 0, ...
        't_stick', zeros(1, 0), 't_reverse', zeros(1, 0), 't_breakaway', zeros(1, 0));
end
parts = struct('sol', {}, 'ta', {}, 'tb', {}, 'in', {});
nsteps = 0;
tcur = ta;
% first decision of the segment (state may already be moving, e.g. after a Case C jump)
fromEvent = 'start';
while tb - tcur > 1e-12 * max(1, abs(tb))
    if numel(parts) >= maxPieces
        error('oscar_simulate:frictionLoop', ...
            'coulomb_stick produced more than %d stick/slip pieces (chattering?).', maxPieces);
    end
    segF = segIn;
    if Xs(2) ~= 0
        sgn = sign(Xs(2));                    % moving: slide with the velocity's sign
    else
        segF.fric_mode = 'stick';
        [~, ~, ~, Fn] = friction_events(tcur, Xs, p, segF);
        if abs(Fn) <= Fc * (1 + tolStick) && ~strcmp(fromEvent, 'breakaway')
            sgn = 0;                          % STUCK
        else
            sgn = sign(Fn);                   % REVERSE or breakaway: start sliding along Fnet
        end
    end
    if sgn == 0 && strcmp(fromEvent, 'slip')
        info.n_stick = info.n_stick + 1;
        info.t_stick(end+1) = tcur;
    elseif sgn ~= 0 && strcmp(fromEvent, 'slip')
        info.n_reverse = info.n_reverse + 1;
        info.t_reverse(end+1) = tcur;
    elseif sgn ~= 0 && strcmp(fromEvent, 'breakaway')
        info.n_breakaway = info.n_breakaway + 1;
        info.t_breakaway(end+1) = tcur;
    end
    segF.fric_sgn = sgn;
    if sgn == 0
        segF.fric_mode = 'stick';
    else
        segF.fric_mode = 'slip';
    end
    o = odeset(odeopts, 'Events', @(tt, xx) friction_events(tt, xx, p, segF));
    sol = ode45(@(tt, xx) rhs(tt, xx, p, segF), [tcur tb], Xs, o);
    nsteps = nsteps + sol.stats.nsteps;
    hit = isfield(sol, 'ie') && ~isempty(sol.ie);
    if hit
        tend = sol.xe(end);
        Xs = sol.ye(:, end);
    else
        tend = tb;
        Xs = sol.y(:, end);
    end
    parts(end+1) = struct('sol', sol, 'ta', tcur, 'tb', tend, 'in', segF); %#ok<AGROW>
    if hit && sgn ~= 0
        Xs(2) = 0;                            % the slip piece ended at xd = 0
        fromEvent = 'slip';
    elseif hit
        fromEvent = 'breakaway';              % |Fnet| reached Fc while stuck
    end
    tcur = tend;
end
end

function rhs = cart_rhs(p, sig)
% Pick the cart RHS and refuse inputs that have no physical path to the cart.
switch sig
    case 'F'
        if p.engaged
            error('oscar_simulate:badInput', ...
                'A direct force input is Lab 2 Case A (disengaged). Set p.engaged = false.');
        end
        rhs = @force_msd_rhs;
    case {'ym', 'none'}
        if p.engaged
            rhs = @engaged_rhs;
        elseif strcmp(sig, 'none')
            rhs = @(t, x, p, in) free_msd_rhs(t, x, p);
        else
            error('oscar_simulate:badInput', ...
                'Disengaged cart: a ym input has no path to the cart. Engage it or use a free response.');
        end
    otherwise
        error('oscar_simulate:badInput', 'Input "%s" does not drive the cart.', sig);
end
end

function need(sig, want, subsystem)
if ~strcmp(sig, want)
    error('oscar_simulate:badInput', 'Subsystem "%s" needs a "%s" input, got "%s".', subsystem, want, sig);
end
end

function segIn = clamp_input(in, ta, tb)
% Evaluate the input with t clamped just inside [ta, tb], so ode45's stages at
% the segment ends never see the other side of a discontinuity.
d = 1e-9 * (tb - ta);
lo = ta + d;
hi = tb - d;
f = in.fun;
df = in.dfun;
segIn = in;
segIn.fun = @(t) f(min(max(t, lo), hi));
segIn.dfun = @(t) df(min(max(t, lo), hi));
end

function p = resolve_eqviscous(p, in)
% Default reference frequency/amplitude for c_eq = 4 Fc / (pi w X) (S5.1).
kEff = p.k0 + p.engaged * p.kc;
wn = sqrt(kEff / p.m);
switch in.signal
    case 'none'
        w = wn;
        X = abs(in.x0(1));
        if X == 0
            X = abs(in.x0(2)) / wn;
        end
    otherwise
        if isfinite(in.f) && in.f > 0              % sine: friction-free |H(jw)| * amplitude
            w = 2*pi*in.f;
            if strcmp(in.signal, 'F')
                io = 'X/F';
            elseif p.caseC
                io = 'X/Ym_caseC';
            else
                io = 'X/Ym';
            end
            X = frf_theory(p, w, io).mag * abs(in.amp);
        else                                       % step (or array): static deflection
            w = wn;
            if strcmp(in.signal, 'F')
                X = abs(in.amp) / p.k0;
            else
                X = p.kc / kEff * abs(in.amp);
            end
        end
end
if isnan(p.fric.wref)
    p.fric.wref = w;
    p.src.fric_wref = 'MODEL (automatic, oscar_simulate)';
end
if isnan(p.fric.Xref)
    p.fric.Xref = X;
    p.src.fric_Xref = 'MODEL (automatic, oscar_simulate)';
end
if ~(p.fric.Xref > 0)
    error('oscar_simulate:badXref', ...
        'eqviscous friction needs a non-zero reference amplitude; set p.fric.Xref.');
end
end
