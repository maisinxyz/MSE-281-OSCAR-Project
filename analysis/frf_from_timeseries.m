function [G, phi_deg, fit] = frf_from_timeseries(t, u, y, f)
%FRF_FROM_TIMESERIES  Gain and phase of y relative to u at one known frequency (sine-cosine fit).
%   [G, phi_deg, fit] = frf_from_timeseries(t, u, y, f)
%
%   Method (same as the TA simulator, Lab 2 manual §9): linear least squares of u and of y
%   separately onto [sin(wt), cos(wt), 1], w = 2 pi f. A sine of the form
%   a sin(wt) + b cos(wt) is written as the phasor a + j b, so
%       G   = |Y| / |U|                 (units of y per unit of u)
%       phi = angle(Y) - angle(U)       (output relative to input, negative = lag)
%   The constant column absorbs offsets (e.g. theta's constant offset after the transient).
%   No toolbox needed. The caller should pass whole cycles of steady-state data.
%
%   Inputs:  t [s] sample times; u input samples; y output samples (any units, same length);
%            f [Hz] the excitation frequency (known, not estimated)
%   Outputs: G        gain |Y|/|U|
%            phi_deg  phase [deg], wrapped to (-180, 180] (the caller unwraps across frequencies)
%            fit      struct: u_coef, y_coef ([a b offset]), u_amp, y_amp, u_offset, y_offset,
%                     u_rms_resid, y_rms_resid, n (samples), cycles (number of cycles fitted)
%   Source: Lab 2 manual §9; plan S4.3.

t = t(:); u = u(:); y = y(:);
if numel(t) ~= numel(u) || numel(t) ~= numel(y)
    error('frf_from_timeseries:sizeMismatch', 't, u and y must have the same length.');
end
if ~(f > 0)
    error('frf_from_timeseries:badFrequency', 'f must be > 0 Hz.');
end
w = 2*pi*f;
A = [sin(w*t), cos(w*t), ones(size(t))];
cu = A \ u;
cy = A \ y;
U = cu(1) + 1i*cu(2);
Y = cy(1) + 1i*cy(2);
if abs(U) == 0
    error('frf_from_timeseries:noInput', 'The input has no component at %g Hz.', f);
end
G = abs(Y)/abs(U);
phi = angle(Y/U);
if phi <= -pi                                   % angle() is already in (-pi, pi]; keep the convention explicit
    phi = phi + 2*pi;
end
phi_deg = rad2deg(phi);

fit = struct('u_coef', cu', 'y_coef', cy', 'u_amp', abs(U), 'y_amp', abs(Y), ...
    'u_offset', cu(3), 'y_offset', cy(3), ...
    'u_rms_resid', sqrt(mean((u - A*cu).^2)), 'y_rms_resid', sqrt(mean((y - A*cy).^2)), ...
    'n', numel(t), 'cycles', (t(end) - t(1))*f);
end
