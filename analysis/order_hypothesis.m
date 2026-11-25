function oh = order_hypothesis(p, ioType, opts)
%ORDER_HYPOTHESIS  S4.7 likely-order hypothesis from FRF slope, phase and pole/zero counts (handout §8).
%   oh = order_hypothesis(p, ioType)            theory form (model FRF, counts from the model)
%   oh = order_hypothesis(p, ioType, opts)
%   oh = order_hypothesis(d, [], opts)          data form (measured / simulated FRF points)
%
%   Idea: far above every pole and zero, a transfer function with np poles and nz zeros falls as
%   -20 (np - nz) dB/decade, and its phase tends to -90 (np - nz) deg. So the high-frequency slope is
%   evidence for the *excess* of poles over zeros, not for np itself. A numerator zero makes the
%   phase dip and recover (Case C), so the phase range alone must not be used to read off the order.
%
%   Inputs (theory form):
%     p       params struct (oscar_params)
%     ioType  'X/F' | 'X/Ym' | 'X/Ym_caseC' | 'Omega/U' | 'Theta/U' | 'Ahat/Xdd' | 'Vf/Va'
%             (frf_theory names; 'normalized' and 'Vf/Xdd' are refused with
%             'order_hypothesis:unsupportedIoType'; there is no X/U: frf_theory errors, CLAUDE.md rule 8).
%             Mapping to poles_zeros subsystems: X/F -> 'free' (frf_theory's X/F is always the
%             disengaged polynomial 1/(m s^2 + c0 s + k0), also when p.engaged is true, and 'free' and
%             'caseA' share it), X/Ym -> 'engaged', X/Ym_caseC -> 'caseC', Omega/U and Theta/U -> 'motor'
%             (Omega/U drops the integrator pole, as in frf_theory), Ahat/Xdd -> 'accel', Vf/Va -> 'rc'.
%     opts    optional struct:
%               w         [rad/s] frequency grid, increasing, > 0. Default: 400 log-spaced points from
%                         2 decades below to 2 decades above the characteristic frequency wc = the largest
%                         |pole| or |zero| of the model (so every pole and zero sits inside the grid
%                         with the top decade beyond them). The top/bottom decade = the last/first decade of w.
%               dip_deg   10   phase counts as "dips and recovers" if the end is above the minimum by more
%                         than this [deg]
%               slope_tol 3    [dB/dec] allowed gap between the fitted hf slope and -20 (np - nz)
%
%   Inputs (data form): d struct with
%     w       [rad/s] frequencies (> 0, at least 2 points)
%     H       complex FRF values at w (units of the named ioType; only |H| and angle(H) are used)
%     ioType  name of the I/O pair (char; only used in the text, default 'unspecified')
%     label   optional source label (default 'DATA (source label not supplied)')
%   Second argument must be [] (or omitted). Pole/zero counts are NOT knowable from data:
%   n_poles, n_zeros and n_integrators are NaN. The slope fits need the points to span at least one
%   decade (max(w)/min(w) >= 10) with >= 2 points in each fitted decade; otherwise the slopes are NaN
%   and the hypothesis says "not reliably identifiable" with the reason. The data phase is
%   unwrap(angle(H)) in point order of increasing w, so dense sampling is assumed.
%
%   Output oh (struct):
%     hypothesis        text, e.g. 'two poles and no zeros: two-pole model plausible ...' or
%                       'two poles and one zero; don't infer order from phase alone ...'
%     evidence          cell of strings with the numbers (slopes dB/dec, phase deg, Hz, counts)
%     limitations       cell of strings (zeros, integrators, friction/nonlinearity, bandwidth, I/O choice)
%     slope_hf_dB_dec   least-squares slope of 20 log10|H| against log10 w over the top decade [dB/dec]
%     slope_lf_dB_dec   same over the bottom decade [dB/dec]
%     phase_start_deg   phase at the first grid/data point [deg] (not DC: grid starts at w(1))
%     phase_min_deg     minimum phase [deg], f_phase_min_Hz its frequency [Hz]
%     phase_end_deg     phase at the last grid/data point [deg]
%       (theory phase comes from frf_theory, which never wraps; lag is negative)
%     n_poles, n_zeros, n_integrators   counts from poles_zeros (integrators are poles at 0 and are
%                       included in n_poles); NaN for data
%     ioType, label     the I/O pair and the source label ('MODEL' for theory)
%
%   No ODE is integrated here; theory numbers reuse frf_theory.m and poles_zeros.m.
%   Source: handout §8; plan S4.7; PHYSICS_NOTES §5, §7 (Case C zero), §8; CLAUDE.md rules 7, 8.

