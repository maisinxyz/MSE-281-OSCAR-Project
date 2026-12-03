function tests = test_tab_splane
%TEST_TAB_SPLANE  S6.6 verify: the s-Plane tab builds, its table and plot equal analysis/poles_zeros.
%   - the tab builds inside OscarTwinApp (hidden figure)
%   - table columns: Type, Re, Im, wn, zeta, wd (fixed decimals: 3, or 4 for zeta)
%   - ta_caseC preset: pole -1 +/- 8.888j (wn 8.944, zeta 0.1118) and zero at -33.333 in the table
%   - the plotted pole and zero data equal poles_zeros output
%   - motor subsystem shows the integrator pole at 0
%   - switching the subsystem updates the table
%   - ta_engaged_required (m 1, k0 40, kc 40, c0 0.8): poles -0.4 +/- 8.935j, wn 8.944, zeta 0.04472, no zero
%   - the tab builds and updates with no run yet (app.res empty) and every title carries a source label
%   - the tab file contains no time integration and no physics (no 'ode45', no 'sqrt(k')
%   Run: startup_oscar; runtests('tests/test_tab_splane.m')
tests = functiontests(localfunctions);
end

function setupOnce(tc)
addpath(fileparts(fileparts(mfilename('fullpath'))));
startup_oscar();
tc.TestData.app = OscarTwinApp('Visible', 'off');
end

function teardownOnce(tc)
delete(tc.TestData.app);
end

function testTabBuilds(tc)
app = tc.TestData.app;
api = app.TabApi.splane;
tc.verifyTrue(isstruct(api) && isfield(api, 'update') && isa(api.update, 'function_handle'));
tc.verifyTrue(isa(api.ax, 'matlab.ui.control.UIAxes'));
tc.verifyTrue(isa(api.table, 'matlab.ui.control.Table'));
tc.verifyTrue(isa(api.note, 'matlab.ui.control.Label') && isa(api.source, 'matlab.ui.control.Label'));
tc.verifyEqual(app.Tab.splane.Title, 's-Plane');
end

function testCaseCTable(tc)
app = tc.TestData.app;
api = setPreset(app, 'ta_caseC', 'caseC');
rows = api.table.Data;
tc.verifyTrue(any(strcmp(rows(:, 2), '-1.000') & strcmp(rows(:, 3), '8.888')), 'pole -1 + 8.888j missing');
tc.verifyTrue(any(strcmp(rows(:, 2), '-1.000') & strcmp(rows(:, 3), '-8.888')), 'pole -1 - 8.888j missing');
tc.verifyTrue(any(strcmp(rows(:, 4), '8.944')), 'omega_n 8.944 missing');
tc.verifyTrue(any(strcmp(rows(:, 5), '0.1118')), 'zeta 0.1118 missing');
tc.verifyTrue(any(strcmp(rows(:, 1), 'zero') & strcmp(rows(:, 2), '-33.333')), 'zero at -33.333 missing');
tc.verifyTrue(any(strcmp(rows(:, 1), 'zero')));
end

function testPlotEqualsPolesZeros(tc)
app = tc.TestData.app;
api = setPreset(app, 'ta_caseC', 'caseC');
pz = poles_zeros(app.buildParams(), 'caseC');
hP = findobj(api.ax, 'Tag', 'poles');
hZ = findobj(api.ax, 'Tag', 'zeros');
tc.verifyEqual(numel(hP), 1);
tc.verifyEqual(hP.XData(:), real(pz.poles(:)), 'AbsTol', 1e-12);
tc.verifyEqual(hP.YData(:), imag(pz.poles(:)), 'AbsTol', 1e-12);
tc.verifyEqual(hZ.XData(:), real(pz.zeros(:)), 'AbsTol', 1e-12);
tc.verifyEqual(hZ.YData(:), imag(pz.zeros(:)), 'AbsTol', 1e-12);
tc.verifyTrue(contains(api.ax.Title.String{2}, source_label('MODEL')), 'source label missing from title');
tc.verifyTrue(contains(api.ax.Title.String{2}, 'ta_caseC'), 'preset name missing from title');
end

