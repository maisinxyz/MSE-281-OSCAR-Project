function ov = lab1_overlay(tr, p, varargin)
%LAB1_OVERLAY  Simulate a Lab 1 free decay from its first measured peak and compare peaks (S2.6).
%   ov = lab1_overlay(tr, p)
%   ov = lab1_overlay(tr, p, 'tail', 0.15)
%
%   Inputs:  tr  one element of load_lab1_peaks().trials (offset-corrected peaks used)
%            p   params struct (disengaged free model) from oscar_params
%            tail [s] extra simulated time after the last measured peak (default 0.15)
%   Initial condition = the FIRST MEASURED PEAK: x(t1) = x1 - rest, xdot(t1) = 0.
%   (Not the release: release-to-first-peak is ~0.32 s in Figs 7-8 while Td ~ 0.24 s,
%   so the hand release was not clean.)
%   Outputs (struct ov):
%     res                     oscar_simulate result over [t1, t_last + tail]
%     t_meas_s, peaks_meas_mm measured corrected peaks
%     t_model_s, peaks_model_mm   matching model peaks (peak 1 = initial condition,
%                                 peak k = the (k-1)-th interior maximum of the simulation)
%     resid_mm  = model - measured peak height [mm];  resid_t_s = model - measured time [s]
%     zeta_meas   log decrement of the measured corrected peaks
%     zeta_model  c0 / (2 sqrt(m k0)) of p
%     ceiling_mm  sensor ceiling in corrected coordinates (41.08 mm - rest)
%     label_model, label_data   source labels

opt.tail = 0.15;
for i = 1:2:numel(varargin)
    opt.(varargin{i}) = varargin{i+1};
end
t1 = tr.t_s(1);
x0 = tr.peaks_corr_m(1);
in = make_input('free', 'x0', x0, 'v0', 0);
res = oscar_simulate(p, in, [t1, tr.t_s(end) + opt.tail]);

[tpk, xpk] = find_peaks_simple(res.t, res.x);
nMeas = numel(tr.peaks_corr_mm);
if numel(tpk) < nMeas - 1
    error('lab1_overlay:tooFewModelPeaks', ...
        'Model has %d interior peaks, need %d (model too heavily damped?).', numel(tpk), nMeas - 1);
end
ov.res = res;
ov.t_meas_s = tr.t_s;
ov.peaks_meas_mm = tr.peaks_corr_mm;
ov.t_model_s = [t1, tpk(1:nMeas-1)];
ov.peaks_model_mm = unit_conv([x0, xpk(1:nMeas-1)], 'm', 'mm');
ov.resid_mm = ov.peaks_model_mm - ov.peaks_meas_mm;
ov.resid_t_s = ov.t_model_s - ov.t_meas_s;
idm = log_decrement(tr.t_s, tr.peaks_corr_mm, p.m);
ov.zeta_meas = idm.zeta;
ov.zeta_model = p.c0 / (2*sqrt(p.m*p.k0));
ov.ceiling_mm = 41.08 - tr.rest_mm;
ov.trial = tr.label;
ov.label_model = source_label('MODEL');
ov.label_data = source_label('REAL_OSCAR7');
end
