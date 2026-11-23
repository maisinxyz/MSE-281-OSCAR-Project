function dvf = rc_rhs(vf, va, p)
%RC_RHS  RC low-pass filter after the accelerometer.
%   R*C*vfdot + vf = va,     wc = 1/(R*C)
%   State:   vf  filtered voltage [V]
%   Inputs:  va  [V] filter input (= sens.g * a_hat in the full twin); p.rc.R [ohm], p.rc.C [F]
%   Output:  dvf [V/s]
%   Virtual analog block, not wired to the MPU-6050's I2C output.
%   Source:  handout §8.3; PHYSICS_NOTES §8.

dvf = (va - vf) / (p.rc.R * p.rc.C);
end