if nargin < 2, ioType = []; end
if nargin < 3 || isempty(opts), opts = struct(); end
dflt = struct('dip_deg', 10, 'slope_tol', 3, 'n', 400);
fn = fieldnames(dflt);
for i = 1:numel(fn)
    if ~isfield(opts, fn{i}) || isempty(opts.(fn{i})), opts.(fn{i}) = dflt.(fn{i}); end
end

isData = isstruct(p) && isfield(p, 'H') && isfield(p, 'w');   % a params struct has neither field
if isData
    if ~isempty(ioType)
        error('order_hypothesis:badArgs', 'Data form is order_hypothesis(struct(w,H,ioType), [], opts).');
    end
    d = p;
    [w, H, ioName, label] = read_data(d);
    ph = rad2deg(unwrap(angle(H)));
    magdB = 20*log10(abs(H));
    f = w/(2*pi);
    npoles = NaN; nzeros = NaN; nint = NaN;
else
    ioType = char(ioType);
    sub = map_subsystem(p, ioType);
    pz = poles_zeros(p, sub);
    if strcmp(ioType, 'Omega/U')            % frf_theory's Omega/U has no integrator: drop that pole
        pz.poles = pz.poles(pz.poles ~= 0);
    end
    wnz = abs([pz.poles(:); pz.zeros(:)]);
    wc = max(wnz(wnz > 0));
    if isfield(opts, 'w') && ~isempty(opts.w)
        w = opts.w(:);
    else
        w = logspace(log10(wc) - 2, log10(wc) + 2, opts.n)';
    end
    F = frf_theory(p, w, ioType);           % errors for an unknown ioType (e.g. X/U)
    H = F.H; ph = F.phase_deg; magdB = 20*log10(F.mag); f = F.f;
    npoles = numel(pz.poles); nzeros = numel(pz.zeros); nint = sum(pz.poles == 0);
    ioName = ioType; label = F.label;
end

% ---- fitted slopes over the top / bottom decade -------------------------
span = w(end)/w(1);
[slope_hf, nhf] = decade_slope(w, magdB, 'top', span);
[slope_lf, nlf] = decade_slope(w, magdB, 'bottom', span);

[phmin, k] = min(ph);
ph_start = ph(1); ph_end = ph(end);
f_min = f(k);
dips = (ph_end - phmin) > opts.dip_deg;    % dips below the end value and recovers

% ---- evidence ------------------------------------------------------------
ev = {};
ev{end+1} = sprintf('Frequency range used: %.4g to %.4g rad/s (%.4g to %.4g Hz), %d points, span %.3g decades.', ...
    w(1), w(end), w(1)/(2*pi), w(end)/(2*pi), numel(w), log10(span));
ev{end+1} = sprintf('High-frequency slope (top decade, %d points): %s dB/dec.', nhf, numstr(slope_hf, '%.2f'));
ev{end+1} = sprintf('Low-frequency slope (bottom decade, %d points): %s dB/dec.', nlf, numstr(slope_lf, '%.2f'));
ev{end+1} = sprintf('Phase: start %.1f deg, minimum %.1f deg at %.4g Hz, end %.1f deg.', ph_start, phmin, f_min, ph_end);
if isData
    ev{end+1} = 'Pole and zero counts: unknown (data only).';
else
    ev{end+1} = sprintf('Model has %d poles (%d integrator), %d zero(s); expected hf slope -20 (np - nz) = %d dB/dec.', ...
        npoles, nint, nzeros, -20*(npoles - nzeros));
    if nint > 0
        ev{end+1} = sprintf(['Integrator (pole at 0): low-frequency slope -20 dB/dec expected (fitted %s) and ' ...
            'phase starting at -90 deg (grid start %.1f deg).'], numstr(slope_lf, '%.1f'), ph_start);
    end
end

