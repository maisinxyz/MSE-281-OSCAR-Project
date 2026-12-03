function tests = test_validation
%TEST_VALIDATION  S7.1-S7.3 verify: validation table, adjust/evaluate table, discrepancy evidence.
%   validation_table (handout §9 table), adjust_evaluate (S7.2) and discrepancy_evidence (S7.3):
%   - validation_table: struct array, fields exactly as the plan, 8 rows; X/U row not available (NaN);
%     TA trial 1 wn within 0.02 of 8.944 and zeta within 0.002 of 0.2236 (closed form sqrt(k/m),
%     c/(2 sqrt(m k)) written HERE, independent of the analysis code); trial 2 zeta NaN;
%     normalized prototype pointwise spread < 1e-9; TA X/F pointwise = 8.944 / 0.224; model row = preset.
%   - adjust_evaluate: TA k ~ 80 N/m, c ~ 4 N s/m, trial-2 RMSE < 0.5 mm, X/F errors small, Lab 1 rows for D1, D2.
%   - discrepancy_evidence: >= 2 items with numbers; Case C phase residual > 1 deg, checked against a closed
%     form X/Ym (written here) and the TA summary phases.
%   The shared tables are computed once in setupOnce (they run several ode45 simulations).
tests = functiontests(localfunctions);
end

function setupOnce(tc)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
tc.TestData.R = validation_table();
tc.TestData.A = adjust_evaluate();
tc.TestData.D = discrepancy_evidence();
end

% ---- helpers --------------------------------------------------------------
function row = findRow(R, key)
% the single row of R whose configuration contains key
idx = find(cellfun(@(c) ~isempty(strfind(c, key)), {R.configuration}));
assert(numel(idx) == 1, 'findRow: "%s" matched %d rows', key, numel(idx));
row = R(idx);
end

function out = hasText(s, key)
out = ~isempty(strfind(s, key));
end

function idx = findMetric(A, key, dsEval)
% rows of A whose metric contains key and whose dataset_evaluated contains dsEval
idx = find(cellfun(@(c) hasText(c, key), {A.metric}) & cellfun(@(c) hasText(c, dsEval), {A.dataset_evaluated}));
end

