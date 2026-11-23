function dx = engaged_rhs(t, x, p, in)
%ENGAGED_RHS  Checkpoint 2: motor/cable engaged, compliant coupling.
%   Required model:  m*xdd + c0*xd + (k0+kc)*x = kc*ym(t)      (no cable damping)
%   Case C (EXT, p.caseC):  adds cm*(dym(t) - xd) on the right-hand side.
%   States:  x(1) = cart displacement x  [m]
%            x(2) = cart velocity xdot   [m/s]
%   Inputs:  t [s]; p = params (p.engaged must be true);
%            in = input struct, in.signal 'ym' (motor-side displacement [m]) or 'none'
%   Output:  dx = [xdot; xddot]  [m/s; m/s^2]
%   Input = ym(t) [m], output = x [m]. ym is PRESCRIBED: taut linear coupling,
%   no cable-load feedback on the motor. This is NOT the PWM equation.
%   Source:  handout §6; Lab 2 manual §4; PHYSICS_NOTES §2.

if ~p.engaged
    error('engaged_rhs:notEngaged', 'engaged_rhs needs p.engaged = true.');
end
dx = [x(2); cart_accel(t, x(1), x(2), p, in)];
end
