function B = friction_stick_band(p, Y0)
%FRICTION_STICK_BAND  Predicted rest band of an engaged cart with Coulomb friction after a ym step.
%   B = friction_stick_band(p, Y0)
%
%   With Coulomb friction the cart stops wherever the net non-friction force is no larger than Fc:
%       |kc*Y0 - (k0+kc)*x| <= Fc   <=>   |x - x_ss| <= Fc/(k0+kc),   x_ss = kc*Y0/(k0+kc).
%   The frictionless/viscous final value is x_ss (the centre of the band). Coulomb friction stops
%   the cart anywhere inside the band, so the final offset from x_ss is NOT zero in general.
%   The band is an exact static statement of the model (no dynamics, no integration).
%
%   Inputs:  p   params struct (oscar_params), engaged; uses p.k0, p.kc [N/m], p.fric.Fc [N]
%            Y0  ym step size [m] (prescribed motor-side displacement)
%   Outputs: B   struct: x_ss [m] centre, half_width [m] = Fc/(k0+kc), lo, hi [m] band edges,
%                moves [logical] true if the cart can leave rest at all (kc*|Y0| > Fc),
%                Fc [N], label source_label('MODEL_ASSUMED') (Fc is ASSUMED, not measured)
%   Source: handout §8.1; docs/Friction.pdf (stuck band Fc/k); PHYSICS_NOTES §6; plan S3.9.

if ~p.engaged
    error('friction_stick_band:notEngaged', 'The ym-step band needs the engaged cart (p.engaged = true).');
end
kEff = p.k0 + p.kc;
B = struct();
B.Fc = p.fric.Fc;
B.x_ss = p.kc/kEff*Y0;
B.half_width = p.fric.Fc/kEff;
B.lo = B.x_ss - B.half_width;
B.hi = B.x_ss + B.half_width;
B.moves = p.kc*abs(Y0) > p.fric.Fc;
B.label = source_label('MODEL_ASSUMED');
end
