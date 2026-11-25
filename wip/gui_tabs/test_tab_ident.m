function tests = test_tab_ident
%TEST_TAB_IDENT  S6.7 verify: System Identification tab (app/tab_ident.m).
%   Builds the app hidden and checks: every table is filled, the Lab 1 numbers equal lab1_id_table,
%   TA trial 1 PO equals step_metrics (48.64 %), trial 2 says not applicable, X/F pointwise wn is
%   8.944 at every row, Delta k / Delta c say "not reliably identifiable", clipped runs are
%   flagged, and the tab file holds no ODE or log-decrement math (it must stay in analysis/).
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
end

function testTablesNonEmpty(tc)
t = getApi(tc).tables;
for f = fieldnames(t)'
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
tc.verifyTrue(isnan(D{2, 4}) && isnan(D{2, 7}));
tc.verifyTrue(contains(D{2, 11}, 'not applicable'));
tc.verifyTrue(contains(D{2, 11}, 'no overshoot'));
end

function testPointwise(tc)
t = getApi(tc).tables;
tc.verifyEqual(t.pwXF.Data.wn_rad_s, 8.944 * ones(height(t.pwXF.Data), 1), 'AbsTol', 0.002);
wn = t.pwXYm.Data.wn_rad_s;
tc.verifyGreaterThan(max(wn) - min(wn), 0.5, 'X/Ym (cm=0 assumed) should drift');
tc.verifyTrue(contains(getApi(tc).results.pwYc.reason{1}, 'not reliably identifiable'));
end

function testDeltaKc(tc)
D = getApi(tc).tables.dkc.Data;
for i = 1:2
    tc.verifyTrue(contains(D{i, 3}, 'not reliably identifiable'));
    tc.verifyTrue(contains(D{i, 4}, 'not reliably identifiable'));
end
end

function testSection9(tc)
api = getApi(tc);
T = api.sec9;
tc.verifyEqual(T.Properties.VariableNames(1:5), {'parameter', 'handout_or_initial', 'identified', 'source', 'status'});
tc.verifyTrue(any(strcmp(T.status, 'not reliably identifiable')));
tc.verifyTrue(any(strcmp(T.status, 'pending S7.1')));
r = T(strcmp(T.parameter, 'Delta k [N/m]'), :);
tc.verifyEqual(r.identified{1}, 'not reliably identifiable');
tc.verifyEqual(size(api.tables.sec9.Data, 1), height(T));
end

function testNoMathInTab(tc)
txt = fileread(fullfile(tc.TestData.root, 'app', 'tab_ident.m'));
tc.verifyFalse(contains(txt, 'ode45'));
tc.verifyFalse(contains(txt, 'log('));
end
