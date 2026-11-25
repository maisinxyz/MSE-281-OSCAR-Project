function pz = poles_zeros(p, subsystem)
%POLES_ZEROS  S4.4 pole-zero map and (wn, zeta, wd) of one subsystem (handout §6-§9, plan S4.4).
%   pz = poles_zeros(p, subsystem)
%
%   States / inputs: none (linear transfer function; no ODE is integrated here).
%   Inputs:
%     p          params struct (oscar_params)
%     subsystem  one of:
%                'free'    disengaged cart, X/F:      m s^2 + c0 s + k0
%                'engaged' required engaged cart, X/Ym: kc / (m s^2 + c0 s + k0 + kc)
%                'caseC'   Case C [EXT], X/Ym_caseC:   (cm s + kc) / (m s^2 + (c0+cm) s + k0+kc)
%                'caseA'   Case A direct force, X/F (same polynomial as 'free')
%                'motor'   DC motor, Theta/U:          K / (s (tau s + 1))
%                'accel'   virtual accelerometer, Ahat/Xdd: wa^2 / (s^2 + 2 za wa s + wa^2)
%                'rc'      RC low-pass, Vf/Va:        1 / (R C s + 1)
%
%   Output pz (struct; column vectors unless noted):
%     subsystem, ioType   names as above; ioType is the frf_theory input/output pair
%     poles               complex poles s_i [rad/s], sorted by imaginary part (then real part)
%     zeros               complex zeros [rad/s]; empty when there is no zero
%     wn [rad/s]          |s_i| (natural frequency of each pole; 0 for the integrator pole)
%     zeta [-]            -Re(s_i)/|s_i|; NaN at the integrator pole (0/0)
%     wd [rad/s]          |Im(s_i)| (damped frequency; 0 for real poles)
%     num, den            transfer-function polynomials in s (highest power first), from frf_theory
%     note                text for the plot/table caption (limits, zeros, integrator, Omega/U pole)
%     label               source label, 'MODEL' (source_label.m)
%
%   Notes:
%     - Per-pole zeta = -Re/|s| is the 2nd-order formula. For a real pole it is 1 by construction and
%       is NOT the damping ratio of the system, so real poles are flagged in note.
%     - Round-off: poles with |s| below 1e-12 times the largest |s| are set to exactly 0, so the
%       integrator of the motor module is reported as 0, not 1e-17.
%     - Errors: 'poles_zeros:unknownSubsystem' for any other subsystem name.
%   Source: plan S4.4; handout §6-§9; PHYSICS_NOTES §2, §3, §5, §7, §8; reuses frf_theory.m (polynomials
%   are written there only).

subsystem = char(subsystem);
switch subsystem
    case 'free';    ioType = 'X/F';
    case 'engaged'; ioType = 'X/Ym';
    case 'caseC';   ioType = 'X/Ym_caseC';
    case 'caseA';   ioType = 'X/F';
    case 'motor';   ioType = 'Theta/U';
    case 'accel';   ioType = 'Ahat/Xdd';
    case 'rc';      ioType = 'Vf/Va';
    otherwise
        error('poles_zeros:unknownSubsystem', ...
            'Unknown subsystem "%s". Known: free, engaged, caseC, caseA, motor, accel, rc.', subsystem);
end

% polynomials come from frf_theory so they are written in exactly one place (w is irrelevant here)
F = frf_theory(p, 1, ioType);
num = F.num;
den = F.den;

r = roots(den);
r = r(:);
scale = max([1; abs(r)]);
r(abs(r) < 1e-12*scale) = 0;                   % round-off at the integrator
[~, idx] = sortrows([imag(r) real(r)]);
poles = r(idx);

z = roots(num);
zeros_out = z(:);

wn = abs(poles);
zeta = -real(poles)./wn;
zeta(wn == 0) = NaN;                           % integrator: 0/0, undefined
wd = abs(imag(poles));

pz = struct('subsystem', subsystem, 'ioType', ioType, 'poles', poles, 'zeros', zeros_out, ...
    'wn', wn, 'zeta', zeta, 'wd', wd, 'num', num, 'den', den, ...
    'note', '', 'label', source_label('MODEL'));
pz.note = make_note(p, subsystem, poles, zeros_out);
end

% =========================================================================
function note = make_note(p, subsystem, poles, zeros_out)
parts = {};
switch subsystem
    case {'free', 'caseA'}
        parts{end+1} = 'Disengaged cart (no coupling): poles of m s^2 + c0 s + k0.';
    case 'engaged'
        parts{end+1} = 'Required engaged model (cm = 0, no cable damping): no zero.';
    case 'caseC'
        if isempty(zeros_out)
            parts{end+1} = 'Case C with cm = 0: no zero.';
        else
            parts{end+1} = sprintf(['Case C zero at -kc/cm = %.4g rad/s: PO and pointwise ' ...
                'formulas assume no zero (CLAUDE.md rule 8).'], real(zeros_out(1)));
        end
    case 'motor'
        parts{end+1} = sprintf(['Theta/U has an integrator pole at 0 (zeta NaN) and the pole -1/tau = %.4g rad/s. ' ...
            'The shaft-speed transfer Omega/U has only the pole -1/tau = %.4g rad/s (no integrator).'], ...
            -1/p.mot.tau, -1/p.mot.tau);
    case 'accel'
        parts{end+1} = sprintf(['Virtual accelerometer: wn = wa = %.4g rad/s, zeta = za = %.4g ' ...
            '(sensor settings are ILLUSTRATIVE).'], p.acc.wa, p.acc.za);
    case 'rc'
        parts{end+1} = 'First-order RC low-pass: single real pole -1/(R C); no damping ratio.';
end
if any(imag(poles) == 0 & poles ~= 0)
    parts{end+1} = ['Real pole(s): the per-pole zeta = 1 by construction and is not the ' ...
        'system damping ratio.'];
end
note = strjoin(parts, ' ');
end
