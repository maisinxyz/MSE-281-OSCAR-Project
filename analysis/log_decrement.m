function id = log_decrement(tp, xp, m, varargin)
%LOG_DECREMENT  Free-decay identification from consecutive positive peaks (handout §5, Lab 2 manual §7).
%   id = log_decrement(tp, xp, m)
%   id = log_decrement(tp, xp, m, 'clipped', true)
%
%   Inputs:  tp [s]  times of n+1 CONSECUTIVE positive peaks (one period apart)
%            xp      peak amplitudes MEASURED FROM REST (offset-corrected), any length unit
%            m [kg]  total moving mass, or [] to skip k and c
%            'clipped'  true if the first peak hit the sensor ceiling (flagged, still computed)
%   Outputs (struct id):
%            n_peaks, n_cycles = n
%            Td [s]       = (tp(end) - tp(1)) / n
%            wd [rad/s]   = 2*pi / Td
%            delta [-]    = (1/n) ln(xp(1)/xp(end))        n-cycle form
%            zeta [-]     = delta / sqrt(4*pi^2 + delta^2)
%            wn [rad/s]   = wd / sqrt(1 - zeta^2)
%            k [N/m]      = m wn^2,   c [N*s/m] = 2 m zeta wn   (NaN without m)
%            valid, reason ('' when valid), warnings (cellstr)
%   Refusals (valid = false, numbers NaN):
%            'not reliably identifiable: fewer than 2 peaks'
%            'not reliably identifiable: non-decaying peaks'
%   Caveat: with dry friction the decay is not exponential, so zeta depends on amplitude
%   (handout §5). This function reports one viscous-equivalent value per peak set.

opt.clipped = false;
for i = 1:2:numel(varargin)
    opt.(varargin{i}) = varargin{i+1};
end
tp = tp(:)';
xp = xp(:)';
n = numel(xp) - 1;

id = struct('n_peaks', numel(xp), 'n_cycles', max(n, 0), 'Td', NaN, 'wd', NaN, 'delta', NaN, ...
    'zeta', NaN, 'wn', NaN, 'k', NaN, 'c', NaN, 'valid', false, 'reason', '', 'warnings', {{}}, ...
    'units', struct('Td', 's', 'wd', 'rad/s', 'wn', 'rad/s', 'k', 'N/m', 'c', 'N*s/m'));

if n < 1
    id.reason = 'not reliably identifiable: fewer than 2 peaks';
    return
end
if any(xp <= 0) || any(diff(xp) >= 0)
    id.reason = ['not reliably identifiable: non-decaying peaks ' ...
        '(each peak must be smaller than the one before and measured from rest)'];
    return
end

id.Td = (tp(end) - tp(1)) / n;
id.wd = 2*pi / id.Td;
id.delta = log(xp(1)/xp(end)) / n;
id.zeta = id.delta / sqrt(4*pi^2 + id.delta^2);
id.wn = id.wd / sqrt(1 - id.zeta^2);
if ~isempty(m) && isfinite(m)
    id.k = m * id.wn^2;
    id.c = 2 * m * id.zeta * id.wn;
end
id.valid = true;
if opt.clipped
    id.warnings{end+1} = ['first peak clipped at the sensor ceiling: true first amplitude ' ...
        'was larger, so zeta is biased low and t1 is uncertain'];
end
end
