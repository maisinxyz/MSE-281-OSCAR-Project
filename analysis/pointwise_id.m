function pw = pointwise_id(H, w, H0, ioType)
%POINTWISE_ID  Pointwise estimate of wn and zeta from one complex FRF value (plan S4.5).
%   pw = pointwise_id(H, w, H0, ioType)
%
%   Idea: a normalized 2nd-order prototype G = 1/(1 - r^2 + j 2 zeta r), r = w/wn, satisfies
%   1/G = (1 - r^2) + j 2 zeta r. Measuring |H|/|H0| = M and phi = angle(H/H0) at one frequency
%   gives a = cos(phi)/M = 1 - r^2 and b = -sin(phi)/M = 2 zeta r, so
%   wn = w/sqrt(1 - a) and zeta = b/(2 sqrt(1 - a)). Each frequency gives its own estimate.
%   The estimate is meaningful only if the measured FRF really is that prototype (see ioType).
%
%   Inputs:
%     H       complex FRF value(s) H(j w), same size as w (scalar or vector). Units follow ioType.
%     w       angular frequency [rad/s], >= 0 (same size as H)
%     H0      DC gain (real, nonzero, same units as H). For X/F use H0 = 1/k0; for X/Ym use kc/(k0+kc).
%     ioType  input/output pair, same names as frf_theory: 'normalized', 'X/F', 'X/Ym',
%             'X/Ym_caseC', 'Omega/U', 'Theta/U', 'Ahat/Xdd', 'Vf/Va', 'Vf/Xdd'. 'X/U' is accepted
%             and reported as not valid (no PWM data; mm per PWM count, CLAUDE.md rule 8).
%
%   Output pw (all arrays column vectors, one entry per frequency):
%     w, f_Hz     [rad/s], [Hz]
%     M           |H|/|H0|, dimensionless normalized magnitude
%     phi_deg     unwrapped angle(H/sign(H0)) [deg], lag negative
%     a, b        cos(phi)/M and -sin(phi)/M (dimensionless)
%     one_minus_a 1 - a (= r^2 for the prototype); must be > 0 to estimate
%     wn          natural frequency estimate [rad/s]; NaN where 1 - a <= 0
%     zeta        damping ratio estimate [-]; NaN where 1 - a <= 0
%     identifiable logical; false where 1 - a <= 0, and false for every point when valid is false
%     reason      cell of strings, one per point: '' when clean; a refusal, a numerical warning
%                 ('numerically sensitive: 1 - a < 0.05 (low frequency)', numbers still returned),
%                 or 'not reliably identifiable: <note>' for an ioType that is not the cart prototype
%     valid       logical scalar: true only for 'normalized', 'X/F', 'X/Ym'
%     validity_note  why the ioType is or is not the cart prototype (quoted in the reason strings)
%     ioType      the name as given (char)
%     definitions cell of strings with the formulas, for the report
%
%   Method notes:
%     - At phi = -90 deg: a = 0, so wn = w and zeta = 1/(2M) (no special case in the code).
%     - Pointwise estimates are only as good as |H|/|H0| (plan S4.5): a 0.1 % magnitude error
%       moves wn by roughly 0.75 % at r = 0.25 and by ~0 at r = 1 (sensitivity demo in the test).
%     - Units: H and H0 must share units; the M, a, b, one_minus_a values are dimensionless.
%
%   Sources: handout "pointwise identification" section (normalized magnitude, 1 - a check);
%   IMPLEMENTATION_PLAN.md S4.5; CLAUDE.md rules 7, 8. The label (MODEL / TA SIMULATION / REAL)
%   is set by the caller, not here.

ioType = char(ioType);

