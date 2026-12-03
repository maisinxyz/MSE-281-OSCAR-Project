function D = discrepancy_evidence(action)
%DISCREPANCY_EVIDENCE  Evidence for the model-vs-data discrepancies the report must discuss (plan S7.3).
%   D = discrepancy_evidence()          struct array with fields title, evidence, consequence
%   D = discrepancy_evidence('write')   also writes report/tables/discrepancies.csv (MATLAB only)
%
%   Items (every number is computed from data/ and the analysis functions, never typed in):
%     1  Dry friction on OSCAR 7: offset-corrected zeta from consecutive Lab 1 peak pairs (1200 g,
%        medium springs, lab1_dry_friction) rises as the amplitude falls; one viscous c0 cannot match.
%     2  cm omitted from the required model: phase residual of the required-model X/Ym theory
%        (frf_theory, TA engaged cart, cm = 0) against the TA Case C summary points
%        (load_lab2_summary('XYm')), reported as max |dphi| [deg] at a frequency [Hz], plus the gain
%        ratio range. Input ym [m], output x [m]; phase = unwrapped data phase - theory phase.
%     3  Two parameter worlds: OSCAR 7 (k0 from Lab 1, identified) vs the TA simulator (k = 80 N/m).
%        The TA data validate the methods; they say nothing about OSCAR 7's engaged behaviour.
%     4  Measurement quality: offset bias (raw vs corrected zeta), clipped first peaks at the 41.08 mm
%        sensor ceiling, the D2 conflict (Appendix 4 row exceeds the ceiling), timing resolution and
%        its effect on wd.
%
%   Fields (char): title, evidence (numbers), consequence (what it means for the model/report).
%   Units: zeta dimensionless, amplitude mm, k0 N/m, phase deg, frequency Hz, time s.
%   Labels: REAL OSCAR 7 (Lab 1 peaks) for items 1 and 4, TA SIMULATION (not hardware) for items 2 and 3,
%   MODEL for the theory curves. The evidence strings quote the label they come from.
%   Item 2's evidence uses the fixed phrase 'max |dphi| = X deg at F Hz' (parsed by tests/test_validation).
%   Sources: IMPLEMENTATION_PLAN.md S7.3; data/README.md (known problems); DESIGN_LOG (D6, S4.8).

if nargin < 1, action = ''; end
root = fileparts(fileparts(mfilename('fullpath')));
lblReal = source_label('REAL_OSCAR7');
lblTA = source_label('TA_SIM');
lblMod = source_label('MODEL');
L1 = load_lab1_peaks();
items = cell(0, 3);

%% ---- 1: dry friction on OSCAR 7 -----------------------------------------------
df = lab1_dry_friction(L1);
[~, iMax] = max(df.amp_mm); [~, iMin] = min(df.amp_mm);
pairs = '';
for i = 1:numel(df.amp_mm)
    pairs = [pairs sprintf('%s %.1f mm -> %.3f; ', df.pair_label{i}, df.amp_mm(i), df.zeta_corr(i))]; %#ok<AGROW>
end
items(end+1, :) = {'Dry friction on OSCAR 7: corrected zeta depends on amplitude', ...
    sprintf(['[%s] offset-corrected zeta of consecutive peak pairs, 1200 g medium springs: %s(%s). ' ...
    'zeta_corr %.3f at %.1f mm vs %.3f at %.1f mm; a viscous-only model has one zeta at every amplitude.'], ...
    lblReal, pairs, df.trend, df.zeta_corr(iMax), df.amp_mm(iMax), df.zeta_corr(iMin), df.amp_mm(iMin)), ...
    ['The twin uses one equivalent viscous c0 (friction folded in, friction OFF, D9), tuned on B2. It matches the amplitude it was ' ...
    'tuned at and over-damps large releases or under-damps small ones; the optional smooth Coulomb friction is the physical explanation. ' ...
    'Pairs are few (1-2 cycles each), so the trend is evidence, not a fitted friction law.']};

%% ---- 2: cm omitted from the required model -------------------------------------
S = load_lab2_summary('XYm');
pR = oscar_params('ta_engaged_required');              % TA engaged cart, cm = 0 (required model)
FR = frf_theory(pR, S.w_rad_s, 'X/Ym');
dphi = S.phase_deg - FR.phase_deg;                     % data (Case C, TA) - required-model theory [deg]
[mxPhi, kPhi] = max(abs(dphi));
gRatio = S.gain ./ FR.mag;                             % data / theory, m/m over m/m
cmTrue = S.params.cm_N_s_m;
items(end+1, :) = {'cm omitted from the required model: phase misfit against the Case C sweep', ...
    sprintf(['[%s vs %s] X/Ym (input ym, output x), %g-%g Hz, %d points: max |dphi| = %.2f deg at %g Hz (data %.2f deg, theory %.2f deg); ' ...
    '|dphi| over the sweep %.2f-%.2f deg; gain data/theory %.2f-%.2f. The simulator used cm = %g N s/m, the required model has cm = 0.'], ...
    lblTA, lblMod, S.f_Hz(1), S.f_Hz(end), S.n, mxPhi, S.f_Hz(kPhi), S.phase_deg(kPhi), FR.phase_deg(kPhi), ...
    min(abs(dphi)), max(abs(dphi)), min(gRatio), max(gRatio), cmTrue), ...
    ['The handout''s required coupling (kc only) cannot reproduce a cable with damping: the cable adds a numerator zero and extra phase lead, ' ...
    'most visible above resonance. The Case C cm term is an optional, labelled extension; with the required model the twin''s X/Ym phase is ' ...
    'wrong by the amount above, and pointwise identification on X/Ym is invalid.']};

