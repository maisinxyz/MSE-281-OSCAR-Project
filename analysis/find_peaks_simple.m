function [tp, xp] = find_peaks_simple(t, x, varargin)
%FIND_PEAKS_SIMPLE  Positive peaks (local maxima) of a sampled trace. No toolbox needed.
%   [tp, xp] = find_peaks_simple(t, x)
%   [tp, xp] = find_peaks_simple(t, x, 'minHeight', h)
%
%   Inputs:  t [s] increasing sample times; x samples (any units)
%            minHeight  peaks at or below this value are ignored
%                       (default 1e-3 * max|x|, so ode45 round-off ripple in a
%                       decayed tail is never reported as a peak)
%   Outputs: tp [s], xp (units of x), row vectors, one entry per interior local maximum
%   Each maximum is refined with a parabola through the 3 samples around it,
%   so peak times are not limited to the grid step. Endpoints are never peaks.
%   Intended for SIMULATED traces (smooth); it does not reject measurement noise.

opt.minHeight = 1e-3 * max(abs(x));
for i = 1:2:numel(varargin)
    opt.(varargin{i}) = varargin{i+1};
end
t = t(:);
x = x(:);
i = find(x(2:end-1) > x(1:end-2) & x(2:end-1) >= x(3:end)) + 1;
i = i(x(i) > opt.minHeight);

tp = zeros(1, numel(i));
xp = zeros(1, numel(i));
for j = 1:numel(i)
    y0 = x(i(j)-1); y1 = x(i(j)); y2 = x(i(j)+1);
    h = t(i(j)+1) - t(i(j));
    den = y0 - 2*y1 + y2;
    off = 0;
    if den ~= 0
        off = 0.5*(y0 - y2)/den;                % vertex offset in steps, |off| <= 0.5
    end
    tp(j) = t(i(j)) + off*h;
    xp(j) = y1 - 0.25*(y0 - y2)*off;
end
end
