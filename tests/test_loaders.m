function tests = test_loaders
%TEST_LOADERS  S1.4 verify: row counts, SI units, flags, D2 = Fig 9, X/F file 8 rows.
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

% ---------------- Lab 1 ----------------
function testLab1Trials(tc)
L1 = load_lab1_peaks();
tc.verifyEqual(numel(L1.trials), 6);
tc.verifyEqual({L1.trials.label}, {'A1_C1', 'A2', 'A3', 'B2', 'D1', 'D2'});
tc.verifyEqual(L1.label, source_label('REAL_OSCAR7'));
tc.verifyEqual(L1.t_resolution_s, 0.005);
tc.verifyEqual(L1.caption_Td_s.B2, 0.2405);
tc.verifyEqual(L1.caption_Td_s.D1, 0.2420);
end

function testLab1OffsetCorrection(tc)
L1 = load_lab1_peaks();
B2 = L1.trials(strcmp({L1.trials.label}, 'B2'));
tc.verifyEqual(B2.peaks_raw_mm, [20.75 12.5]);
tc.verifyEqual(B2.peaks_corr_mm, [12.35 4.1], 'AbsTol', 1e-12);
tc.verifyEqual(B2.peaks_corr_m, [12.35 4.1]*1e-3, 'AbsTol', 1e-15);   % SI
tc.verifyEqual(B2.t_s, [2.97 3.21]);
tc.verifyEqual(B2.load_kg, 1.2);
tc.verifyEqual(B2.springs, 'medium');
end

function testLab1Flags(tc)
L1 = load_lab1_peaks();
lab = {L1.trials.label};
clipped = [L1.trials.clipped];
tc.verifyEqual(lab(clipped), {'A1_C1', 'A2', 'A3'});          % first peak 41.08 mm
approx = [L1.trials.rest_approx];
tc.verifyEqual(lab(approx), {'A3', 'B2', 'D1'});              % "ys approx" in source note
end

function testLab1D2UsesFig9(tc)
L1 = load_lab1_peaks();
D2 = L1.trials(strcmp({L1.trials.label}, 'D2'));
tc.verifyEqual(D2.peaks_raw_mm, [38.58 22.95 14.336]);
tc.verifyEqual(D2.t_s, [12.47 12.71 12.9568]);
tc.verifyEqual(D2.rest_mm, 7.6);
tc.verifyEqual(D2.peaks_corr_mm, [30.98 15.35 6.736], 'AbsTol', 1e-12);
tc.verifyEqual(D2.Td_caption_s, 0.23725);
tc.verifyFalse(D2.clipped);
tc.verifySubstring(D2.note, 'Fig 9');
% rejected CSV row is kept, flagged
tc.verifyEqual(L1.D2_alt.peaks_raw_mm, [50.00 36.32]);
tc.verifyEqual(L1.D2_alt.t_s, [5.10 5.34]);
tc.verifySubstring(L1.D2_alt.flag, 'Appendix 4 only, rejected');
end

% ---------------- Lab 2 raw (TA simulation) ----------------
function testLab2PartA(tc)
root = fileparts(fileparts(mfilename('fullpath')));
f1 = fullfile(root, 'data', 'lab2', 'partA_step', 'partA_step_trial1_c4.csv');
f2 = fullfile(root, 'data', 'lab2', 'partA_step', 'partA_step_trial2_c20.csv');
L = load_lab2_sim(f1);
tc.verifyEqual(L.n, 11038);
tc.verifyEqual(numel(L.t_s), 11038);
tc.verifyEqual(L.input_name, 'F_N');
tc.verifyTrue(isfield(L, 'F_N') && ~isfield(L, 'ym_m'));
tc.verifyEqual(max(L.F_N), 4);
tc.verifyEqual(L.params.step_onset_s, 1);
tc.verifyEqual(L.params.m_kg, 1);
tc.verifyEqual(L.params.k_total_N_m, 80);
tc.verifyEqual(L.params.c_N_s_m, 4);
tc.verifyEqual(L.data_source, 'idealized_simulation_not_OSCAR');
tc.verifyEqual(L.label, source_label('TA_SIM'));
tc.verifyFalse(L.dry_friction_enabled);
% SI: static deflection F0/k = 50 mm = 0.05 m; trial 1 overshoots to about 74 mm
tc.verifyGreaterThan(max(L.x_m), 0.07);
tc.verifyLessThan(max(L.x_m), 0.08);
tc.verifyEqual(numel(L.xdd_true_TA), L.n);
L2 = load_lab2_sim(f2);
tc.verifyEqual(L2.n, 9020);
tc.verifyEqual(L2.params.c_N_s_m, 20);
end

