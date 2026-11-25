function D = lab2_xym_points()
%LAB2_XYM_POINTS  TA Case C sweep as FRF data points, X/Ym (TA SIMULATION, not hardware; plan S4.8).
%   D = lab2_xym_points()
%
%   States: none (no ODE; this reads TA exports and fits sines).
%   Inputs: none. Reads data/lab2/partB_sweep/partB_caseC_sweep_summary.csv (load_lab2_summary('XYm'))
%           and partB_caseC_<f>Hz_raw.csv for f = 1..6 Hz (load_lab2_sim). Files are never modified.
%   Input/output pair: input ym = motor-side displacement [m], output x = cart displacement [m].
%           Gain is X/Ym in mm/mm (= m/m). NOT X/F, NOT X/U (CLAUDE.md rule 8).
%
%   Method per row:
%     - raw file exists (1..6 Hz): frf_from_timeseries (sine-cosine least squares, Lab 2 manual §9)
%       on the TA's own fit window (summary window_start_s..window_end_s). The 2 and 3 Hz exports end
%       before that window does, so there the last 5 whole cycles of the export are fitted (still steady
%       state: slowest engaged decay time 1 s, > 9 time constants before the window).
%     - no raw file (1.25, 1.5, 1.75 Hz): gain and phase copied from the TA summary, flagged
%       summary_only, never recomputed.
%
%   Output D (column vectors, one row per summary frequency, in summary order):
%     f_Hz, w_rad_s      frequency [Hz], [rad/s]
%     gain_mm_per_mm     |X/Ym| [mm/mm]
%     phase_deg          output phase relative to ym [deg], negative = lag
%     H                  complex X/Ym = gain * exp(j phase) [m/m]
%     summary_only       logical, true where copied from the summary
%     method             cellstr: 'refit, TA window a-b s' / 'refit, last 5 cycles a-b s' /
%                        'TA summary only (no raw file)'
%     fit_rel_resid      y_rms_resid / y_amp of the refit (NaN for summary-only rows)
%     io = 'X/Ym', units = 'mm/mm', label = source_label('TA_SIM'), params (TA settings from the summary)
%   Source: plan S4.3, S4.8; data/README.md (lab2/partB_sweep); Lab 2 manual §9.

S = load_lab2_summary('XYm');
root = fileparts(fileparts(mfilename('fullpath')));
n = numel(S.f_Hz);

gain = S.gain_mm_per_mm;          % summary-only rows keep these values
phase = S.phase_deg;
method = repmat({'TA summary only (no raw file)'}, n, 1);
resid = NaN(n, 1);

for i = find(~S.summary_only(:))'
    f = S.f_Hz(i);
    L = load_lab2_sim(fullfile(root, 'data', 'lab2', 'partB_sweep', sprintf('partB_caseC_%gHz_raw.csv', f)));
    if ~strcmp(L.input_name, 'ym_m')
        error('lab2_xym_points:wrongInput', 'Raw file at %g Hz is not a ym sweep (input %s).', f, L.input_name);
    end
    w0 = S.window_start_s(i);
    w1 = S.window_end_s(i);
    if w1 <= L.t_s(end) + 1e-9
        k = L.t_s >= w0 - 1e-9 & L.t_s <= w1 + 1e-9;        % the TA's own window
        method{i} = sprintf('refit, TA window %.2f-%.2f s', w0, w1);
    else
        k = L.t_s >= L.t_s(end) - 5/f - 1e-9;               % export too short: last 5 whole cycles
        method{i} = sprintf('refit, last 5 cycles %.2f-%.2f s', L.t_s(find(k, 1)), L.t_s(end));
    end
    [G, ph, fit] = frf_from_timeseries(L.t_s(k), L.ym_m(k), L.x_m(k), f);
    gain(i) = G;                                            % x[m]/ym[m] = mm/mm, no conversion
    phase(i) = ph;
    resid(i) = fit.y_rms_resid / fit.y_amp;
end

D = struct();
D.f_Hz = S.f_Hz(:);
D.w_rad_s = 2*pi*D.f_Hz;
D.gain_mm_per_mm = gain(:);
D.phase_deg = phase(:);
D.H = D.gain_mm_per_mm .* exp(1i*deg2rad(D.phase_deg));
D.summary_only = S.summary_only(:);
D.method = method;
D.fit_rel_resid = resid;
D.io = 'X/Ym';
D.units = 'mm/mm';
D.label = source_label('TA_SIM');
D.params = S.params;
end
