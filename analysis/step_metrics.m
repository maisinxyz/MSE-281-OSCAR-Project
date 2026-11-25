function sm = step_metrics(t, x, t_step, opts)
%STEP_METRICS  Step-response metrics, each reported only where it is valid (Lab 2 manual §6.1).
%   sm = step_metrics(t, x, t_step)
%   sm = step_metrics(t, x, t_step, opts)
%
%   Inputs:
%     t       [s] sample times (increasing)
%     x       response samples (any units; e.g. cart displacement [m]); a step up or down
%     t_step  [s] step onset (take it from the input column, not from the response)
%     opts    optional struct:
%               noise_frac   0.005  an overshoot must exceed this fraction of |step| to count
%               settle_frac  0.02   settling band, fraction of |step|
%               final_frac   0.05   x_final = mean of the last final_frac of the record
%
%   Definitions (also returned in sm.definitions, for the report):
%     x_initial      mean of x before t_step (x(1) if there is no pre-step sample)
%     x_final        mean of the last 5 % of the record; settled_at_end = false if that window
%                    still spans more than the settling band
%     step           x_final - x_initial; the metrics below use y = (x - x_initial)*sign(step),
%                    so a step down gives the same numbers as a step up
%     PO [%]         100 (y_peak - |step|)/|step|, only if the overshoot exceeds noise_frac*|step|
%     tp [s]         time of the largest peak after t_step
%     Td [s]         mean spacing of successive overshoot peaks (needs >= 2 peaks above the threshold)
%     zeta1          -ln(PO/100)/sqrt(pi^2 + ln^2(PO/100))            (needs PO)
%     wd1, wn1       2 pi/Td, wd1/sqrt(1 - zeta1^2)  [rad/s]          (need Td and zeta1)
%     rise_10_90 [s] first 10 % crossing -> first 90 % crossing (linear interpolation)
%     settling_2pct [s] after t_step: last time |y - |step|| > 2 % of |step| (interpolated)
%   These formulas assume a zero-free underdamped 2nd-order response. With a numerator zero
%   (e.g. Case C) PO is biased; the caller must say so (see test_caseC).
%
%   Output sm: x_initial, x_final, step, peak (in x units), PO, tp, Td, zeta1, wd1, wn1,
%     rise_10_90, settling_2pct, settled_at_end, n_peaks, applicable (struct: PO, Td, zeta),
%     reason (cell of strings), definitions (cell of strings), opts.
%   Source: Lab 2 manual §6.1; PHYSICS_NOTES §4; plan S3.6.

if nargin < 4 || isempty(opts)
    opts = struct();
end
d = struct('noise_frac', 0.005, 'settle_frac', 0.02, 'final_frac', 0.05);
fn = fieldnames(d);
for i = 1:numel(fn)
    if ~isfield(opts, fn{i}); opts.(fn{i}) = d.(fn{i}); end
end
t = t(:); x = x(:);
if numel(t) ~= numel(x) || numel(t) < 3
    error('step_metrics:badInput', 't and x must have the same length (>= 3).');
end
if ~(t_step >= t(1) && t_step < t(end))
    error('step_metrics:badStepTime', 't_step = %g s is outside the record [%g, %g] s.', t_step, t(1), t(end));
end

reason = {};
pre = t < t_step;
if any(pre)
    x_initial = mean(x(pre));
else
    x_initial = x(1);
end
nf = max(3, ceil(opts.final_frac*numel(t)));
tail = x(end-nf+1:end);
x_final = mean(tail);
step = x_final - x_initial;
if step == 0
    error('step_metrics:noStep', 'The response does not change (x_final = x_initial).');
end
S = abs(step);
settled_at_end = (max(tail) - min(tail)) <= opts.settle_frac*S;
if ~settled_at_end
    reason{end+1} = 'record ends before the response has settled: x_final is approximate';
end

post = t >= t_step;
tt = t(post);
y = (x(post) - x_initial) * sign(step);          % rises from ~0 to S

% ---- overshoot, peak time --------------------------------------------------
[ymax, imax] = max(y);
peak = x_initial + sign(step)*ymax;
tp = tt(imax) - t_step;
over = ymax - S;
applicable.PO = over > opts.noise_frac*S;
if applicable.PO
    PO = 100*over/S;
