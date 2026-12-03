function tests = test_app_smoke
%TEST_APP_SMOKE  S6.9 end-to-end smoke test: one hidden app session, every tab working together.
%   Builds OscarTwinApp('Visible','off') once and drives it like a user would, through the public
%   app methods and the tab APIs. After every action no tab may report "update failed".
%   The GUI must reproduce the numbers the demo scripts print (it only calls the same functions):
%   - engaged ym step 10 mm on the TA cart (required model): x(end) = kc/(k0+kc)*10 mm = 5.000 mm (demo_cp2 S3.3 / S3.5a)
%   - full twin run fills the accelerometer and RC readouts; cart x identical to the cart-only run
%     (the sensor only reads the cart, demo_cp4 part 2)
%   - Frequency Response tab, TA X/F data point: pointwise wn 8.944 rad/s, zeta 0.2236 (demo_cp3 part 2)
%   - System Identification tab: the §9 table equals validation_table() (demo_validation)
%   - Experimental Data tab: every built-in dataset loads with its source label; Part A trial 1 as an
%     "Imported array (F)" input reproduces the TA file (RMSE < 0.2 mm; the sampled step ramps over 1 ms); export writes
%     the results CSV and params JSON to a temp folder
%   Source: IMPLEMENTATION_PLAN.md S6.9.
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

% ---- helpers -------------------------------------------------------------
function setCtl(ctl, val)
ctl.Value = val;
if ~isempty(ctl.ValueChangedFcn), ctl.ValueChangedFcn(ctl, []); end
end

function configure(app, subsystem, preset, engaged, input)
setCtl(app.UI.subsystem, subsystem);
setCtl(app.UI.preset, preset);
setCtl(app.UI.engaged, engaged);
setCtl(app.UI.input, input);
end

function noTabFailure(tc, app, what)
tc.verifyFalse(contains(app.UI.status.Text, 'update failed'), ...
    sprintf('%s: a tab failed to update: %s', what, app.UI.status.Text));
end

% ---- tests ---------------------------------------------------------------
function testEngagedStepSteadyState(tc)
app = tc.TestData.app;
configure(app, 'Cart (OSCAR)', 'ta_engaged_required', 'Engaged', 'Step ym');
app.UI.amp.Value = 10; app.UI.ts.Value = 0.2; app.UI.dur.Value = 60;
tc.verifyTrue(app.run(), 'engaged step run failed');
noTabFailure(tc, app, 'engaged step');
p = app.p;
tc.verifyEqual(1000*app.res.x(end), 1000*p.kc/(p.k0 + p.kc)*0.010, 'AbsTol', 5e-3);
tc.verifyEqual(1000*app.res.x(end), 5.000, 'AbsTol', 5e-3);
end

function testFullTwinReadsOnly(tc)
app = tc.TestData.app;
configure(app, 'Cart (OSCAR)', 'ta_engaged_required', 'Engaged', 'Step ym');
app.UI.amp.Value = 10; app.UI.ts.Value = 0.2; app.UI.dur.Value = 2;
tc.verifyTrue(app.run());
xCart = app.res.x; tCart = app.res.t;
setCtl(app.UI.subsystem, 'Full twin (cart + accelerometer + RC)');
setCtl(app.UI.input, 'Step ym');
app.UI.amp.Value = 10; app.UI.ts.Value = 0.2; app.UI.dur.Value = 2;
tc.verifyTrue(app.run(), 'full twin run failed');
noTabFailure(tc, app, 'full twin');
tc.verifyNotEmpty(app.res.ahat);
tc.verifyNotEmpty(app.res.vf);
tc.verifyNotEqual(app.UI.ro_ahat.Text, '—');
tc.verifyNotEqual(app.UI.ro_vf.Text, '—');
xFull = interp1(app.res.t, app.res.x, tCart);
tc.verifyLessThan(max(abs(xFull - xCart)), 1e-7, 'the sensor must not change the cart motion');
end