% ---- validation_table ------------------------------------------------------
function testFieldsAndRowCount(tc)
R = tc.TestData.R;
want = {'configuration', 'method', 'wn_rad_s', 'wn_text', 'zeta', 'zeta_text', 'evidence', 'source'};
tc.verifyTrue(isequal(fieldnames(R)', want));
tc.verifyEqual(numel(R), 8);
for i = 1:numel(R)
    tc.verifyTrue(ischar(R(i).configuration) && ~isempty(R(i).configuration));
    tc.verifyTrue(ischar(R(i).wn_text) && ~isempty(R(i).wn_text));
    tc.verifyTrue(ischar(R(i).zeta_text) && ~isempty(R(i).zeta_text));
    tc.verifyTrue(ischar(R(i).evidence) && ~isempty(R(i).evidence));
    tc.verifyTrue(isnumeric(R(i).wn_rad_s) && isscalar(R(i).wn_rad_s));
    tc.verifyTrue(isnumeric(R(i).zeta) && isscalar(R(i).zeta));
    % every source is one of the project labels (CLAUDE.md rule 6)
    labels = struct2cell(source_label());
    tc.verifyTrue(any(strcmp(R(i).source, labels)));
end
end

function testLab1Row(tc)
r = findRow(tc.TestData.R, 'Lab 1');
tc.verifyEqual(r.source, source_label('REAL_OSCAR7'));
tc.verifyTrue(r.wn_rad_s > 26.0 && r.wn_rad_s < 26.7);          % B2/D1 corrected wn 26.4-26.6, wd 26.18
tc.verifyTrue(r.zeta > 0.12 && r.zeta < 0.18);                   % offset-corrected zeta (amplitude-dependent)
tc.verifyTrue(hasText(r.zeta_text, 'raw') && hasText(r.zeta_text, 'corrected'));
tc.verifyTrue(hasText(r.zeta_text, 'amplitude-dependent'));
tc.verifyTrue(hasText(r.evidence, 'clipped') || hasText(r.evidence, '41.08'));
end

function testTrial1Row(tc)
r = findRow(tc.TestData.R, 'trial 1');
wnTruth = sqrt(80/1);                  % TA truth: k = 80 N/m, m = 1 kg (data/README.md)
zTruth = 4/(2*sqrt(1*80));             % c = 4 N s/m
tc.verifyEqual(r.wn_rad_s, wnTruth, 'AbsTol', 0.02);
tc.verifyEqual(r.zeta, zTruth, 'AbsTol', 0.002);
tc.verifyEqual(r.source, source_label('TA_SIM'));
tc.verifyTrue(hasText(r.evidence, 'Case A'));
tc.verifyTrue(hasText(r.evidence, 'not'));                       % "not the motor-engaged OSCAR"
end

function testTrial2Row(tc)
r = findRow(tc.TestData.R, 'trial 2');
tc.verifyTrue(isnan(r.zeta));
tc.verifyTrue(hasText(r.zeta_text, 'not reliably identifiable'));
tc.verifyTrue(hasText(r.evidence, 'rise'));                      % rise / settling are still reported
tc.verifyTrue(hasText(r.evidence, 'settling'));
tc.verifyEqual(r.source, source_label('TA_SIM'));
end

function testNormalizedRowSpread(tc)
r = findRow(tc.TestData.R, 'normalized');
tc.verifyEqual(r.source, source_label('MODEL'));
tok = regexp(r.evidence, 'spread[^0-9]*([0-9.]+e[-+][0-9]+|0)', 'tokens', 'once');
tc.verifyTrue(~isempty(tok));
tc.verifyLessThan(str2double(tok{1}), 1e-9);
% independent check: |H| and phase of 1/(1 - r^2 + j 2 z r) fed back through the textbook formulas
z = r.zeta; wn = r.wn_rad_s;
rr = [0.5 1 2];
G = 1 ./ (1 - rr.^2 + 1i*2*z*rr);
a = real(1 ./ G); b = imag(1 ./ G);           % 1/G = (1 - r^2) + j 2 z r = a + j b
tc.verifyEqual(wn*rr./sqrt(1 - a), wn*ones(1, 3), 'AbsTol', 1e-9);
tc.verifyEqual(b./(2*sqrt(1 - a)), z*ones(1, 3), 'AbsTol', 1e-9);
end

function testXURowNotAvailable(tc)
r = findRow(tc.TestData.R, 'X/U');
tc.verifyTrue(isnan(r.wn_rad_s));
tc.verifyTrue(isnan(r.zeta));
tc.verifyTrue(hasText(r.wn_text, 'not reliably identifiable') || hasText(r.wn_text, 'not available'));
tc.verifyTrue(hasText(r.wn_text, 'PWM'));
tc.verifyTrue(hasText(r.zeta_text, 'not reliably identifiable') || hasText(r.zeta_text, 'not available'));
end

function testXYmRowPointwiseNotValid(tc)
r = findRow(tc.TestData.R, 'X/Ym');
tc.verifyTrue(isnan(r.wn_rad_s));
tc.verifyTrue(isnan(r.zeta));
tc.verifyTrue(hasText(r.wn_text, 'not reliably identifiable'));
tc.verifyTrue(hasText(r.zeta_text, 'not reliably identifiable'));
tc.verifyTrue(hasText(r.evidence, 'zero'));                      % numerator zero (cm s + kc)
tc.verifyEqual(r.source, source_label('TA_SIM'));
end

function testXFRowPointwiseValid(tc)
r = findRow(tc.TestData.R, 'X/F');
tc.verifyEqual(r.wn_rad_s, sqrt(80), 'AbsTol', 0.02);            % transcribed values are rounded to ~4 digits
tc.verifyEqual(r.zeta, 4/(2*sqrt(80)), 'AbsTol', 0.005);
tc.verifyEqual(r.source, source_label('TA_SIM'));
tc.verifyTrue(hasText(r.evidence, 'summary only') || hasText(r.evidence, 'summary-only'));
end

function testModelRow(tc)
r = findRow(tc.TestData.R, 'digital-twin');
p = oscar_params('oscar7_1200g_medium');
tc.verifyEqual(r.wn_rad_s, sqrt(p.k0/p.m), 'RelTol', 1e-12);
tc.verifyEqual(r.zeta, p.c0/(2*sqrt(p.m*p.k0)), 'RelTol', 1e-12);
tc.verifyEqual(r.source, source_label('MODEL'));
tc.verifyTrue(hasText(r.evidence, 'B2') && hasText(r.evidence, 'D1') && hasText(r.evidence, 'D2'));
tc.verifyTrue(hasText(r.evidence, 'RMSE'));
end

% ---- adjust_evaluate ---------------------------------------------------------
function testAdjustEvaluateFields(tc)
A = tc.TestData.A;
want = {'dataset_adjusted', 'dataset_evaluated', 'parameters_adjusted', 'metric', 'value', 'units', 'source'};
tc.verifyTrue(isequal(fieldnames(A)', want));
tc.verifyTrue(numel(A) >= 10);
for i = 1:numel(A)
    tc.verifyTrue(ischar(A(i).metric) && ischar(A(i).units) && ischar(A(i).source));
    tc.verifyTrue(isnumeric(A(i).value) && isscalar(A(i).value));
end
end

function testAdjustEvaluateTA(tc)
A = tc.TestData.A;
ik = findMetric(A, 'adjusted k =', 'trial 1');
ic = findMetric(A, 'adjusted c =', 'trial 1');
tc.verifyEqual(numel(ik), 1);
tc.verifyEqual(numel(ic), 1);
tc.verifyEqual(A(ik).value, 80, 'AbsTol', 0.5);                  % TA truth k = 80 N/m
tc.verifyEqual(A(ic).value, 4, 'AbsTol', 0.05);                  % TA truth c = 4 N s/m
tc.verifyEqual(A(ik).units, 'N/m');
tc.verifyEqual(A(ic).units, 'N s/m');
tc.verifyEqual(A(ik).source, source_label('TA_SIM'));
i2 = findMetric(A, 'RMSE', 'trial 2');
tc.verifyEqual(numel(i2), 1);
tc.verifyLessThan(A(i2).value, 0.5);                             % mm
tc.verifyEqual(A(i2).units, 'mm');
tc.verifyTrue(hasText(A(i2).metric, '20'));                      % evaluated with the file's own c = 20
% X/F sweep: gain and phase errors small and finite
ig = findMetric(A, 'gain', 'X/F');
ip = findMetric(A, 'phase', 'X/F');
tc.verifyEqual(numel(ig), 1);
tc.verifyEqual(numel(ip), 1);
tc.verifyLessThan(A(ig).value, 1);                                % percent
tc.verifyLessThan(A(ip).value, 1);                                % degrees
tc.verifyEqual(A(ig).units, '%');
tc.verifyEqual(A(ip).units, 'deg');
end

function testAdjustEvaluateLab1(tc)
A = tc.TestData.A;
for ds = {'D1', 'D2'}
    i = findMetric(A, 'RMSE', ds{1});
    tc.verifyEqual(numel(i), 1);
    tc.verifyTrue(isfinite(A(i).value) && A(i).value >= 0);
    tc.verifyEqual(A(i).units, 'mm');
    tc.verifyTrue(hasText(A(i).dataset_adjusted, 'B2'));
    tc.verifyEqual(A(i).source, [source_label('REAL_OSCAR7') ' vs ' source_label('MODEL')]);
end
end

% ---- discrepancy_evidence ----------------------------------------------------
function testDiscrepancyStructure(tc)
D = tc.TestData.D;
tc.verifyTrue(isequal(fieldnames(D)', {'title', 'evidence', 'consequence'}));
tc.verifyTrue(numel(D) >= 2);
for i = 1:numel(D)
    tc.verifyTrue(ischar(D(i).title) && ~isempty(D(i).title));
    tc.verifyTrue(ischar(D(i).evidence) && ~isempty(regexp(D(i).evidence, '[0-9]', 'once')));
    tc.verifyTrue(ischar(D(i).consequence) && ~isempty(D(i).consequence));
end
end

function testDiscrepancyCaseCPhase(tc)
D = tc.TestData.D;
idx = find(cellfun(@(c) hasText(c, 'cm'), {D.title}));
tc.verifyEqual(numel(idx), 1);
tok = regexp(D(idx).evidence, 'max \|dphi\| = ([0-9.]+) deg at ([0-9.]+) Hz', 'tokens', 'once');
tc.verifyTrue(~isempty(tok));
dphi = str2double(tok{1}); fAt = str2double(tok{2});
tc.verifyTrue(dphi > 1);
% independent closed form: required model X/Ym = kc/(m s^2 + c0 s + k0 + kc), TA m 1, c0 0.8, k0 = kc = 40
S = load_lab2_summary('XYm');
w = 2*pi*S.f_Hz;
Hth = 40 ./ (-1*w.^2 + 1i*0.8*w + 80);
phTh = unwrap(angle(Hth))*180/pi;
resid = abs(S.phase_deg - phTh);
[mx, k] = max(resid);
tc.verifyEqual(dphi, mx, 'AbsTol', 0.01);
tc.verifyEqual(fAt, S.f_Hz(k), 'AbsTol', 1e-9);
end

function testDiscrepancyParameterWorlds(tc)
D = tc.TestData.D;
idx = find(cellfun(@(c) hasText(c, 'parameter worlds'), {D.title}));
tc.verifyEqual(numel(idx), 1);
p7 = oscar_params('oscar7_1200g_medium');
tc.verifyTrue(hasText(D(idx).evidence, sprintf('%.1f', p7.k0)));
tc.verifyTrue(hasText(D(idx).evidence, '80'));
end

function testDiscrepancyDryFriction(tc)
D = tc.TestData.D;
idx = find(cellfun(@(c) hasText(c, 'friction'), {D.title}));
tc.verifyTrue(numel(idx) >= 1);
L1 = load_lab1_peaks();
df = lab1_dry_friction(L1);
tc.verifyTrue(hasText(D(idx(1)).evidence, sprintf('%.3f', max(df.zeta_corr))));
tc.verifyTrue(hasText(D(idx(1)).evidence, sprintf('%.3f', min(df.zeta_corr))));
end
