function S = load_lab2_summary(which)
%LOAD_LAB2_SUMMARY  TA simulation FRF summaries (TA SIMULATION, not hardware).
%   S = load_lab2_summary('XYm')   Case C sweep, X/Ym in mm/mm (data/lab2/partB_sweep/partB_caseC_sweep_summary.csv)
%   S = load_lab2_summary('XF')    force sweep, X/F in mm/N (data/lab2/partB_force_sweep_XF/xf_sweep_summary_transcribed.csv)
%   There is NO X/U (PWM) summary: 'XU' raises load_lab2_summary:notAvailable.
%
%   Common output fields:
%     io            'X/Ym' or 'X/F' (the input is named; never mix the two)
%     f_Hz, w_rad_s frequencies (column vectors)
%     phase_deg     output phase relative to the input, unwrapped, negative = lag
%     delay_s       equivalent signed delay
%     summary_only  true where no raw waveform exists (never recompute those points)
%     n, label = source_label('TA_SIM'), file, params
%   'XYm' adds: gain_mm_per_mm, gain (= same, m/m), input_amplitude_m, fit_residual,
%               duplicate_block_matches, window_start_s / window_end_s [s] and window_samples
%               (the TA's fit window; the raw 2 and 3 Hz exports end before their window does)
%   'XF'  adds: gain_mm_per_N, gain_m_per_N (SI, via unit_conv), X_mm, Fa_N
%
%   Note on the X/Ym file: it starts with a header and three rows (1, 1.25, 1.5 Hz),
%   then REPEATS the header followed by all nine rows. The loader keeps the block after
%   the last header and checks the leading rows equal their repeats.
%   Source: data/README.md, IMPLEMENTATION_PLAN.md S1.4, decision D10.

root = fileparts(fileparts(mfilename('fullpath')));
switch upper(char(which))
    case 'XYM'
        file = fullfile(root, 'data', 'lab2', 'partB_sweep', 'partB_caseC_sweep_summary.csv');
        [hdr, blocks] = read_blocks(file);
        T = blocks{end};
        S.io = 'X/Ym';
        S.f_Hz = T.frequency_Hz;
        S.gain_mm_per_mm = T.gain;
        S.gain = unit_conv(T.gain, 'mm/mm', 'm/m');
        S.phase_deg = T.unwrapped_phase_deg;
        S.delay_s = T.equivalent_signed_delay_s;
        S.input_amplitude_m = T.input_amplitude_SI(1);
        S.fit_residual = T.fit_relative_RMS_residual;
        S.window_start_s = T.window_start_s;        % the TA's sine-fit window [s] (for reproducing the fit)
        S.window_end_s = T.window_end_s;
        S.window_samples = T.samples;
        S.summary_only = ismember(S.f_Hz, [1.25 1.5 1.75]);
        S.params = struct('m_kg', T.mass_kg(1), 'km_N_m', T.k1_or_km_N_m(1), ...
            'k0_N_m', T.k2_or_k0_N_m(1), 'c0_N_s_m', T.c_or_c0_N_s_m(1), 'cm_N_s_m', T.cm_N_s_m(1));
        % leading block must equal the matching rows of the final block
        ok = true;
        for b = 1:numel(blocks) - 1
            B = blocks{b};
            [tf, loc] = ismember(B.frequency_Hz, S.f_Hz);
            ok = ok && all(tf) && isequal(B.gain, T.gain(loc)) && ...
                isequal(B.unwrapped_phase_deg, T.unwrapped_phase_deg(loc));
        end
        S.duplicate_block_matches = ok;
        S.header = hdr;
    case 'XF'
        file = fullfile(root, 'data', 'lab2', 'partB_force_sweep_XF', 'xf_sweep_summary_transcribed.csv');
        T = readtable(file, 'CommentStyle', '#', 'Delimiter', ',', 'TextType', 'char');
        S.io = 'X/F';
        S.f_Hz = T.frequency_Hz;
        S.gain_mm_per_N = T.gain_mm_per_N;
        S.gain_m_per_N = unit_conv(T.gain_mm_per_N, 'mm/N', 'm/N');
        S.X_mm = T.X_mm;
        S.Fa_N = T.force_amplitude_N;
        S.phase_deg = T.phase_deg;
        S.delay_s = T.delay_s;
        S.summary_only = true(height(T), 1);        % raw runs 18-25 not available
        S.params = struct('m_kg', 1, 'k_N_m', 80, 'c_N_s_m', 4, 'Fa_N', T.force_amplitude_N(1));
    case 'XU'
        error('load_lab2_summary:notAvailable', ...
            'X/U is not available: no PWM data in the TA simulation adaptation (decision D3).');
    otherwise
        error('load_lab2_summary:unknown', 'Unknown summary "%s" (use ''XYm'' or ''XF'').', which);
end
S.w_rad_s = unit_conv(S.f_Hz, 'Hz', 'rad/s');
S.n = numel(S.f_Hz);
S.label = source_label('TA_SIM');
S.file = file;
end

% =========================================================================
function [hdr, blocks] = read_blocks(file)
% Split a CSV whose header line may repeat into blocks of rows (one table per header).
lines = readlines(file, 'EmptyLineRule', 'skip');
isHdr = startsWith(lines, '"data_source"');
hIdx = find(isHdr);
hdr = strrep(split(lines(hIdx(1)), ','), '"', '');
blocks = cell(numel(hIdx), 1);
for b = 1:numel(hIdx)
    last = numel(lines);
    if b < numel(hIdx); last = hIdx(b+1) - 1; end
    rows = lines(hIdx(b)+1:last);
    cells = strrep(split(rows, ','), '"', '');
    if isrow(cells) && isscalar(rows)
        cells = reshape(cells, 1, []);
    end
    T = table();
    for c = 1:numel(hdr)
        col = cells(:, c);
        num = str2double(col);
        if all(~isnan(num))
            T.(hdr(c)) = num;
        else
            T.(hdr(c)) = cellstr(col);
        end
    end
    blocks{b} = T;
end
end
