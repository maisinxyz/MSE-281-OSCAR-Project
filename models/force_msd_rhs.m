function dx = force_msd_rhs(t, x, p, in)
%FORCE_MSD_RHS  Lab 2 Case A: force applied directly to the cart (TA Part A, X/F sweep).
%   m*xdd + c*xd + k*x = F(t)     with k = p.k0 (total, k1 + k2), c = p.c0
%   States:  x(1) = cart displacement x  [m]
%            x(2) = cart velocity xdot   [m/s]
%   Inputs:  t [s]; p = params; in = input struct with in.signal = 'F' (force [N])
%   Output:  dx = [xdot; xddot]  [m/s; m/s^2]
%   This is an X/F model (input force in N). It is not the motor-engaged OSCAR.
%   Source:  Lab 2 manual §4 (Case A); PHYSICS_NOTES §2.

if ~strcmp(in.signal, 'F')
    error('force_msd_rhs:badInput', 'force_msd_rhs needs a force input (in.signal = ''F'').');
end
dx = [x(2); cart_accel(t, x(1), x(2), p, in)];
end
