function [F, c_eq] = friction_force(v, p, sgn)
%FRICTION_FORCE  Friction force on the cart (opposes motion; enters as -F in m*xdd).
%   [F, c_eq] = friction_force(v, p, sgn)
%   Inputs:  v [m/s] cart velocity (scalar or vector)
%            p.fric.on, p.fric.model, p.fric.Fc [N], p.fric.wref [rad/s], p.fric.Xref [m],
%            p.fric.eps [m/s]
%            sgn  direction of motion for 'coulomb_stick' (+1 or -1), held constant over an
%                 ode45 segment by oscar_simulate; [] otherwise. A STUCK cart (sgn = 0) is
%                 handled in cart_accel (xdd = 0; static friction balances the net force),
%                 so friction_force is never asked for a force at sgn = 0.
%   Outputs: F    [N]      friction force
%            c_eq [N*s/m]  equivalent viscous coefficient ('eqviscous'), NaN for Coulomb models
%
%   Models:
%     'eqviscous'      (required) F = c_eq*v,  c_eq = 4*Fc/(pi*wref*Xref)
%                      amplitude-averaged: same energy lost per cycle as Coulomb at
%                      amplitude Xref and frequency wref. wref, Xref are resolved by
%                      oscar_simulate (NaN = automatic) before integration.
%     'coulomb_stick'  (EXT, preferred, docs/Friction.pdf) F = Fc*sgn with sgn = sign of the velocity,
%                      constant on each piece. oscar_simulate integrates piecewise: an ode45 Events
%                      function (friction_events) stops at xd = 0; there |Fnet| <= Fc (spring +
%                      coupling + applied force at rest) means STICK (x held, xd = 0 until
%                      |Fnet| exceeds Fc), otherwise the sign flips and ode45 restarts. Reproduces
%                      the lecture's 4*Fc/k peak loss per cycle and the non-zero final rest
%                      position inside |x| <= Fc/k.
%                      Sign convention (slide 4): velocity positive -> m xdd + k x = -Fc.
%     'coulomb_tanh'   (EXT) F = Fc*tanh(v/eps), the handout's smooth Coulomb. Creeps
%                      instead of sticking (no stick claim is made for it).
%   Source: handout §8.1; docs/Friction.pdf (slide 4 sign convention); PHYSICS_NOTES §6.
%   Full verification: tests/test_friction.m (S5.1).

F = zeros(size(v));
c_eq = 0;
if ~p.fric.on || p.fric.Fc == 0
    return
end
Fc = p.fric.Fc;
switch p.fric.model
    case 'eqviscous'
        if ~(isfinite(p.fric.wref) && isfinite(p.fric.Xref)) || p.fric.wref <= 0 || p.fric.Xref <= 0
            error('friction_force:unresolved', ...
                'eqviscous needs positive p.fric.wref and p.fric.Xref (set by oscar_simulate).');
        end
        c_eq = 4*Fc / (pi * p.fric.wref * p.fric.Xref);
        F = c_eq .* v;
    case 'coulomb_stick'
        if isempty(sgn)
            error('friction_force:noSign', 'coulomb_stick needs the motion sign from the simulator.');
        end
        F = Fc .* sgn .* ones(size(v));
        c_eq = NaN;
    case 'coulomb_tanh'
        F = Fc .* tanh(v ./ p.fric.eps);
        c_eq = NaN;
    otherwise
        error('friction_force:unknownModel', 'Unknown friction model "%s".', p.fric.model);
end
end
