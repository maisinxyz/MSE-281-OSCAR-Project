function [in_ym, mres] = motor_to_ym(p, u_in, tspan, opts)
%MOTOR_TO_YM  Idealized motor -> crank -> prescribed motor-side displacement ym(t).
%   [in_ym, mres] = motor_to_ym(p, u_in, tspan)
%   [in_ym, mres] = motor_to_ym(p, u_in, tspan, opts)
%
%   Chain (TA simulator's crank, PHYSICS_NOTES §3):
%     1. motor alone, ode45:  tau*wdot + w = K*u(t),  thetadot = w   (states [w; theta])
%     2. crank geometry:      ym(t) = A*sin(theta(t)),  dym/dt = A*cos(theta)*w
%     3. returned as an 'array' input (make_input) for the engaged cart.
%   ym is PRESCRIBED: the cart and cable do not load the motor (no cable-load feedback).
%   This is NOT a PWM -> cart model; no quantitative PWM -> cart prediction is claimed.
%   A sustained command keeps theta rotating, so the crank makes ym a sine at
%   f = K*u0/(2*pi) once the motor speed has settled (after ~5 tau).
%
%   Inputs:
%     p      params struct: p.mot.tau [s], p.mot.K [rad/s per unit command] (ASSUMED, D8),
%            p.mot.A [m] crank radius (ASSUMED, as the TA simulator: 10 mm)
%     u_in   input struct from make_input with signal 'u' (e.g. 'step_u', 'sine_u')
%     tspan  [t0 tf] [s]
%     opts   optional struct: dt [s] motor output grid (default 1e-3), RelTol, AbsTol
%            (passed to oscar_simulate). Between grid points ym and dym are interpolated
%            with a cubic spline: smooth (so ode45 is not forced into tiny steps at
%            kinks, as a linear interpolant would) and accurate, error about
%            (5/384) dt^4 A w^4, i.e. ~1e-10 * A at 10 rad/s with dt = 1 ms.
%
%   Outputs:
%     in_ym  input struct (make_input 'array', signal 'ym' [m]); fun = spline of A sin(theta)
%            on the motor grid, dfun = spline of the exact A cos(theta) w (not a numerical
%            derivative); constant beyond the grid ends; f = NaN (not a pure sine);
%            desc says it is a prescribed crank displacement; plus fields
%            crank_A [m] and source ('MODEL (assumed parameters): motor + crank').
%     mres   the motor result from oscar_simulate (t, w, theta, input, nsteps, ...)
%   Source: handout §6 (idealized motor + cart); plan S3.5; TA_lab2_simulator.html crank.

if nargin < 4 || isempty(opts)
    opts = struct();
end
if ~isfield(opts, 'dt'); opts.dt = 1e-3; end
if ~isstruct(u_in) || ~isfield(u_in, 'signal') || ~strcmp(u_in.signal, 'u')
    error('motor_to_ym:badInput', 'motor_to_ym needs a motor command input (signal ''u''), e.g. make_input(''step_u'', ...).');
end

simOpts = struct('subsystem', 'motor', 'dt', opts.dt);
for f = {'RelTol', 'AbsTol'}
    if isfield(opts, f{1}); simOpts.(f{1}) = opts.(f{1}); end
end
mres = oscar_simulate(p, u_in, tspan, simOpts);

A = p.mot.A;
ym = A * sin(mres.theta);
dym = A * cos(mres.theta) .* mres.w;

in_ym = make_input('array', 't', mres.t, 'y', ym, 'signal', 'ym');
G = griddedInterpolant(mres.t, ym, 'spline', 'nearest');
dG = griddedInterpolant(mres.t, dym, 'spline', 'nearest');
in_ym.fun = @(tt) G(tt);
in_ym.ym = in_ym.fun;
in_ym.dfun = @(tt) dG(tt);
in_ym.dym = in_ym.dfun;
in_ym.f = NaN;
in_ym.crank_A = A;
in_ym.source = [source_label('MODEL_ASSUMED') ': motor + crank'];
in_ym.desc = sprintf(['ym from motor crank A sin(theta), A = %g mm, driven by %s ' ...
    '(prescribed: no cable-load feedback)'], unit_conv(A, 'm', 'mm'), u_in.desc);
end