function testEngagedRequiredPoles(tc)
% TA engaged required preset: m 1, k0 + kc = 80, c0 = 0.8 -> poles -0.4 +/- j sqrt(80 - 0.16) (no cable damping, no zero)
app = tc.TestData.app;
api = setPreset(app, 'ta_engaged_required', 'engaged');
rows = api.table.Data;
tc.verifyTrue(any(strcmp(rows(:, 2), '-0.400') & strcmp(rows(:, 3), '8.935')), 'pole -0.4 + 8.935j missing');
tc.verifyTrue(any(strcmp(rows(:, 2), '-0.400') & strcmp(rows(:, 3), '-8.935')), 'pole -0.4 - 8.935j missing');
tc.verifyTrue(any(strcmp(rows(:, 4), '8.944')), 'omega_n 8.944 missing');
tc.verifyTrue(any(strcmp(rows(:, 5), '0.0447')), 'zeta 0.0447 missing');
tc.verifyFalse(any(strcmp(rows(:, 1), 'zero')), 'the required engaged model has no zero');
tc.verifyEmpty(findobj(api.ax, 'Tag', 'zeros'));
end

function testEmptyResultAndSourceLabels(tc)
app = OscarTwinApp('Visible', 'off');
cleanup = onCleanup(@() delete(app));
tc.verifyEmpty(app.res);
api = app.TabApi.splane;
api.update();                                   % must not error with no run
tc.verifyGreaterThan(size(api.table.Data, 1), 0);
tc.verifyTrue(contains(api.ax.Title.String{2}, source_label('MODEL')));
% illustrative Appendix A numbers must be labelled ILLUSTRATIVE, motor values ASSUMED
api = setPreset(app, 'illustrative_appendixA', 'engaged');
tc.verifyTrue(contains(api.ax.Title.String{2}, source_label('ILLUSTRATIVE')));
api.dropdown.Value = 'motor'; api.dropdown.ValueChangedFcn(api.dropdown, []);
tc.verifyTrue(contains(api.ax.Title.String{2}, source_label('MODEL_ASSUMED')));
end

function testMotorIntegratorPole(tc)
app = tc.TestData.app;
api = setPreset(app, 'ta_engaged_required', 'motor');
rows = api.table.Data;
tc.verifyTrue(any(strcmp(rows(:, 2), '0.000') & strcmp(rows(:, 3), '0.000')), 'integrator pole at 0 missing');
tc.verifyTrue(any(strcmp(rows(:, 5), '-')), 'zeta of the integrator should be shown as a dash');
hP = findobj(api.ax, 'Tag', 'poles');
tc.verifyTrue(any(hP.XData == 0 & hP.YData == 0), 'integrator pole not plotted at the origin');
end

function testSubsystemSwitchUpdatesTable(tc)
app = tc.TestData.app;
api = setPreset(app, 'ta_caseC', 'caseC');
before = api.table.Data;
api.dropdown.Value = 'rc';
api.dropdown.ValueChangedFcn(api.dropdown, []);
after = api.table.Data;
tc.verifyNotEqual(size(before), size(after));
tc.verifyEqual(size(after, 1), 1);
tc.verifyTrue(contains(after{1, 2}, '-'), 'RC pole should be negative and real');
api.dropdown.Value = 'caseC';
api.dropdown.ValueChangedFcn(api.dropdown, []);
tc.verifyEqual(api.table.Data, before);
end

function testNoTimeIntegrationInTab(tc)
txt = fileread(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'app', 'tab_splane.m'));
tc.verifyFalse(contains(txt, 'ode45'), 'the s-plane tab must not integrate; use poles_zeros');
tc.verifyFalse(contains(txt, 'sqrt(k'), 'no physics formulas in the tab');
end

% ------------------------------------------------------------------ helpers
function api = setPreset(app, preset, key)
% Select a preset through the app's own callback, then the subsystem by key.
app.UI.preset.Value = preset;
app.UI.preset.ValueChangedFcn(app.UI.preset, []);
api = app.TabApi.splane;
api.dropdown.Value = key;
api.dropdown.ValueChangedFcn(api.dropdown, []);
end
