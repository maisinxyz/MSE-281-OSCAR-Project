function F = frf_theory(p, w, ioType, zeta)
%FRF_THEORY  Theoretical frequency response H(jw) for a named input/output pair.
%   F = frf_theory(p, w, ioType)
%   F = frf_theory(p, r, 'normalized', zeta)
%
%   Inputs:
%     p       params struct (oscar_params)
%     w       frequencies [rad/s] (vector, w >= 0). For 'normalized' this is the
%             dimensionless frequency ratio r = w/wn instead.
%     ioType  input/output pair (the input is always named; never mix them up, CLAUDE.md rule 8):
%
%       ioType        H(s)                                   H0 (DC gain)   units of H
%       'X/F'         1/(m s^2 + c0 s + k0)                  1/k0           m/N        Case A, direct force
%       'X/Ym'        kc/(m s^2 + c0 s + k0 + kc)            kc/(k0+kc)     m/m        required engaged model
%       'X/Ym_caseC'  (cm s + kc)/(m s^2 + (c0+cm) s + k0+kc) kc/(k0+kc)    m/m        Case C [EXT] (zero at -kc/cm)
%       'normalized'  1/(1 - r^2 + j 2 zeta r)               1              -          2nd-order prototype
%       'Omega/U'     K/(tau s + 1)                          K              rad/s per unit command
%       'Theta/U'     K/(s (tau s + 1))                      Inf            rad per unit command (integrator)
%       'Ahat/Xdd'    wa^2/(s^2 + 2 za wa s + wa^2)          1              (m/s^2)/(m/s^2)
%       'Vf/Va'       1/(R C s + 1)                          1              V/V
%       'Vf/Xdd'      g * Ahat/Xdd * Vf/Va                   g              V per m/s^2 (sensor chain)
%
%     zeta    damping ratio, used only by 'normalized' (required there)
%
%   Output F (all column vectors except the descriptors):
%     w, f        [rad/s], [Hz] (for 'normalized': r, and f = NaN)
%     H           complex H(jw)
%     mag         |H| (units in F.units)
%     phase_deg   phase [deg], lag negative, computed as the sum of the factor angles
%                 (numerator minus denominator), so it is continuous and never wraps
%                 (e.g. Theta/U stays in (-180, -90], Vf/Xdd goes down to -270)
%     H0          DC gain (Inf for the integrator)
%     num, den    polynomial coefficients in s (highest power first; [] for 'normalized')
%     units, input_name, output_name, ioType, label ('MODEL'), src (parameter sources)
%   Source: handout §6-§9; Lab 2 manual §4, §9; PHYSICS_NOTES §2, §3, §5, §7, §8; plan S4.1.

ioType = char(ioType);
w = w(:);
if any(w < 0)
    error('frf_theory:badFrequency', 'Frequencies must be >= 0.');
end
s = 1i*w;

% each case lists numerator and denominator factors as polynomials in s; H = prod(num)/prod(den)
switch ioType
    case 'X/F'
        numF = {1};
        denF = {[p.m p.c0 p.k0]};
        H0 = 1/p.k0;
        units = 'm/N'; inName = 'F (force on cart) [N]'; outName = 'x (cart) [m]';
    case 'X/Ym'
        numF = {p.kc};
        denF = {[p.m p.c0 p.k0 + p.kc]};
        H0 = p.kc/(p.k0 + p.kc);
        units = 'm/m'; inName = 'ym (motor-side displacement) [m]'; outName = 'x (cart) [m]';
    case 'X/Ym_caseC'
        numF = {[p.cm p.kc]};
        denF = {[p.m p.c0 + p.cm p.k0 + p.kc]};
        H0 = p.kc/(p.k0 + p.kc);
        units = 'm/m'; inName = 'ym (motor-side displacement) [m]'; outName = 'x (cart) [m]';
    case 'normalized'
        if nargin < 4 || isempty(zeta)
            error('frf_theory:missingZeta', '''normalized'' needs zeta as the 4th argument.');
        end
        r = w;
        H = 1 ./ (1 - r.^2 + 1i*2*zeta*r);
        F = pack(r, NaN(size(r)), H, -angle_pos(1 - r.^2 + 1i*2*zeta*r), 1, [], [], ...
            '-', 'normalized input', 'normalized output', ioType, p);
        F.zeta = zeta;
        return
    case 'Omega/U'
        numF = {p.mot.K};
        denF = {[p.mot.tau 1]};
        H0 = p.mot.K;
        units = 'rad/s per unit command'; inName = 'u (motor command) [-]'; outName = 'omega (shaft speed) [rad/s]';
    case 'Theta/U'
        numF = {p.mot.K};
        denF = {[1 0], [p.mot.tau 1]};
        H0 = Inf;
        units = 'rad per unit command'; inName = 'u (motor command) [-]'; outName = 'theta (shaft angle) [rad]';
    case 'Ahat/Xdd'
        wa = p.acc.wa;
        numF = {wa^2};
        denF = {[1 2*p.acc.za*wa wa^2]};
        H0 = 1;
        units = '(m/s^2)/(m/s^2)'; inName = 'xdd (true cart acceleration) [m/s^2]'; outName = 'a_hat (reading) [m/s^2]';
    case 'Vf/Va'
        numF = {1};
        denF = {[p.rc.R*p.rc.C 1]};
        H0 = 1;
        units = 'V/V'; inName = 'va (filter input) [V]'; outName = 'vf (filtered) [V]';
    case 'Vf/Xdd'
        wa = p.acc.wa;
        numF = {p.sens.g*wa^2};
        denF = {[1 2*p.acc.za*wa wa^2], [p.rc.R*p.rc.C 1]};
        H0 = p.sens.g;
        units = 'V per m/s^2'; inName = 'xdd (true cart acceleration) [m/s^2]'; outName = 'vf (filtered) [V]';
    otherwise
        error('frf_theory:unknownIoType', ['Unknown ioType "%s". Known: X/F, X/Ym, X/Ym_caseC, normalized, ' ...
            'Omega/U, Theta/U, Ahat/Xdd, Vf/Va, Vf/Xdd. (There is no X/U: no PWM data, CLAUDE.md rule 8.)'], ioType);
end

H = ones(size(s));
ph = zeros(size(s));
for i = 1:numel(numF)
    v = polyval(numF{i}, s);
    H = H .* v;
    ph = ph + angle_pos(v);
end
for i = 1:numel(denF)
    v = polyval(denF{i}, s);
    H = H ./ v;
    ph = ph - angle_pos(v);
end
num = 1;
for i = 1:numel(numF); num = conv(num, numF{i}); end
den = 1;
for i = 1:numel(denF); den = conv(den, denF{i}); end
F = pack(w, w/(2*pi), H, ph, H0, num, den, units, inName, outName, ioType, p);
end

% =========================================================================
function a = angle_pos(v)
% Angle of a factor evaluated at s = jw, w >= 0. Every factor here has a
% non-negative imaginary part, so its angle is in [0, 180] deg; a factor that is
% exactly 0 + 0j (the integrator at w = 0) gives 90 deg, its limit as w -> 0+.
a = angle(v);
a(v == 0) = pi/2;
a = rad2deg(a);
end

function F = pack(w, f, H, ph, H0, num, den, units, inName, outName, ioType, p)
F = struct('w', w, 'f', f, 'H', H, 'mag', abs(H), 'phase_deg', ph, 'H0', H0, ...
    'num', num, 'den', den, 'units', units, 'input_name', inName, 'output_name', outName, ...
    'ioType', ioType, 'label', source_label('MODEL'), 'src', p.src);
end
