function tests = test_tab_time
%TEST_TAB_TIME  S6.4 verify: the Time Response tab plots what oscar_simulate produced, holds runs,
%   overlays only matching datasets (RMSE from compare_model_data), switches for the motor, and
%   survives the empty state. The tab file contains no solver call.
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

function setup(tc)
app = tc.TestData.app;
app.reset();
app.data = {};
app.refreshTabs();
end

function runEngagedStep(app, dur)
app.UI.subsystem.Value = app.Subsystems{1};
app.UI.preset.Value = 'ta_engaged_required'; app.UI.preset.ValueChangedFcn(app.UI.preset, []);
app.UI.subsystem.ValueChangedFcn(app.UI.subsystem, []);
app.UI.engaged.Value = 'Engaged'; app.UI.engaged.ValueChangedFcn(app.UI.engaged, []);
app.UI.input.Value = 'Step ym'; app.UI.input.ValueChangedFcn(app.UI.input, []);
app.UI.amp.Value = 10; app.UI.ts.Value = 0.1; app.UI.x0.Value = 0; app.UI.v0.Value = 0; app.UI.dur.Value = dur;
assert(app.run(), 'run failed');
end

function L = lines_(ax, tag)
L = findobj(ax, 'Tag', tag);
end

function ds = makeDS(file, signal, io)
L = load_lab2_sim(file);
[~, nm] = fileparts(file);
ds = struct('name', nm, 'label', L.label, 't_s', L.t_s(:), 'x_m', L.x_m(:), 'input', L.input(:), ...
    'input_signal', signal, 'units', 'SI', 'file', file, 'io', io, 'config', 'TA sim', 'rows', numel(L.t_s), ...
    'notes', '', 'kind', 'timeseries');
end

function r = projRoot()
r = fileparts(fileparts(mfilename('fullpath')));
end

function testTabBuildsAndEmptyState(tc)
app = tc.TestData.app;
api = app.TabApi.time;
tc.verifyTrue(isstruct(api) && isa(api.update, 'function_handle'));
tc.verifyTrue(isvalid(api.h.ax1));
api.update();                                  % empty state, must not error
tc.verifyEqual(api.state().mode, 'empty');
tc.verifyNotEmpty(api.h.hint.Text);
end

function testEngagedStepLineEqualsRes(tc)
app = tc.TestData.app;
runEngagedStep(app, 2);
api = app.TabApi.time;
L = lines_(api.h.ax1, 'model_x');
tc.verifyNumElements(L, 1);
tc.verifyEqual(L.YData(:), 1000*app.res.x(:), 'AbsTol', 1e-12);
tc.verifyEqual(L.XData(:), app.res.t(:), 'AbsTol', 1e-12);
tc.verifyEqual(api.h.ax1.YLabel.String, 'x (mm)');
tc.verifyNumElements(lines_(api.h.ax2, 'model_input'), 1);
tc.verifyTrue(contains(api.h.ax2.YLabel.String, 'mm'));
tc.verifyNumElements(lines_(api.h.ax3, 'model_xdd'), 1);
tc.verifyTrue(contains(api.h.ax1.Legend.String{1}, [source_label('MODEL') ' (' app.res.solver ')']));
end

function testHoldShowsHeldLine(tc)
app = tc.TestData.app;
runEngagedStep(app, 2);
app.holdCurrent();
app.UI.amp.Value = 5;
tc.verifyTrue(app.run());
api = app.TabApi.time;
H = lines_(api.h.ax1, 'held_x');
tc.verifyNumElements(H, 1);
tc.verifyEqual(H.LineStyle, '--');
tc.verifyEqual(H.YData(:), 1000*app.held(1).res.x(:), 'AbsTol', 1e-12);
tc.verifyTrue(contains(api.h.heldCount.Text, '1 held'));
tc.verifyEqual(char(api.h.clear.Visible), 'on');
api.h.clear.ButtonPushedFcn(api.h.clear, []);
tc.verifyEmpty(lines_(api.h.ax1, 'held_x'));
tc.verifyEqual(char(api.h.clear.Visible), 'off');     % nothing held: the Clear button is hidden
end

function testMatchingDatasetGivesRMSE(tc)
app = tc.TestData.app;
ds = makeDS(fullfile(projRoot(), 'data', 'lab2', 'partB_sweep', 'partB_caseC_1Hz_raw.csv'), 'ym', 'Lab 2 Part B sweep: Ym -> x');
app.addData(ds);
runEngagedStep(app, 12);            % engaged ym run, input 'ym' (data lie inside the 12 s run)
api = app.TabApi.time;
api.h.dd.Value = 1; api.h.dd.ValueChangedFcn(api.h.dd, []);
st = api.state();
cmp = compare_model_data(app.res, ds, struct('window', [0 app.res.t(end)]));
tc.verifyEqual(st.rmse_mm, cmp.rmse_mm, 'AbsTol', 1e-12);
tc.verifyTrue(contains(api.h.readout.Text, 'RMSE'));
tc.verifyTrue(contains(api.h.readout.Text, fmt_qty(cmp.rmse_mm * 1e-3, 'm')));   % readable value with unit, no e-notation
tc.verifyNumElements(lines_(api.h.ax1, 'data_x'), 1);
tc.verifyTrue(any(contains(api.h.ax1.Legend.String, ds.label)));
end

