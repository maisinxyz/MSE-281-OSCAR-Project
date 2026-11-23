function [F, c_eq] = friction_force(v, p, sgn)
%FRICTION_FORCE  Friction force on the cart (opposes motion; enters as -F in m*xdd).
%   [F, c_eq] = friction_force(v, p, sgn)
%   Inputs:  v [m/s] cart velocity (scalar or vector)
%            p.fric.on, p.fric.model, p.fric.Fc [N], p.fric.wref [rad/s], p.fric.Xref [m],
%            p.fric.eps [m/s]
%            sgn  direction of motion for 'coulomb_stick' (+1, -1, or 0 = stuck),
%                 held constant over an ode45 segment by the simulator; [] otherwise
%   Outputs: F    [N]      friction force
%            c_eq [N*s/m]  equivalent viscous coefficient ('eqviscous'), NaN for Coulomb models
%
%   Models:
%     'eqviscous'      (required) F = c_eq*v,  c_eq = 4*Fc/(pi*wref*Xref)
%                      amplitude-averaged: same energy lost per cycle as Coulomb at
%                      amplitude Xref and frequency wref. wref, Xref are resolved by
%                      oscar_simulate (NaN = automatic) before integration.
%     'coulomb_stick'  (EXT) F = Fc*sgn; the stick/slip event loop lives in oscar_simulate (S5.1)
%     'coulomb_tanh'   (EXT) F = Fc*tanh(v/eps), the handout's smooth Coulomb. Creeps
%                      instead of sticking.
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
