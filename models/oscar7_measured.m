function M = oscar7_measured()
%OSCAR7_MEASURED  Direct measurements of OSCAR 7 brought back by the group (fill-in register, plan §17).
%   M = oscar7_measured() returns the values below. NaN = not measured yet.
%   When a value is filled in, identify_oscar7 uses it instead of the fitted value,
%   records its source as "measured", and keeps the fitted value as a cross-check.
%   Put the source file (photo, notes) in "mse 281 lab info/" unchanged and cite it in *_source.
%
%   F1  cart_mass_kg   OSCAR 7 cart, no load [kg]          (replaces m_extra from the fit)
%   F2  k_small_N_m    small-spring pair stiffness [N/m]   (replaces the fitted k_small)
%   F3  k0_medium_N_m  medium-spring pair stiffness [N/m]  (replaces k0 from m*wn^2)

M.cart_mass_kg = NaN;
M.cart_mass_source = '';
M.k_small_N_m = NaN;
M.k_small_source = '';
M.k0_medium_N_m = NaN;
M.k0_medium_source = '';
end