% ---- hypothesis ----------------------------------------------------------
dipMsg = sprintf(['the phase dips to %.1f deg (at %.4g Hz) and recovers to %.1f deg, which a numerator zero ' ...
    'does; don''t infer order from phase alone'], phmin, f_min, ph_end);
if isnan(slope_hf)
    hyp = sprintf(['not reliably identifiable: the %s data do not give a high-frequency slope ' ...
        '(%s).'], ioName, slope_reason(span, nhf));
elseif isData
    nr = -slope_hf/20;                      % net pole excess implied by the slope
    if abs(nr - round(nr)) > 0.25 || round(nr) < 0 || round(nr) > 6
        hyp = sprintf(['not reliably identifiable: the fitted slope %.1f dB/dec is not close to a multiple of ' ...
            '-20 dB/dec, so the pole excess cannot be read off; counts are unknown from data.'], slope_hf);
    else
        nr = round(nr);
        if dips && nr == 1
            hyp = sprintf(['pole excess of one from the slope (%.1f dB/dec), but %s; e.g. two poles and one zero ' ...
                'would show this (counts not identifiable from data).'], slope_hf, dipMsg);
        elseif dips
            hyp = sprintf('pole excess of %s from the slope (%.1f dB/dec), but %s.', numword(nr), slope_hf, dipMsg);
        elseif nr == 2
            hyp = sprintf(['pole excess of two from the slope (%.1f dB/dec), phase to %.1f deg: consistent with a ' ...
                'two-pole model without zero, but the number of poles and zeros is not identifiable from data.'], ...
                slope_hf, ph_end);
        else
            hyp = sprintf(['pole excess of %s from the slope (%.1f dB/dec), phase to %.1f deg; the number of ' ...
                'poles and zeros is not identifiable from data.'], numword(nr), slope_hf, ph_end);
        end
    end
else
    cnt = sprintf('%s and %s', polestr(npoles), zerostr(nzeros));
    expSlope = -20*(npoles - nzeros);
    if abs(slope_hf - expSlope) > opts.slope_tol
        match = sprintf(['; but the fitted hf slope %.1f dB/dec differs from -20 (np - nz) = %d dB/dec by more than ' ...
            '%g dB/dec: the grid does not reach the asymptote, so the slope is not evidence here'], ...
            slope_hf, expSlope, opts.slope_tol);
    else
        match = sprintf('; the fitted hf slope %.1f dB/dec matches -20 (np - nz) = %d dB/dec', slope_hf, expSlope);
    end
    if dips
        hyp = sprintf('%s; don''t infer order from phase alone: %s%s.', cnt, strrep(dipMsg, ...
            '; don''t infer order from phase alone', ''), match);
    elseif npoles - nzeros == 2 && nzeros == 0
        hyp = sprintf('%s: two-pole model plausible%s.', cnt, match);
    else
        hyp = sprintf('%s: %s-pole model%s.', cnt, numword(npoles), match);
    end
end

% ---- limitations ---------------------------------------------------------
lim = {};
lim{end+1} = ['Zeros: the high-frequency slope gives only poles minus zeros; a numerator zero (Case C, -kc/cm) ' ...
    'bends the magnitude and makes the phase dip and recover, so order must not be read from the phase range alone.'];
lim{end+1} = ['Integrators: a pole at 0 shows as a -20 dB/dec low-frequency slope and a -90 deg phase start ' ...
    '(Theta/U); it is a pole, not a lightly damped resonance.'];
lim{end+1} = ['Friction and nonlinearity are not in a linear FRF: dry (Coulomb) friction is amplitude dependent ' ...
    'and has no transfer function; only the equivalent viscous damping appears here.'];
lim{end+1} = sprintf(['Finite bandwidth: slopes are fitted only over %.4g to %.4g rad/s; poles or zeros outside ' ...
    'that range, or an asymptote not yet reached, are invisible.'], w(1), w(end));
lim{end+1} = sprintf(['I/O choice: this applies to %s only. X/U (PWM to displacement), X/F (force to ' ...
    'displacement) and X/Ym (motor-side displacement to cart) have different units and gains and are never mixed.'], ioName);
if isData
    lim{end+1} = ['Pole and zero counts come from the model, not from data: n_poles, n_zeros and n_integrators ' ...
        'are NaN and the data can only support a pole excess (poles - zeros).'];
    if isnan(slope_hf) || isnan(slope_lf)
        lim{end+1} = sprintf(['Slope fit refused where the points span less than one decade or have fewer than ' ...
            'two points in the fitted decade (span %.3g decades, %d points in the top decade, %d in the bottom).'], ...
            log10(span), nhf, nlf);
    end
