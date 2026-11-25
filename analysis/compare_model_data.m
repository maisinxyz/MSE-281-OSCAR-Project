function cmp = compare_model_data(res, D, opts)
%COMPARE_MODEL_DATA  Residuals and RMSE between a simulated response and a measured/TA dataset.
%   cmp = compare_model_data(res, D)
%   cmp = compare_model_data(res, D, opts)
%
%   Inputs:
%     res   simulation result from oscar_simulate: res.t [s], res.x [m], res.label
%           (opts.model_field picks another output, e.g. 'xdd')
%     D     dataset struct with D.t_s [s], D.x_m [m] and D.label (e.g. from load_lab2_sim);
%           opts.data_field picks another column
%     opts  optional struct: model_field ('x'), data_field ('x_m'),
%           window [t1 t2] [s] (default: all data samples)
%
%   Method: the model is interpolated (linear, on its uniform ode45 output grid) onto the data
%   times; the data are never resampled or smoothed. Repeated data time stamps are allowed.
%   Every data time must lie inside the model run (else error), so no extrapolation happens.
%
%   Output cmp: t [s] (data times used), x_model, x_data [m], r_m = x_model - x_data [m]
%     (positive = model above data), rmse_m, rmse_mm, maxabs_m, maxabs_mm, n (samples),
%     model_label, data_label, fields, window.
%   Source: plan S3.7, S7.2 (adjust/evaluate residuals).

if nargin < 3 || isempty(opts)
    opts = struct();
end
if ~isfield(opts, 'model_field'); opts.model_field = 'x'; end
if ~isfield(opts, 'data_field');  opts.data_field = 'x_m'; end
if ~isfield(opts, 'window');      opts.window = [-Inf Inf]; end

t = D.t_s(:);
y = D.(opts.data_field)(:);
keep = t >= opts.window(1) & t <= opts.window(2);
t = t(keep);
y = y(keep);
tm = res.t(:);
xm = res.(opts.model_field)(:);
tol = 1e-9*max(1, abs(tm(end)));
if any(t < tm(1) - tol | t > tm(end) + tol)
    error('compare_model_data:outsideModel', ...
        'Data times [%g, %g] s fall outside the model run [%g, %g] s; simulate over the whole record.', ...
        min(t), max(t), tm(1), tm(end));
end
x_model = interp1(tm, xm, min(max(t, tm(1)), tm(end)), 'linear');
r = x_model - y;

cmp = struct('t', t, 'x_model', x_model, 'x_data', y, 'r_m', r, ...
    'rmse_m', sqrt(mean(r.^2)), 'maxabs_m', max(abs(r)), 'n', numel(t), ...
    'model_label', res.label, 'data_label', D.label, ...
    'fields', {{opts.model_field, opts.data_field}}, 'window', opts.window);
cmp.rmse_mm = unit_conv(cmp.rmse_m, 'm', 'mm');
cmp.maxabs_mm = unit_conv(cmp.maxabs_m, 'm', 'mm');
end