function testEveryTabUpdatesAfterEverySubsystem(tc)
app = tc.TestData.app;
cases = {'Cart (OSCAR)', 'oscar7_1200g_medium', 'Disengaged', 'Free release'; ...
    'Cart (OSCAR)', 'ta_partA_c4', 'Disengaged', 'Step F'; ...
    'DC motor alone', 'ta_engaged_required', 'Engaged', 'Step u (motor command)'; ...
    'Accelerometer alone', 'ta_engaged_required', 'Engaged', 'Sine xdd (true acceleration)'; ...
    'RC filter alone', 'ta_engaged_required', 'Engaged', 'Step va (filter input)'};
for i = 1:size(cases, 1)
    configure(app, cases{i, :});
    app.UI.amp.Value = 1; app.UI.freq.Value = 2; app.UI.dur.Value = 1;
    tc.verifyTrue(app.run(), sprintf('%s / %s failed', cases{i, 1}, cases{i, 4}));
    noTabFailure(tc, app, sprintf('%s / %s', cases{i, 1}, cases{i, 4}));
    app.holdCurrent(); noTabFailure(tc, app, 'hold');
end
app.clearHeld(); noTabFailure(tc, app, 'clear held');
app.reset(); noTabFailure(tc, app, 'reset');
end

function testFrfTabXFPointwise(tc)
app = tc.TestData.app;
setCtl(app.UI.subsystem, 'Cart (OSCAR)');
setCtl(app.UI.preset, 'ta_partA_c4');
api = app.TabApi.frf;
api.selectIo('X/F');
r = api.select(1.5);                      % a TA X/F data frequency [Hz]
tc.verifyEqual(r.wn, 8.944, 'AbsTol', 0.02);
tc.verifyEqual(r.zeta, 0.2236, 'AbsTol', 0.005);
r = api.selectIo('X/U');
tc.verifyFalse(r.available);
end

function testIdentSection9EqualsValidationTable(tc)
app = tc.TestData.app;
R = validation_table();
tc.verifyGreaterThanOrEqual(numel(R), 5);
api = app.TabApi.ident;
tc.verifyTrue(isfield(api, 'tables'));
D = api.tables.sec9.Data;
tc.verifyEqual(height(D), numel(R));
tc.verifyEqual(string(D.wn_text), string({R.wn_text}'));
end

function testDataTabBuiltinsImportedRunAndExport(tc)
app = tc.TestData.app;
api = app.TabApi.data;
names = api.builtinNames();
tc.verifyNotEmpty(names);
for i = 1:numel(names)
    ds = api.loadBuiltin(names{i});
    tc.verifyTrue(all(isfield(ds, {'name', 'label', 't_s', 'x_m', 'input', 'input_signal', 'units', ...
        'file', 'io', 'config', 'rows', 'notes', 'kind'})), names{i});
    tc.verifyTrue(any(startsWith(ds.label, {'REAL OSCAR', 'TA SIMULATION'})), names{i});
end
noTabFailure(tc, app, 'load builtins');
ds = api.loadBuiltin('partA_trial1');
configure(app, 'Cart (OSCAR)', 'ta_partA_c4', 'Disengaged', 'Imported array (F)');
app.UI.x0.Value = 0; app.UI.v0.Value = 0;   % the TA trial starts at rest; earlier tests leave x0 = 20 mm (gave 2.33 mm RMSE)
app.UI.dur.Value = ds.t_s(end);
tc.verifyTrue(app.run(), 'imported-array run failed');
noTabFailure(tc, app, 'imported run');
cmp = compare_model_data(app.res, struct('t_s', ds.t_s, 'x_m', ds.x_m, 'label', ds.label));
tc.verifyLessThan(cmp.rmse_mm, 0.2);   % sampled step: the array input ramps over one 1 ms sample (exact step input gives 2e-8 mm)
d = tempname; mkdir(d);
cleanup = onCleanup(@() rmdir(d, 's'));
out = api.exportTo(d);
tc.verifyTrue(isfile(out.results));
tc.verifyTrue(isfile(out.params));
end