% ---- validity by ioType ----------------------------------------------------
switch ioType
    case {'normalized', 'X/F', 'X/Ym'}
        valid = true;
        note = '';
    case 'X/Ym_caseC'
        valid = false;
        note = ['Case C numerator is (cm s + kc): it has a zero at -kc/cm, so H/H0 is not the ' ...
            '2nd-order prototype and the prototype formulas do not apply (the estimate drifts with frequency)'];
    case {'Omega/U', 'Theta/U'}
        valid = false;
        note = 'motor FRF (first-order speed or integrator angle), not the cart prototype';
    case {'Ahat/Xdd', 'Vf/Va', 'Vf/Xdd'}
        valid = false;
        note = 'sensor or actuator FRF (accelerometer and/or RC filter), not the cart prototype';
    case 'X/U'
        valid = false;
        note = 'no PWM data in the TA simulation adaptation; X/U is mm per PWM count, not a force or motor-side ratio';
    otherwise
        error('pointwise_id:unknownIoType', ['Unknown ioType "%s". Known: normalized, X/F, X/Ym, ' ...
            'X/Ym_caseC, Omega/U, Theta/U, Ahat/Xdd, Vf/Va, Vf/Xdd (X/U accepted, not valid).'], ioType);
end

% ---- input checks ------------------------------------------------------------
if ~(isnumeric(H0) && isscalar(H0) && isreal(H0) && isfinite(H0) && H0 ~= 0)
    error('pointwise_id:badH0', 'H0 must be a real, finite, nonzero scalar.');
end
if isscalar(w) && ~isscalar(H)
    w = repmat(w, size(H));
end
if isscalar(H) && ~isscalar(w)
    H = repmat(H, size(w));
end
if ~isequal(size(H), size(w))
    error('pointwise_id:sizeMismatch', 'H and w must have the same size (or one must be scalar).');
end
if any(w(:) < 0)
    error('pointwise_id:badFrequency', 'Frequencies must be >= 0.');
end

H = H(:);
w = w(:);

% ---- normalize and invert the prototype --------------------------------------
M = abs(H) / abs(H0);
phi = unwrap(angle(H / sign(H0)));          % rad
a = cos(phi) ./ M;
b = -sin(phi) ./ M;
one_minus_a = 1 - a;
phi_deg = rad2deg(phi);

n = numel(w);
wn = NaN(n, 1);
zeta = NaN(n, 1);
identifiable = false(n, 1);
reason = repmat({''}, n, 1);

ok = one_minus_a > 0;
wn(ok) = w(ok) ./ sqrt(one_minus_a(ok));
zeta(ok) = b(ok) ./ (2 * sqrt(one_minus_a(ok)));
identifiable(ok) = true;

for i = 1:n
    if ~ok(i)
        identifiable(i) = false;
        reason{i} = 'not reliably identifiable: 1 - a <= 0';
    elseif one_minus_a(i) < 0.05
        reason{i} = 'numerically sensitive: 1 - a < 0.05 (low frequency)';
    end
end

% ---- an ioType that is not the cart prototype: numbers stay, identification is refused ----
if ~valid
    identifiable(:) = false;
    for i = 1:n
        if ok(i)
            reason{i} = ['not reliably identifiable: ' note];
        end
    end
end

pw = struct();
pw.w = w;
pw.f_Hz = w / (2*pi);
pw.M = M;
pw.phi_deg = phi_deg;
pw.a = a;
pw.b = b;
pw.one_minus_a = one_minus_a;
pw.wn = wn;
pw.zeta = zeta;
pw.identifiable = identifiable;
pw.reason = reason;
pw.valid = valid;
pw.validity_note = note;
pw.ioType = ioType;
pw.definitions = { ...
    'M = |H| / |H0| (normalized magnitude, dimensionless)', ...
    'phi = unwrap(angle(H / sign(H0))) [rad], reported in deg; lag negative', ...
    'a = cos(phi) / M ; b = -sin(phi) / M', ...
    'Prototype: 1/(1 - r^2 + j 2 zeta r) with r = w/wn, so a = 1 - r^2 and b = 2 zeta r', ...
    'wn = w / sqrt(1 - a)   (only where 1 - a > 0; otherwise NaN and refused)', ...
    'zeta = b / (2 sqrt(1 - a))', ...
    'At phi = -90 deg: a = 0, wn = w, zeta = 1 / (2 M)'};
end