function testLab2PartBRaw(tc)
root = fileparts(fileparts(mfilename('fullpath')));
f = fullfile(root, 'data', 'lab2', 'partB_sweep', 'partB_caseC_2Hz_raw.csv');
L = load_lab2_sim(f);
tc.verifyEqual(L.input_name, 'ym_m');
tc.verifyTrue(isfield(L, 'ym_m') && isfield(L, 'dym_m_s') && ~isfield(L, 'F_N'));
tc.verifyEqual(max(abs(L.ym_m)), 0.010, 'RelTol', 1e-6);      % A = 10 mm, in metres
tc.verifyEqual(L.params.frequency_Hz, 2);
tc.verifyEqual([L.params.km_N_m L.params.k0_N_m L.params.c0_N_s_m L.params.cm_N_s_m], [40 40 0.8 1.2]);
end

% ---------------- Lab 2 summaries ----------------
function testSummaryXYm(tc)
S = load_lab2_summary('XYm');
tc.verifyEqual(S.n, 9);
tc.verifyEqual(S.f_Hz', [1 1.25 1.5 1.75 2 3 4 5 6]);
tc.verifyEqual(S.f_Hz(S.summary_only)', [1.25 1.5 1.75]);
tc.verifyEqual(S.gain_mm_per_mm(1), 0.9607487155549868, 'RelTol', 1e-12);
tc.verifyEqual(S.phase_deg(5), -141.46599741003638, 'RelTol', 1e-12);
tc.verifyEqual(S.io, 'X/Ym');
tc.verifyEqual(S.input_amplitude_m, 0.01, 'RelTol', 1e-9);
tc.verifyTrue(S.duplicate_block_matches);       % leading rows equal their repeats
tc.verifyEqual(S.label, source_label('TA_SIM'));
end

function testSummaryXF(tc)
S = load_lab2_summary('XF');
tc.verifyEqual(S.n, 8);
tc.verifyEqual(S.f_Hz', [1 1.25 1.5 2 3 4 5 6]);
tc.verifyEqual(S.gain_mm_per_N(1), 20.972);
tc.verifyEqual(S.gain_m_per_N(1), 0.020972, 'AbsTol', 1e-15);
tc.verifyEqual(S.phase_deg(end), -173.59);
tc.verifyEqual(S.io, 'X/F');
tc.verifyTrue(all(S.summary_only));
tc.verifyEqual([S.params.m_kg S.params.k_N_m S.params.c_N_s_m S.params.Fa_N], [1 80 4 1]);
% phase = -360 f delay (consistency of the transcription, to the docx's 2 decimals)
tc.verifyEqual(S.phase_deg, -360*S.f_Hz.*S.delay_s, 'AbsTol', 0.02);
end

function testSummaryUnknown(tc)
tc.verifyError(@() load_lab2_summary('XU'), 'load_lab2_summary:notAvailable');
end

% ---------------- generic import ----------------
function testLoadAnyCsv(tc)
f = [tempname '.csv'];
cleanup = onCleanup(@() delete(f));
fid = fopen(f, 'w');
fprintf(fid, 'time_ms,pos_mm,cmd_mm\n0,1,0\n10,2,5\n20,3,5\n');
fclose(fid);
map = struct('time_col', 'time_ms', 'time_units', 'ms', 'signal_col', 'pos_mm', ...
    'signal_units', 'mm', 'output_name', 'x', 'input_col', 'cmd_mm', 'input_units', 'mm', ...
    'input_name', 'ym', 'source', 'MODEL');
D = load_any_csv(f, map);
tc.verifyEqual(D.t_s, [0; 0.01; 0.02], 'AbsTol', 1e-15);
tc.verifyEqual(D.y, [1; 2; 3]*1e-3, 'AbsTol', 1e-15);
tc.verifyEqual(D.y_units, 'm');
tc.verifyEqual(D.u, [0; 5; 5]*1e-3, 'AbsTol', 1e-15);
tc.verifyEqual(D.label, 'MODEL');
tc.verifyEqual(D.units_original.signal, 'mm');
% provenance is mandatory
map = rmfield(map, 'source');
tc.verifyError(@() load_any_csv(f, map), 'load_any_csv:noSource');
end
