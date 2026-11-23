function dx = motor_rhs(t, x, p, in)
%MOTOR_RHS  DC motor module: first-order speed, angle by integration.
%   tau*wdot + w = K*u(t),   thetadot = w
%   States:  x(1) = shaft speed w   [rad/s]
%            x(2) = shaft angle theta [rad]
%   Inputs:  t [s]; p.mot.tau [s], p.mot.K [rad/s per unit command] (ASSUMED, D8);
%            in = input struct with in.signal = 'u' (command, dimensionless)
%   Output:  dx = [wdot; thetadot]  [rad/s^2; rad/s]
%   Not a position servo: the pole at s = 0 makes theta ramp under a sustained command.
%   Source:  handout §6; PHYSICS_NOTES §3.

u = in.fun(t);
dx = [(p.mot.K*u - x(1)) / p.mot.tau; x(1)];
end
