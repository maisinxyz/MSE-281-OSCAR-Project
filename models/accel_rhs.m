function dz = accel_rhs(z, xdd, p)
%ACCEL_RHS  Virtual 2nd-order accelerometer (seismic proof mass) driven by the cart acceleration.
%   zdd + 2*za*wa*zd + wa^2*z = -xdd,     reading a_hat = -wa^2 * z
%   States:  z(1) = proof-mass displacement relative to the cart z  [m]
%            z(2) = its velocity zdot                                [m/s]
%   Inputs:  xdd [m/s^2] true cart acceleration (from cart_accel, never differenced);
%            p.acc.wa [rad/s], p.acc.za [-]
%   Output:  dz = [zdot; zddot]  [m/s; m/s^2]
%   Simulated sensor parameters, not MPU-6050 settings. Changes the reading only.
%   Source:  handout §8.2; PHYSICS_NOTES §7.

wa = p.acc.wa;
dz = [z(2); -xdd - 2*p.acc.za*wa*z(2) - wa^2*z(1)];
end
