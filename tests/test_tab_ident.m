function tests = test_tab_ident
%TEST_TAB_IDENT  S6.7 verify: System Identification tab (app/tab_ident.m).
%   Builds the app hidden and checks: every table is filled, the Lab 1 numbers equal lab1_id_table,
%   TA trial 1 PO equals step_metrics (48.64 %), trial 2 says not applicable, X/F pointwise wn is
%   8.944 at every row (zeta 0.2236), the X/Ym (Case C) table is flagged not valid and drifts, Delta k /
%   Delta c say "not reliably identifiable", clipped runs are flagged, the section 9 table equals
%   validation_table (>= 5 rows; skipped until analysis/validation_table.m exists), and the tab file holds
%   no ODE, equations or log-decrement math (those stay in analysis/).
%   Run: startup_oscar; runtests('tests/test_tab_ident.m')
tests = functiontests(localfunctions);
end

function setupOnce(tc)
root = fileparts(fileparts(mfilename('fullpath')));
addpath(root); startup_oscar();
tc.TestData.root = root;
tc.TestData.app = OscarTwinApp('Visible', 'off');
end

function teardownOnce(tc)
delete(tc.TestData.app);
end

function api = getApi(tc)
api = tc.TestData.app.TabApi.ident;
end

function testBuilds(tc)
api = getApi(tc);
tc.verifyTrue(isstruct(api) && isa(api.update, 'function_handle'), 'tab did not build (placeholder shown)');
api.update();
tc.verifyEqual(sort(fieldnames(api.tables))', sort({'lab1', 'fit', 'step', 'pwXF', 'pwXYm', 'dkc', 'sec9'}));
tc.verifyEqual(numel(tc.TestData.app.Tab.ident.Children.Children.Children), 6, 'expected 6 sub-tabs');
end

function testNoLoadErrors(tc)
% Every analysis input loaded (a failure would show "not available" and leave the item empty).
r = getApi(tc).results;
for f = {'L1', 'fk', 'T1', 'partA', 'xf', 'xy', 'dkc'}
    tc.verifyFalse(isempty(r.(f{1})), sprintf('%s not loaded: %s', f{1}, r.err.(f{1})));
end
end

function testTablesNonEmpty(tc)
t = getApi(tc).tables;
for f = fieldnames(t)'
    if strcmp(f{1}, 'sec9') && exist('validation_table', 'file') ~= 2, continue, end
    tc.verifyFalse(isempty(t.(f{1}).Data), ['empty table ' f{1}]);
end
end

function testLab1MatchesAnalysis(tc)
api = getApi(tc);
T = lab1_id_table(load_lab1_peaks(), fit_k_mextra(load_lab1_peaks()));
D = api.tables.lab1.Data;
tc.verifyEqual(height(D), height(T));
tc.verifyEqual(D.zeta_raw, T.zeta_raw, 'AbsTol', 1e-12);
tc.verifyEqual(D.zeta_corr, T.zeta_corr, 'AbsTol', 1e-12);
tc.verifyEqual(D.wd_rad_s, T.wd_rad_s, 'AbsTol', 1e-12);
tc.verifyEqual(D.wn_corr_rad_s, T.wn_corr_rad_s, 'AbsTol', 1e-12);
tc.verifyTrue(all(D.zeta_corr > D.zeta_raw), 'corrected zeta should exceed raw');
end

function testClippedFlagged(tc)
D = getApi(tc).tables.lab1.Data;
L1 = load_lab1_peaks();
clip = [L1.trials.clipped];
tc.verifyTrue(any(clip));
for i = 1:height(D)
    tr = L1.trials(strcmp({L1.trials.label}, D.trial{i}));
    tc.verifyEqual(D.clipped(i), tr.clipped);
    if tr.clipped
        tc.verifyTrue(contains(D.flags{i}, 'clipped'), ['clipped run not flagged: ' D.trial{i}]);
    end
end
d2 = D(strcmp(D.trial, 'D2'), :);
tc.verifyTrue(contains(d2.flags{1}, 'Appendix 4 row rejected'));
end

function testFitNumbers(tc)
D = getApi(tc).tables.fit.Data;
fk = fit_k_mextra(load_lab1_peaks());
tc.verifyEqual(D{1, 2}, fk.k_small, 'AbsTol', 1e-9);
tc.verifyEqual(D{2, 2}, fk.m_extra, 'AbsTol', 1e-12);
tc.verifyEqual(D{3, 2}, fk.k0_medium, 'AbsTol', 1e-9);
end

function testStepMetrics(tc)
D = getApi(tc).tables.step.Data;
root = tc.TestData.root;
L = load_lab2_sim(fullfile(root, 'data', 'lab2', 'partA_step', 'partA_step_trial1_c4.csv'));
sm = step_metrics(L.t_s, L.x_m, L.params.step_onset_s);
tc.verifyEqual(D{1, 4}, sm.PO, 'AbsTol', 1e-9);
tc.verifyEqual(D{1, 4}, 48.64, 'AbsTol', 0.01);
tc.verifyEqual(D{1, 8}, 8.944, 'AbsTol', 0.001);
tc.verifyEqual(D{1, 3}, source_label('TA_SIM'));
tc.verifyTrue(isnan(D{2, 4}) && isnan(D{2, 7}));
tc.verifyTrue(contains(D{2, 11}, 'not applicable'));
tc.verifyTrue(contains(D{2, 11}, 'no overshoot'));
end

function testPointwise(tc)
api = getApi(tc);
t = api.tables;
tc.verifyEqual(t.pwXF.Data.wn_rad_s, 8.944 * ones(height(t.pwXF.Data), 1), 'AbsTol', 0.002);
tc.verifyEqual(t.pwXF.Data.zeta, 0.2236 * ones(height(t.pwXF.Data), 1), 'AbsTol', 0.01);
% X/Ym is Case C data: numbers drift and every row says not reliably identifiable
Y = t.pwXYm.Data;
tc.verifyGreaterThan(max(Y.wn_rad_s) - min(Y.wn_rad_s), 0.5, 'X/Ym (cm = 0 assumed) should drift');
tc.verifyTrue(all(contains(Y.note, 'not reliably identifiable')), 'every X/Ym row must be flagged');
tc.verifyTrue(contains(api.results.xy.pwYc.reason{1}, 'not reliably identifiable'));
end

function testDeltaKc(tc)
D = getApi(tc).tables.dkc.Data;
for i = 1:2
    tc.verifyTrue(contains(D{i, 3}, 'not reliably identifiable'));
    tc.verifyTrue(contains(D{i, 4}, 'not reliably identifiable'));
end
end

function testSection9Table(tc)
% S7.1 analysis/validation_table.m supplies the table; before it exists the tab shows a message.
api = getApi(tc);
tc.assumeTrue(exist('validation_table', 'file') == 2, 'validation_table.m not written yet');
S = validation_table();
tc.verifyGreaterThanOrEqual(numel(S), 5, 'section 9 table needs at least 5 rows');
tc.verifyTrue(isa(api.tables.sec9, 'matlab.ui.control.Table'));
D = api.tables.sec9.Data;
tc.verifyGreaterThanOrEqual(height(D), 5);
tc.verifyEqual(height(D), numel(S));
tc.verifyEqual(D.Properties.VariableNames, {'configuration', 'method', 'wn_text', 'zeta_text', 'evidence', 'source'});
tc.verifyEqual(D.wn_text, {S.wn_text}');
tc.verifyFalse(any(cellfun(@isempty, D.source)), 'every row needs a source label');
end

function testSection9MessageWhenMissing(tc)
tc.assumeTrue(exist('validation_table', 'file') ~= 2, 'validation_table exists; message not shown');
api = getApi(tc);
tc.verifyEmpty(api.sec9);
lbls = findall(tc.TestData.app.Tab.ident, 'Type', 'uilabel');
txt = string({lbls.Text});
tc.verifyTrue(any(contains(txt, 'validation_table not available')));
end

function testNoMathInTab(tc)
txt = fileread(fullfile(tc.TestData.root, 'app', 'tab_ident.m'));
tc.verifyFalse(contains(txt, 'ode45'));
tc.verifyFalse(contains(txt, 'log('));
tc.verifyFalse(contains(txt, 'sqrt('), 'no physics formulas in the tab');
end
