function L1 = load_lab1_peaks()
%LOAD_LAB1_PEAKS  Lab 1 peak readings (REAL OSCAR 7, hand-transcribed) with offset correction and flags.
%   L1 = load_lab1_peaks()
%   Reads data/lab1/lab1_peaks_transcribed.csv (unchanged) and returns:
%     L1.trials(i)  struct array, one per trial, fields:
%        label, part, load_kg [kg] (load only, cart mass NOT included), springs ('small'|'medium'),
%        peaks_raw_mm  raw sensor peaks, measured from sensor zero    [mm]
%        t_s           peak times                                     [s]
%        rest_mm       settled/rest reading (ys)                      [mm]
%        peaks_corr_mm offset-corrected peaks = raw - rest            [mm]
%        peaks_corr_m  same in SI (via unit_conv)                     [m]
%        clipped       true when the first peak is 41.08 mm (apparent sensor ceiling)
%        rest_approx   true when the caption gives ys as approximate
%        Td_caption_s  caption period when one exists (B2, D1, D2), else NaN
%        note          where the numbers came from
%     L1.D2_alt      the CSV's D2 row (50.00 / 36.32 mm at 5.10 / 5.34 s), flagged
%                    'Appendix 4 only, rejected' (decision D6)
%     L1.caption_Td_s   struct of caption periods (B2 0.2405 s, D1 0.2420 s, D2 0.23725 s mean)
%     L1.t_resolution_s 0.005 s timing resolution of the transcribed peaks
%     L1.clip_level_mm  41.08
%     L1.label          source_label('REAL_OSCAR7'); L1.file, L1.units
%
%   D2 uses the Fig 9 scope-trace values (decision D6, Nov 23): peaks 38.58 / 22.95 /
%   14.336 mm at about 12.47 / 12.71 / 12.9568 s, rest 7.6 mm, mean Td 0.23725 s.
%   Source: data/README.md (lab1), IMPLEMENTATION_PLAN.md S1.4.

root = fileparts(fileparts(mfilename('fullpath')));
file = fullfile(root, 'data', 'lab1', 'lab1_peaks_transcribed.csv');
T = readtable(file, 'CommentStyle', '#', 'Delimiter', ',', 'TextType', 'char');

clipLevel = 41.08;
captionTd = struct('B2', 0.2405, 'D1', 0.2420, 'D2', 0.23725);

n = height(T);
trials = repmat(struct('label', '', 'part', '', 'load_kg', NaN, 'springs', '', ...
    'peaks_raw_mm', [], 't_s', [], 'rest_mm', NaN, 'peaks_corr_mm', [], 'peaks_corr_m', [], ...
    'clipped', false, 'rest_approx', false, 'Td_caption_s', NaN, 'note', ''), n, 1);
for i = 1:n
    tr = trials(i);
    tr.label = T.trial_label{i};
    tr.part = T.part{i};
    tr.load_kg = T.load_mass_kg(i);
    tr.springs = T.springs{i};
    tr.note = T.source_note{i};
    if strcmp(tr.label, 'D2')
        % Decision D6: Fig 9 trace values replace the Appendix 4 row.
        L1.D2_alt = struct('peaks_raw_mm', [T.x1_raw_mm(i) T.x2_raw_mm(i)], ...
            't_s', [T.t1_s(i) T.t2_s(i)], 'rest_mm', T.rest_level_mm(i), ...
            'flag', ['Appendix 4 only, rejected (D6): exceeds the 41.08 mm ceiling and ' ...
                     'conflicts with the Fig 9 trace'], 'note', tr.note);
        tr.peaks_raw_mm = [38.58 22.95 14.336];
        tr.t_s = [12.47 12.71 12.9568];
        tr.rest_mm = 7.6;
        tr.note = ['Fig 9 scope trace (Lab 1 report p. 18), decision D6; ' ...
                   'first two times approximate (~), mean Td 0.23725 s from caption'];
    else
        tr.peaks_raw_mm = [T.x1_raw_mm(i) T.x2_raw_mm(i)];
        tr.t_s = [T.t1_s(i) T.t2_s(i)];
        tr.rest_mm = T.rest_level_mm(i);
    end
    tr.peaks_corr_mm = tr.peaks_raw_mm - tr.rest_mm;
    tr.peaks_corr_m = unit_conv(tr.peaks_corr_mm, 'mm', 'm');
    tr.clipped = abs(tr.peaks_raw_mm(1) - clipLevel) < 1e-9;
    tr.rest_approx = contains(T.source_note{i}, 'approx');
    if isfield(captionTd, tr.label)
        tr.Td_caption_s = captionTd.(tr.label);
    end
    trials(i) = tr;
end

L1.trials = trials;
L1.caption_Td_s = captionTd;
L1.t_resolution_s = 0.005;
L1.clip_level_mm = clipLevel;
L1.label = source_label('REAL_OSCAR7');
L1.file = file;
L1.units = struct('peaks_raw_mm', 'mm', 'peaks_corr_mm', 'mm', 'peaks_corr_m', 'm', ...
    't_s', 's', 'rest_mm', 'mm', 'load_kg', 'kg');
L1 = orderfields(L1);
end
