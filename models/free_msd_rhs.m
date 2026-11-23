function dx = free_msd_rhs(t, x, p)
%FREE_MSD_RHS  Checkpoint 1: disengaged OSCAR, m*xdd + c0*xd + k0*x = 0 (+ friction).
%   States:  x(1) = cart displacement x  [m]   (positive right, from static equilibrium)
%            x(2) = cart velocity xdot   [m/s]
%   Inputs:  t [s] (unused, autonomous), p = params struct from oscar_params
%   Output:  dx = [xdot; xddot]  [m/s; m/s^2]
%   The force balance itself is in cart_accel (shared by every cart model).
%   Source:  handout §5; PHYSICS_NOTES §1.

dx = [x(2); cart_accel(t, x(1), x(2), p, [])];
end