function testMismatchedDatasetRefused(tc)
app = tc.TestData.app;
ds = makeDS(fullfile(projRoot(), 'data', 'lab2', 'partA_step', 'partA_step_trial1_c4.csv'), 'F', 'Lab 2 Part A step: F -> x');
app.addData(ds);
runEngagedStep(app, 12);
api = app.TabApi.time;
api.h.dd.Value = 1; api.h.dd.ValueChangedFcn(api.h.dd, []);
tc.verifyEmpty(lines_(api.h.ax1, 'data_x'));
tc.verifyEmpty(api.state().rmse_mm);
tc.verifyTrue(contains(api.h.note.Text, 'Dataset input F does not match run input'));
end

function testFreeRunOverlaysOnlyInputFreeDataset(tc)
% A dataset without an input column (input_signal '') overlays a free-release run, but never a driven run.
app = tc.TestData.app;
t = (0:0.01:1)';
ds = struct('name', 'noinput', 'label', source_label('TA_SIM'), 't_s', t, 'x_m', zeros(size(t)), 'input', [], ...
    'input_signal', '', 'units', 'SI', 'file', 'x.csv', 'io', 'none -> x', 'config', 'test', 'rows', numel(t), ...
    'notes', '', 'kind', 'timeseries');
app.addData(ds);
app.UI.subsystem.Value = app.Subsystems{1};
app.UI.preset.Value = 'demo_underdamped'; app.UI.preset.ValueChangedFcn(app.UI.preset, []);
app.UI.engaged.Value = 'Disengaged'; app.UI.engaged.ValueChangedFcn(app.UI.engaged, []);
app.UI.input.Value = 'Free release'; app.UI.input.ValueChangedFcn(app.UI.input, []);
app.UI.x0.Value = 20; app.UI.dur.Value = 2;
tc.verifyTrue(app.run());
api = app.TabApi.time;
api.h.dd.Value = 1; api.h.dd.ValueChangedFcn(api.h.dd, []);
tc.verifyNotEmpty(api.state().rmse_mm);
tc.verifyNumElements(lines_(api.h.ax1, 'data_x'), 1);
runEngagedStep(app, 2);                       % input ym: the no-input dataset must now be refused
api.h.dd.Value = 1; api.h.dd.ValueChangedFcn(api.h.dd, []);
tc.verifyEmpty(lines_(api.h.ax1, 'data_x'));
tc.verifyTrue(contains(api.h.note.Text, 'does not match run input'));
end

function testPeaksDatasetNeverOverlaid(tc)
app = tc.TestData.app;
app.addData(struct('name', 'peaks', 'label', source_label('REAL_OSCAR7'), 't_s', [], 'x_m', [], 'input', [], ...
    'input_signal', '', 'units', 'mm', 'file', 'p.csv', 'io', 'free -> peaks', 'config', 'OSCAR 7', 'rows', 6, ...
    'notes', '', 'kind', 'peaks'));
runEngagedStep(app, 2);
api = app.TabApi.time;
api.h.dd.Value = 1; api.h.dd.ValueChangedFcn(api.h.dd, []);
tc.verifyEmpty(lines_(api.h.ax1, 'data_x'));
tc.verifyTrue(contains(api.h.note.Text, 'no displacement column'));
end

function testMotorSwitchesAxes(tc)
app = tc.TestData.app;
app.UI.subsystem.Value = app.Subsystems{3};
app.UI.subsystem.ValueChangedFcn(app.UI.subsystem, []);
app.UI.input.Value = 'Step u (motor command)'; app.UI.input.ValueChangedFcn(app.UI.input, []);
app.UI.amp.Value = 1; app.UI.dur.Value = 1;
tc.verifyTrue(app.run());
api = app.TabApi.time;
tc.verifyTrue(contains(api.h.ax1.YLabel.String, 'omega'));
tc.verifyTrue(contains(api.h.ax2.YLabel.String, 'theta'));
tc.verifyEqual(lines_(api.h.ax1, 'model_w').YData(:), app.res.w(:), 'AbsTol', 1e-12);
end

function testFullTwinAndBlocksAndReset(tc)
app = tc.TestData.app;
app.UI.subsystem.Value = app.Subsystems{2};
app.UI.preset.Value = 'ta_engaged_required'; app.UI.preset.ValueChangedFcn(app.UI.preset, []);
app.UI.subsystem.ValueChangedFcn(app.UI.subsystem, []);
app.UI.input.Value = 'Step ym'; app.UI.input.ValueChangedFcn(app.UI.input, []);
app.UI.amp.Value = 10; app.UI.dur.Value = 1;
tc.verifyTrue(app.run());
api = app.TabApi.time;
tc.verifyNumElements(lines_(api.h.ax3, 'model_ahat'), 1);
tc.verifyNumElements(lines_(api.h.ax3, 'model_vf'), 1);
cases = {'Accelerometer alone', 'Step xdd (true acceleration)'; 'RC filter alone', 'Step va (filter input)'};
for i = 1:2
    app.UI.subsystem.Value = cases{i, 1}; app.UI.subsystem.ValueChangedFcn(app.UI.subsystem, []);
    app.UI.input.Value = cases{i, 2}; app.UI.input.ValueChangedFcn(app.UI.input, []);
    app.UI.amp.Value = 1; app.UI.dur.Value = 1;
    tc.verifyTrue(app.run());
    tc.verifyTrue(contains(api.h.ax1.YLabel.String, 'input'));
    tc.verifyTrue(contains(api.h.ax2.YLabel.String, 'output'));
end
app.reset();
tc.verifyEqual(api.state().mode, 'empty');
end

function testNoSolverCallInTabFile(tc)
f = fullfile(projRoot(), 'app', 'tab_time.m');
tc.verifyFalse(contains(fileread(f), 'ode45'), 'tab_time.m must not mention ode45 (solver name comes from res.solver)');
end
