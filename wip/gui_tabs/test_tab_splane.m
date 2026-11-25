function tests = test_tab_splane
%TEST_TAB_SPLANE  S6.6 verify: the s-Plane tab builds, its table and plot equal analysis/poles_zeros.
%   - the tab builds inside OscarTwinApp (hidden figure)
%   - ta_caseC preset: pole -1 +/- 8.888j (wn 8.944, zeta 0.1118) and zero at -33.33 in the table
%   - the plotted pole and zero data equal poles_zeros output
%   - motor subsystem shows the integrator pole at 0
%   - switching the subsystem updates the table
%   - the tab file contains no time integration (no 'ode45')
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
tc.verifyEqual(app.Tab.splane.Title, 's-Plane');
end

function testCaseCTable(tc)
app = tc.TestData.app;
api = setPreset(app, 'ta_caseC', 'caseC');
rows = api.table.Data;
tc.verifyTrue(any(contains(rows(:, 2), '-1 + 8.888j')), 'pole -1 + 8.888j missing');
tc.verifyTrue(any(contains(rows(:, 2), '-1 - 8.888j')), 'pole -1 - 8.888j missing');
tc.verifyTrue(any(strcmp(rows(:, 3), '8.944')), 'omega_n 8.944 missing');
tc.verifyTrue(any(strcmp(rows(:, 4), '0.1118')), 'zeta 0.1118 missing');
tc.verifyTrue(any(strcmp(rows(:, 2), '-33.33')), 'zero at -33.33 missing');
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

function testMotorIntegratorPole(tc)
app = tc.TestData.app;
api = setPreset(app, 'ta_engaged_required', 'motor');
rows = api.table.Data;
tc.verifyTrue(any(strcmp(rows(:, 2), '0')), 'integrator pole at 0 missing');
tc.verifyTrue(any(strcmp(rows(:, 4), '-')), 'zeta of the integrator should be shown as a dash');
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