elseif strcmp(ioType, 'X/F') && isfield(p, 'engaged') && p.engaged
    lim{end+1} = ['p.engaged is true but X/F here is the disengaged Case A polynomial 1/(m s^2 + c0 s + k0) ' ...
        '(as in frf_theory); the engaged cart has the coupling kc in its stiffness (use X/Ym).'];
end

oh = struct('hypothesis', hyp, 'evidence', {ev}, 'limitations', {lim}, ...
    'slope_hf_dB_dec', slope_hf, 'slope_lf_dB_dec', slope_lf, ...
    'phase_start_deg', ph_start, 'phase_min_deg', phmin, 'phase_end_deg', ph_end, ...
    'f_phase_min_Hz', f_min, 'n_poles', npoles, 'n_zeros', nzeros, 'n_integrators', nint, ...
    'ioType', ioName, 'label', label);
end

% =========================================================================
function sub = map_subsystem(p, ioType) %#ok<INUSL>
switch ioType
    case 'X/F';        sub = 'free';        % frf_theory's X/F is the disengaged polynomial for any p.engaged
    case 'X/Ym';       sub = 'engaged';
    case 'X/Ym_caseC'; sub = 'caseC';
    case {'Omega/U', 'Theta/U'}; sub = 'motor';
    case 'Ahat/Xdd';   sub = 'accel';
    case 'Vf/Va';      sub = 'rc';
    case {'normalized', 'Vf/Xdd'}
        error('order_hypothesis:unsupportedIoType', ...
            '"%s" has no single poles_zeros subsystem. Use one of X/F, X/Ym, X/Ym_caseC, Omega/U, Theta/U, Ahat/Xdd, Vf/Va.', ioType);
    otherwise
        frf_theory(p, 1, ioType);            % raises frf_theory:unknownIoType for X/U etc.
        error('order_hypothesis:unsupportedIoType', 'Unsupported ioType "%s".', ioType);
end
end

function [w, H, ioName, label] = read_data(d)
w = d.w(:); H = d.H(:);
if numel(w) ~= numel(H) || numel(w) < 2 || any(~isfinite(w)) || any(w <= 0) || any(~isfinite(H))
    error('order_hypothesis:badData', 'w and H must be finite, same length, at least 2 points, w > 0.');
end
[w, i] = sort(w); H = H(i);
ioName = 'unspecified';
if isfield(d, 'ioType') && ~isempty(d.ioType), ioName = char(d.ioType); end
label = 'DATA (source label not supplied)';
if isfield(d, 'label') && ~isempty(d.label), label = char(d.label); end
end

function [s, n] = decade_slope(w, magdB, which, span)
% least-squares slope of magdB vs log10 w over the top or bottom decade of w; NaN if < 1 decade or < 2 points
s = NaN; n = 0;
if span < 10*(1 - 1e-9), return, end
if strcmp(which, 'top')
    idx = w >= w(end)/10*(1 - 1e-9);
else
    idx = w <= w(1)*10*(1 + 1e-9);
end
n = sum(idx);
if n < 2, return, end
c = polyfit(log10(w(idx)), magdB(idx), 1);
s = c(1);
end

function r = slope_reason(span, nhf)
if span < 10*(1 - 1e-9)
    r = sprintf('the points span only %.3g decades, less than one', log10(span));
else
    r = sprintf('only %d point(s) in the top decade, need at least 2', nhf);
end
end

function s = numstr(x, fmt)
if isnan(x), s = 'n/a'; else, s = sprintf(fmt, x); end
end

function s = polestr(n)
if n == 1, s = 'one pole'; else, s = [numword(n) ' poles']; end
end

function s = zerostr(n)
if n == 0, s = 'no zeros'; elseif n == 1, s = 'one zero'; else, s = [numword(n) ' zeros']; end
end

function s = numword(n)
words = {'zero', 'one', 'two', 'three', 'four', 'five', 'six'};
if n >= 0 && n <= 6 && n == round(n), s = words{n+1}; else, s = sprintf('%g', n); end
end
