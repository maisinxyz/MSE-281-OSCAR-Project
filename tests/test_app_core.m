function tests = test_app_core
%TEST_APP_CORE  S6.1-S6.3 verify: the GUI core builds hidden, its Run equals a direct oscar_simulate call.
%   The app is built with 'Visible','off' (works under matlab -batch). Every check compares what the
%   GUI produced (app.res, readouts) with the project functions called directly, so the GUI adds no
%   physics of its own (CLAUDE.md rule 5).
%   - S6.1: all six tabs exist; the figure can be resized.
%   - S6.2: Free release of the demo_underdamped preset with x0 = 30 mm equals demo_cp1's call
%           oscar_simulate(oscar_params('demo_underdamped'), make_input('free','x0',0.030), [0 1]).
%   - S6.3: every subsystem x input type combination runs; field bounds reject bad values;
%           user edits become 'user override' sources while untouched fields keep theirs;
%           D9 warning for friction ON with an OSCAR 7 preset; the app file contains no ode45 or equations.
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

function testTabsAndResize(tc)
app = tc.TestData.app;
titles = arrayfun(@(t) t.Title, app.TabGroup.Children, 'UniformOutput', false);
tc.verifyEqual(titles(:)', {'Simulate', 'Time Response', 'Frequency Response', 's-Plane', ...
    'Identification', 'Lab Data'});
app.UIFigure.Position(3:4) = [900 600]; drawnow;
app.UIFigure.Position(3:4) = [1360 820]; drawnow;
tc.verifyTrue(isvalid(app.UIFigure));
end

function testFreeReleaseMatchesDemoCp1(tc)
app = tc.TestData.app;
app.UI.subsystem.Value = app.Subsystems{1};
app.UI.preset.Value = 'demo_underdamped';
app.UI.preset.ValueChangedFcn(app.UI.preset, []);
app.UI.engaged.Value = 'Disengaged'; app.UI.engaged.ValueChangedFcn(app.UI.engaged, []);
app.UI.input.Value = 'Free release';
app.UI.x0.Value = 30; app.UI.v0.Value = 0; app.UI.dur.Value = 1;
tc.verifyTrue(app.run(), 'run failed');
ref = oscar_simulate(oscar_params('demo_underdamped'), make_input('free', 'x0', 0.030), [0 1]);
tc.verifyEqual(app.res.t, ref.t, 'AbsTol', 1e-12);
tc.verifyEqual(app.res.x, ref.x, 'AbsTol', 1e-12, 'GUI run differs from demo_cp1''s call');
tc.verifyEqual(app.UI.ro_x.Text, fmt_qty(ref.x(end), 'm', max(abs(ref.x))));   % readable units, e.g. '-1.234 mm'
tc.verifyEqual(app.p.src.c0, oscar_params('demo_underdamped').src.c0);   % untouched -> source kept
end

function testAllSubsystemsAndInputsRun(tc)
app = tc.TestData.app;
cases = { ...
    'Cart (OSCAR)', 'ta_engaged_required', 'Engaged', {'Free release', 'Step ym', 'Sine ym', 'Motor voltage step (crank)'}; ...
    'Cart (OSCAR)', 'ta_partA_c4', 'Disengaged', {'Free release', 'Step F', 'Sine F'}; ...
    'Full twin (cart + accelerometer + RC)', 'ta_engaged_required', 'Engaged', {'Step ym', 'Sine ym'}; ...
    'DC motor alone', 'ta_engaged_required', 'Engaged', {'Step u (motor command)', 'Sine u (motor command)'}; ...
    'Accelerometer alone', 'ta_engaged_required', 'Engaged', {'Step xdd (true acceleration)', 'Sine xdd (true acceleration)'}; ...
    'RC filter alone', 'ta_engaged_required', 'Engaged', {'Step va (filter input)', 'Sine va (filter input)'}};
for i = 1:size(cases, 1)
    app.UI.subsystem.Value = cases{i, 1};
    app.UI.preset.Value = cases{i, 2}; app.UI.preset.ValueChangedFcn(app.UI.preset, []);
    app.UI.subsystem.ValueChangedFcn(app.UI.subsystem, []);
    app.UI.engaged.Value = cases{i, 3}; app.UI.engaged.ValueChangedFcn(app.UI.engaged, []);
    for j = 1:numel(cases{i, 4})
        app.UI.input.Value = cases{i, 4}{j}; app.UI.input.ValueChangedFcn(app.UI.input, []);
        app.UI.amp.Value = 1; app.UI.freq.Value = 2; app.UI.dur.Value = 1;
        ok = app.run();
        msg = '';
        if ~ok, msg = app.lastError.message; end
        tc.verifyTrue(ok, sprintf('%s / %s failed: %s', cases{i, 1}, cases{i, 4}{j}, msg));
    end
end
end

function testEngagedStepMatchesDirectCall(tc)
app = tc.TestData.app;
app.UI.subsystem.Value = app.Subsystems{1};
app.UI.preset.Value = 'ta_engaged_required'; app.UI.preset.ValueChangedFcn(app.UI.preset, []);
app.UI.subsystem.ValueChangedFcn(app.UI.subsystem, []);
app.UI.input.Value = 'Step ym'; app.UI.input.ValueChangedFcn(app.UI.input, []);
app.UI.amp.Value = 10; app.UI.ts.Value = 0.1; app.UI.x0.Value = 0; app.UI.v0.Value = 0; app.UI.dur.Value = 2;
tc.verifyTrue(app.run());
ref = oscar_simulate(oscar_params('ta_engaged_required'), make_input('step_ym', 'Y0', 0.010, 't_s', 0.1), [0 2]);
tc.verifyEqual(app.res.x, ref.x, 'AbsTol', 1e-12);
end

function testUserOverrideAndBounds(tc)
app = tc.TestData.app;
app.UI.preset.Value = 'ta_partA_c4'; app.UI.preset.ValueChangedFcn(app.UI.preset, []);
app.UI.c0.Value = 20;
pp = app.buildParams();
tc.verifyEqual(pp.c0, 20);
tc.verifyEqual(pp.src.c0, 'user override');
tc.verifyTrue(startsWith(pp.src.k0, 'TA SIMULATION'));
tc.verifyError(@() set(app.UI.m, 'Value', -1), 'MATLAB:ui:NumericEditField:invalidValue');
end

function testFrictionD9Warning(tc)
app = tc.TestData.app;
app.UI.preset.Value = 'oscar7_1200g_medium'; app.UI.preset.ValueChangedFcn(app.UI.preset, []);
app.UI.fricOn.Value = true;
[~, w] = app.buildParams();
tc.verifyTrue(contains(w, 'D9'));
app.UI.fricOn.Value = false;
[~, w] = app.buildParams();
tc.verifyEmpty(w);
end

function testNoPhysicsInAppFile(tc)
root = fileparts(fileparts(mfilename('fullpath')));
txt = fileread(fullfile(root, 'app', 'OscarTwinApp.m'));
code = regexprep(txt, '%[^\n]*', '');                       % strip comments
tc.verifyEmpty(regexp(code, 'ode45\(|ode23|/\s*p\.m\b|sqrt\(\s*k|sqrt\(p\.', 'match'), ...
    'OscarTwinApp.m must only call models/ and analysis/ functions (CLAUDE.md rule 5)');
end
