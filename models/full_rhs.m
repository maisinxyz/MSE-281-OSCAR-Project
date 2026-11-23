function dX = full_rhs(t, X, p, in)
%FULL_RHS  Full digital twin: cart + virtual accelerometer + RC filter, 5 states.
%   States:  X(1) = x    cart displacement            [m]
%            X(2) = xd   cart velocity                [m/s]
%            X(3) = z    accelerometer proof mass     [m]
%            X(4) = zd   proof-mass velocity          [m/s]
%            X(5) = vf   RC filter output             [V]
%   Inputs:  t [s]; p = params; in = input struct (as for the cart models)
%   Output:  dX [5x1]
%   The cart acceleration xdd is computed INSIDE the RHS by cart_accel and fed to
%   the accelerometer (no numerical differentiation). Sensor states never feed
%   back into the cart, so the sensor changes the reading only.
%   va = sens.g * a_hat (+ optional ILLUSTRATIVE disturbance tone, default amplitude 0).
%   Source:  handout §8; PHYSICS_NOTES §6-8.

xdd = cart_accel(t, X(1), X(2), p, in);
ahat = -p.acc.wa^2 * X(3);
va = p.sens.g * ahat + p.sens.dist_amp * sin(2*pi*p.sens.dist_f*t);
dX = [X(2); xdd; accel_rhs(X(3:4), xdd, p); rc_rhs(X(5), va, p)];
end
