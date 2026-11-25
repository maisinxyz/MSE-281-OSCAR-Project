function xdd = cart_accel(t, x, xd, p, in)
%CART_ACCEL  The cart's force balance: the ONLY place it is written.
%   xdd = cart_accel(t, x, xd, p, in) returns the cart acceleration xddot.
%   Every cart RHS (free_msd_rhs, engaged_rhs, force_msd_rhs, full_rhs) calls
%   this function, so the 2-state models and the 5-state full twin can never
%   disagree about the physics.
%
%   Inputs:  t   [s]     time (scalar, or a vector for post-processing on a grid)
%            x   [m]     cart displacement from static equilibrium, positive right
%            xd  [m/s]   cart velocity
%            p           params struct from oscar_params
%            in          input struct from make_input ([] = no input)
%   Output:  xdd [m/s^2] cart acceleration (same size as x)
%
%   Configurations (chosen by the input signal and p.engaged):
%     direct force, Case A (in.signal = 'F'):   m xdd = F(t) - c0 xd - k0 x - Ff
%     engaged, required model (p.engaged):     m xdd = kc ym(t) - c0 xd - (k0+kc) x - Ff
%     engaged, Case C (p.caseC, EXT):          ... + cm (dym(t) - xd)
%     disengaged, free response:               m xdd = -c0 xd - k0 x - Ff
%   Ff = friction force from friction_force (0 when p.fric.on is false).
%   'coulomb_stick' (S5.1): oscar_simulate passes the segment's friction state in in.fric_sgn:
%   +1/-1 = sliding with that sign (Ff = Fc*sgn), 0 = STUCK (Ff balances the net force exactly,
%   so xdd = 0; the stick/slip decision lives in oscar_simulate and friction_events).
%   Source: handout §5, §6; Lab 2 manual §4 (Cases A, C); PHYSICS_NOTES §1-2.

% stuck cart (coulomb_stick, in.fric_sgn == 0): static friction cancels the net force, xdd = 0
if p.fric.on && strcmp(p.fric.model, 'coulomb_stick') && ~isempty(in) && ...
        isfield(in, 'fric_sgn') && isequal(in.fric_sgn, 0)
    xdd = zeros(size(x));
    return
end

if isempty(in)
    sig = 'none';
else
    sig = in.signal;
end

% friction (sign of motion for coulomb_stick comes from the simulator, in.fric_sgn)
Ff = 0;
if p.fric.on
    sgn = [];
    if ~isempty(in) && isfield(in, 'fric_sgn')
        sgn = in.fric_sgn;
    end
    Ff = friction_force(xd, p, sgn);
end

if strcmp(sig, 'F')
    % Case A: force applied directly to the cart, springs anchored
    F = in.fun(t);
    xdd = (F - p.c0.*xd - p.k0.*x - Ff) ./ p.m;
elseif p.engaged
    ym = 0;
    dym = 0;
    if strcmp(sig, 'ym')
        ym = in.fun(t);
        dym = in.dfun(t);
    end
    force = p.kc.*ym - p.c0.*xd - (p.k0 + p.kc).*x - Ff;
    if p.caseC
        force = force + p.cm.*(dym - xd);
    end
    xdd = force ./ p.m;
else
    xdd = (-p.c0.*xd - p.k0.*x - Ff) ./ p.m;
end
end