else
    PO = NaN;
    tp = NaN;
    reason{end+1} = sprintf(['PO, Td, zeta1, wn1 not applicable: no overshoot above %.1f %% of the step ' ...
        '(monotonic). A monotonic response does not prove overdamping.'], 100*opts.noise_frac);
end

% ---- damped period from successive overshoot peaks -----------------------------
[tpk, ypk] = find_peaks_simple(tt, y - S, 'minHeight', opts.noise_frac*S);
n_peaks = numel(tpk);
applicable.Td = n_peaks >= 2;
if applicable.Td
    Td = mean(diff(tpk));
    wd1 = 2*pi/Td;
else
    Td = NaN;
    wd1 = NaN;
    if applicable.PO
        reason{end+1} = sprintf(['Td, wd1, wn1 not applicable: only one peak above %.1f %% of the step ' ...
            '(need two successive peaks)'], 100*opts.noise_frac);
    end
end
if applicable.PO && n_peaks >= 1
    tp = tpk(1) - t_step;                        % refined (parabolic) peak time
end
if ~isempty(ypk) && applicable.PO
    PO = 100*ypk(1)/S;                           % refined peak height (same peak as max)
end

% ---- damping ratio and natural frequency (zero-free 2nd-order formulas) ----------
applicable.zeta = applicable.PO;
if applicable.zeta
    L = log(PO/100);
    zeta1 = -L/sqrt(pi^2 + L^2);
else
    zeta1 = NaN;
end
if applicable.zeta && applicable.Td
    wn1 = wd1/sqrt(1 - zeta1^2);
else
    wn1 = NaN;
end

% ---- rise and settling (defined for any monotonic or oscillatory step) -----------
rise_10_90 = first_cross(tt, y, 0.9*S) - first_cross(tt, y, 0.1*S);
outside = find(abs(y - S) > opts.settle_frac*S, 1, 'last');
if isempty(outside)
    settling_2pct = 0;
elseif outside == numel(y)
    settling_2pct = NaN;
    reason{end+1} = 'settling time not available: response still outside the 2 % band at the end of the record';
else
    % interpolate where |y - S| re-enters the band between samples outside and outside+1
    e1 = abs(y(outside) - S); e2 = abs(y(outside+1) - S); b = opts.settle_frac*S;
    settling_2pct = tt(outside) + (e1 - b)/(e1 - e2)*(tt(outside+1) - tt(outside)) - t_step;
end

sm = struct('x_initial', x_initial, 'x_final', x_final, 'step', step, 'peak', peak, ...
    'PO', PO, 'tp', tp, 'Td', Td, 'zeta1', zeta1, 'wd1', wd1, 'wn1', wn1, ...
    'rise_10_90', rise_10_90, 'settling_2pct', settling_2pct, 'settled_at_end', settled_at_end, ...
    'n_peaks', n_peaks, 'applicable', applicable, 'reason', {reason}, 'opts', opts);
sm.definitions = { ...
    'x_initial = mean of x before the step; x_final = mean of the last 5 % of the record', ...
    sprintf('PO = 100 (x_peak - x_final)/(x_final - x_initial), counted only above %.1f %% of the step', 100*opts.noise_frac), ...
    'Td = mean spacing of successive overshoot peaks; zeta1 = -ln(PO/100)/sqrt(pi^2 + ln^2(PO/100)); wn1 = (2 pi/Td)/sqrt(1 - zeta1^2)', ...
    'rise = time from the first 10 % crossing to the first 90 % crossing of the step', ...
    sprintf('settling = time after the step of the last exit from a +/-%g %% band around x_final', 100*opts.settle_frac), ...
    'PO-based zeta and wn assume a zero-free underdamped 2nd-order response'};
end

% =========================================================================
function tc = first_cross(t, y, level)
% First time y reaches level, linearly interpolated; NaN if never.
i = find(y >= level, 1);
if isempty(i)
    tc = NaN;
elseif i == 1
    tc = t(1);
else
    tc = t(i-1) + (level - y(i-1))/(y(i) - y(i-1))*(t(i) - t(i-1));
end
end
