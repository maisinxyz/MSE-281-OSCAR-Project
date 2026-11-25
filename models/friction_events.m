function [val, term, dir, Fnet] = friction_events(t, X, p, in)
%FRICTION_EVENTS  ode45 'Events' function for the 'coulomb_stick' stick/slip loop (S5.1).
%   [val, term, dir]       = friction_events(t, X, p, in)
%   [val, term, dir, Fnet] = friction_events(t, X, p, in)
%
%   Two modes, chosen by the segment input struct in.fric_mode (set by oscar_simulate):
%     'slip'   the cart is moving with friction sign s = in.fric_sgn (+1 or -1).
%              val = s*xd, term = 1, dir = -1: stop when the velocity falls through zero in the
%              direction of travel (the motion has ended; stick or reverse is decided next).
%              The direction filter keeps a restart at xd = 0 from re-triggering at once.
%     'stick'  the cart is held still (x constant, xd = 0).
%              val = |Fnet| - Fc, term = 1, dir = +1: stop when the net non-friction force
%              grows through the friction limit (breakaway).
%
%   Fnet [N] is the net NON-friction force on the cart at rest (xd = 0), the quantity compared
%   with Fc to decide stick versus slip:
%       disengaged free:  Fnet = -k0 x
%       engaged:          Fnet = kc ym(t) - (k0 + kc) x   (+ cm dym(t) for Case C)
%       direct force:     Fnet = F(t) - k0 x
%   It is computed with cart_accel (friction switched off), so it can never disagree with the
%   force balance used for integration.
%
%   Inputs:  t [s]; X state vector, X(1) = x [m], X(2) = xd [m/s] (further states ignored);
%            p params struct (p.m [kg], p.fric.Fc [N]); in input struct with fields
%            fric_mode ('slip' | 'stick') and, for 'slip', fric_sgn.
%   Outputs: val, term, dir as ode45 expects; Fnet [N].
%   Source: IMPLEMENTATION_PLAN §4.7; docs/Friction.pdf (slides 4, 7); PHYSICS_NOTES §6.

pnf = p;
pnf.fric.on = false;                        % force balance without friction
inf_ = in;
if isfield(inf_, 'fric_sgn')
    inf_ = rmfield(inf_, 'fric_sgn');
end
Fnet = p.m * cart_accel(t, X(1), 0, pnf, inf_);   % at rest: xd = 0 (no damping, no cm*xd)

switch in.fric_mode
    case 'slip'
        val = in.fric_sgn * X(2);
        dir = -1;
    case 'stick'
        val = abs(Fnet) - p.fric.Fc;
        dir = 1;
    otherwise
        error('friction_events:badMode', 'in.fric_mode must be ''slip'' or ''stick''.');
end
term = 1;
end