%% ---- 3: two parameter worlds ------------------------------------------------------
p7 = oscar_params('oscar7_1200g_medium');
pTA = oscar_params('ta_partA_c4');
SF = load_lab2_summary('XF');
wn7 = sqrt(p7.k0/p7.m); wnTA = sqrt(pTA.k0/pTA.m);
items(end+1, :) = {'Two parameter worlds: OSCAR 7 vs the TA simulator', ...
    sprintf(['[%s] OSCAR 7 (Lab 1, disengaged): m %.4f kg, k0 %.1f N/m, wn %.2f rad/s, c0 %.2f N s/m (equivalent viscous). ' ...
    '[%s] TA simulator (Lab 2): m %g kg, k %g N/m, wn %.3f rad/s, c %g N s/m. Stiffness ratio %.1f, wn ratio %.2f. ' ...
    'Lab 2 files carry dry_friction_enabled = 0 and no noise.'], ...
    lblReal, p7.m, p7.k0, wn7, p7.c0, lblTA, pTA.m, pTA.k0, wnTA, pTA.c0, p7.k0/pTA.k0, wn7/wnTA), ...
    ['The TA data validate the methods (log decrement, step metrics, FRF, pointwise ID) against known truth; they say nothing about ' ...
    'OSCAR 7''s engaged behaviour, whose kc is ASSUMED. Lab 1 k0 and TA k must never be compared as the same parameter, and X/F, X/Ym and ' ...
    'X/U data never share one plot or one gain.']};

%% ---- 4: measurement quality -----------------------------------------------------------
lab = {L1.trials.label};
zr = struct(); zc = struct();
for nm = {'B2', 'D1', 'D2'}
    tr = L1.trials(strcmp(lab, nm{1}));
    zc.(nm{1}) = log_decrement(tr.t_s, tr.peaks_corr_mm, []).zeta;
    zr.(nm{1}) = log_decrement(tr.t_s, tr.peaks_raw_mm, []).zeta;
end
nm3 = {'B2', 'D1', 'D2'};
biasTxt = '';
for i = 1:3
    biasTxt = [biasTxt sprintf('%s raw %.3f vs corrected %.3f (x%.2f); ', nm3{i}, zr.(nm3{i}), zc.(nm3{i}), zc.(nm3{i})/zr.(nm3{i}))]; %#ok<AGROW>
end
clipped = {L1.trials([L1.trials.clipped]).label};
trB2 = L1.trials(strcmp(lab, 'B2'));
Td = (trB2.t_s(end) - trB2.t_s(1))/(numel(trB2.t_s) - 1);
tRes = L1.t_resolution_s;
wdLo = 2*pi/(Td + tRes); wdHi = 2*pi/(Td - tRes);      % wd = 2 pi/Td for a one-period Td shifted by +/- the timing resolution
d2 = L1.D2_alt;
items(end+1, :) = {'Measurement quality: offset bias, clipping, release, timing', ...
    sprintf(['[%s] Raw peaks (from sensor zero) bias zeta low: %sthe report''s zeta needs the rest level removed. First peak = %.2f mm ' ...
    '(apparent sensor ceiling) in %s, so those first peaks are clipped. D2 conflict: the Appendix 4 row (%.2f mm) exceeds the %.2f mm ceiling, ' ...
    'the Fig 9 values (%.2f mm first peak) are used. Timing resolution +/-%.3f s on a %.4f s period shifts wd from %.2f to %.2f rad/s (B2). ' ...
    'One release per configuration (B2, D1, D2 for 1200 g medium only); k was never measured.'], ...
    lblReal, biasTxt, L1.clip_level_mm, strjoin(clipped, ', '), d2.peaks_raw_mm(1), L1.clip_level_mm, ...
    L1.trials(strcmp(lab, 'D2')).peaks_raw_mm(1), tRes, Td, wdLo, wdHi), ...
    ['Every Lab 1 number is a band, not a point: omit clipped first peaks from decrements where possible, quote raw and corrected zeta side by ' ...
    'side, and carry the timing band into k0 (fit_k_mextra). The release was not clean (release-to-first-peak longer than one period), so the ' ...
    'overlay starts from the first measured peak.']};

fields = {'title', 'evidence', 'consequence'};
D = cell2struct(items, fields, 2);

if strcmpi(action, 'write')
    tabDir = fullfile(root, 'report', 'tables');
    if ~exist(tabDir, 'dir'), mkdir(tabDir); end
    writetable(struct2table(D), fullfile(tabDir, 'discrepancies.csv'));
end
end
