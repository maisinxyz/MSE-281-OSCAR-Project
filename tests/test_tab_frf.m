function tests = test_tab_frf
%TEST_TAB_FRF  S6.5 verify: Frequency Response tab (app/tab_frf.m) selection and readout.
%   Builds the app hidden, drives the tab only through its public api (selectIo, selectFrequency, select,
%   click, setSimFactors, state, handles) and its controls, and compares what the readout shows with
%   analysis/pointwise_id called directly, so the tab adds no identification logic of its own (rule 5).
%   - S6.5 verify condition, normalized prototype (zeta 0.2 and the TA value 2/(2 sqrt 80)):
%     selecting w = wn (r = 1) gives phi = -90 deg and zeta_est = 1/(2M)
%   - the same with the TA engaged preset on X/Ym: w = wn = sqrt(80) rad/s gives phi = -90 deg,
%     zeta_est = 1/(2M) = c0/(2 sqrt(80)) = 0.0447 (required model, cm = 0)
%   - X/F with the TA cart at a data frequency: wn ~ 8.944 rad/s, zeta ~ 0.2236 (TA SIMULATION data)
%   - X/Ym Case C: identifiable = false, 'not reliably identifiable'; its denominator zeta with
%     c0 + cm = 2.0 is 0.1118 (shown only as the pole property, never as a pointwise result)
%   - X/U: 'not available: no PWM data', nothing plotted, selection does not error
%   - magnitude YLabel carries the units of each ioType; data markers appear only for the matching I/O
%   - update() works with app.res empty and follows the preset; clicking is wired (ButtonDownFcn, HitTest)
%   - dropdown / legend texts use the pretty names (X/Yₘ); the keys ('X/Ym', ...) are unchanged
%   - tab_frf.m contains no ode45 and no sqrt( equations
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

function usePreset(app, name)
app.UI.preset.Value = name;
app.UI.preset.ValueChangedFcn(app.UI.preset, []);   % reloads controls and refreshes the tabs
end

function setDataOn(api, tf)
ui = api.handles().ui;
ui.dat.Value = tf; ui.dat.ValueChangedFcn(ui.dat, []);
end

function setZeta(api, z)
ui = api.handles().ui;
ui.zeta.Value = z; ui.zeta.ValueChangedFcn(ui.zeta, []);
end

function testUpdateWithoutResultsAndDropdown(tc)
app = tc.TestData.app;
api = app.TabApi.frf; ui = api.handles().ui;
tc.verifyEmpty(app.res);                          % no run yet: the tab must not need app.res
api.update();                                     % never errors
tc.verifyTrue(api.state().available);
keys = {'X/F', 'X/Ym', 'X/Ym_caseC', 'normalized', 'Omega/U', 'Theta/U', 'Ahat/Xdd', 'Vf/Va', 'Vf/Xdd', 'X/U'};
tc.verifyEqual(ui.io.ItemsData(:)', keys);
txt = ui.io.Items;
tc.verifyTrue(contains(txt{1}, 'force') && contains(txt{2}, 'Yₘ') && contains(txt{end}, 'PWM') ...
    && contains(txt{end}, 'not available'));       % every item names its input
% follows the preset
usePreset(app, 'ta_engaged_required');
api.selectIo('X/Ym');
tc.verifyTrue(contains(api.handles().line_mag.DisplayName, 'ta_engaged_required'));
usePreset(app, 'ta_caseC');
api.update();
tc.verifyTrue(contains(api.handles().line_mag.DisplayName, 'ta_caseC'));
tc.verifyError(@() api.selectIo('X/Q'), 'tab_frf:unknownIo');
end

function testNormalizedAtWn(tc)
app = tc.TestData.app;
api = app.TabApi.frf;
api.selectIo('normalized');
for z = [0.2, 2/(2*sqrt(80))]
    setZeta(api, z);
    s = api.selectFrequency(1);                      % r = w/wn = 1
    tc.verifyTrue(s.available);
    tc.verifyEqual(s.phi_deg, -90, 'AbsTol', 1e-6);
    tc.verifyEqual(s.zeta, 1/(2*s.M), 'RelTol', 1e-9);
    tc.verifyEqual(s.zeta, z, 'AbsTol', 1e-9);
    tc.verifyEqual(s.wn, 1, 'AbsTol', 1e-9);
    tc.verifyEqual(s.one_minus_a, 1, 'AbsTol', 1e-9);   % a = 0 at r = 1: 1 - a = 1 = r^2
    tc.verifyTrue(s.identifiable);
end
% the same through a simulated click on the theory line (nearest curve point)
hd = api.handles();
tc.verifyTrue(isa(hd.line_mag.ButtonDownFcn, 'function_handle'));
tc.verifyTrue(isa(hd.ax_mag.ButtonDownFcn, 'function_handle'));
tc.verifyTrue(isa(hd.line_phase.ButtonDownFcn, 'function_handle'));
tc.verifyEqual(char(hd.line_mag.HitTest), 'on');
tc.verifyEqual(char(hd.line_mag.PickableParts), 'visible');
hd.line_mag.ButtonDownFcn(hd.line_mag, struct('IntersectionPoint', [1.0 1 0]));
s2 = api.state();
tc.verifyEqual(s2.phi_deg, -90, 'AbsTol', 2);      % nearest grid point of the 600-point curve
hd = api.handles();
tc.verifyEqual(hd.mark_phase.YData, s2.phi_deg, 'AbsTol', 1e-9);
tc.verifyEqual(hd.mark_phase.XData, s2.x, 'AbsTol', 1e-12);
s3 = api.click(0.5);                               % api.click does the same without an event
tc.verifyEqual(s3.x, 0.5, 'RelTol', 0.02);
end

function testTaEngagedXYmAtWn(tc)
% S6.5 verify on a preset: X/Ym of the TA engaged (required) model, w = wn
app = tc.TestData.app;
usePreset(app, 'ta_engaged_required');
api = app.TabApi.frf;
api.selectIo('X/Ym');
setDataOn(api, false);                             % no snapping to the Case C sweep points
wn = sqrt(80);  zeta = 0.8/(2*sqrt(80));           % formulas written here, not taken from the tab
s = api.selectFrequency(wn);
tc.verifyFalse(s.fromData);
tc.verifyEqual(s.phi_deg, -90, 'AbsTol', 1e-6);
tc.verifyEqual(s.zeta, 1/(2*s.M), 'RelTol', 1e-9);
tc.verifyEqual(s.zeta, zeta, 'RelTol', 1e-9);
tc.verifyEqual(s.wn, wn, 'RelTol', 1e-9);
tc.verifyEqual(s.w, wn, 'RelTol', 1e-12);
tc.verifyTrue(contains(api.handles().ui.ro_phi.Text, '-90'));
tc.verifyTrue(any(contains(s.order_lines, 'Hypothesis')));
setDataOn(api, true);
end

function testXFTaDataPoint(tc)
app = tc.TestData.app;
usePreset(app, 'ta_partA_c4');
api = app.TabApi.frf; ui = api.handles().ui;
api.selectIo('X/F');
setDataOn(api, true);
ui.useDat.Value = true;
SF = load_lab2_summary('XF');
f0 = SF.f_Hz(3);
s = api.select(f0 * 1.01);                         % within 5 %: snaps to the data frequency
tc.verifyTrue(s.fromData);
tc.verifyEqual(s.f_Hz, f0, 'AbsTol', 1e-12);
tc.verifyEqual(s.wn, 8.944, 'AbsTol', 0.02);
tc.verifyEqual(s.zeta, 0.2236, 'AbsTol', 0.005);
tc.verifyTrue(contains(s.source, source_label('TA_SIM')));
% equals pointwise_id on the data point directly
pw = pointwise_id(SF.gain_m_per_N(3)*exp(1i*deg2rad(SF.phase_deg(3))), SF.w_rad_s(3), 1/SF.params.k_N_m, 'X/F');
tc.verifyEqual(s.wn, pw.wn, 'RelTol', 1e-12);
tc.verifyEqual(s.zeta, pw.zeta, 'RelTol', 1e-12);
tc.verifyEqual(s.M, pw.M, 'RelTol', 1e-12);
% with 'use data' off the same frequency reads from theory (TA preset = same cart: same wn, zeta)
ui.useDat.Value = false; ui.useDat.ValueChangedFcn(ui.useDat, []);
s = api.select(f0);
tc.verifyFalse(s.fromData);
tc.verifyEqual(s.wn, 8.944, 'AbsTol', 0.01);
tc.verifyEqual(s.zeta, 0.2236, 'AbsTol', 0.001);
ui.useDat.Value = true;
end

function testTheoryReadoutEqualsPointwise(tc)
app = tc.TestData.app;
usePreset(app, 'ta_engaged_required');
api = app.TabApi.frf;
api.selectIo('X/Ym');
setDataOn(api, false);
s = api.select(1.7);
p = app.buildParams();
F = frf_theory(p, 2*pi*s.f_Hz, 'X/Ym');
pw = pointwise_id(F.H, F.w, F.H0, 'X/Ym');
tc.verifyEqual([s.M s.phi_deg s.a s.one_minus_a s.wn s.zeta], ...
    [pw.M pw.phi_deg pw.a pw.one_minus_a pw.wn pw.zeta], 'RelTol', 1e-10);
tc.verifyFalse(s.fromData);
% ideal prototype: the estimate is the model's own wn, zeta
pz = poles_zeros(p, 'engaged');
tc.verifyEqual(s.wn, pz.wn(1), 'RelTol', 1e-8);
tc.verifyEqual(s.zeta, pz.zeta(1), 'RelTol', 1e-8);
setDataOn(api, true);
end

function testCaseCNotIdentifiable(tc)
app = tc.TestData.app;
usePreset(app, 'ta_caseC');
api = app.TabApi.frf; ui = api.handles().ui;
api.selectIo('X/Ym_caseC');
s = api.selectFrequency(2*pi*2.0);                 % 2 Hz = a TA data frequency: snaps to the data point
tc.verifyTrue(s.fromData);
tc.verifyTrue(contains(s.source, source_label('TA_SIM')));
tc.verifyFalse(s.identifiable);
tc.verifyFalse(s.valid);
tc.verifyTrue(contains(s.zeta_text, 'not reliably identifiable'));
tc.verifyTrue(contains(ui.ro_zeta.Text, 'not reliably identifiable'));
tc.verifyTrue(contains(ui.ro_wn.Text, 'not reliably identifiable'));
tc.verifyTrue(any(contains(s.order_lines, 'Hypothesis')));
% theory point of the same pair: also refused (Case C has a zero, it is not the 2nd-order prototype)
setDataOn(api, false);
s = api.selectFrequency(2*pi*1.3);
tc.verifyFalse(s.identifiable);
tc.verifyTrue(contains(ui.ro_zeta.Text, 'not reliably identifiable'));
% context: the Case C denominator has zeta = (c0 + cm)/(2 sqrt(m (k0 + kc))) = 2/(2 sqrt 80) = 0.1118
pz = poles_zeros(app.buildParams(), 'caseC');
tc.verifyEqual(pz.zeta(1), 2/(2*sqrt(80)), 'AbsTol', 1e-9);
setDataOn(api, true);
end

function testXUNotAvailable(tc)
app = tc.TestData.app;
api = app.TabApi.frf; ui = api.handles().ui;
s = api.selectIo('X/U');
hd = api.handles();
tc.verifyFalse(s.available);
tc.verifyTrue(contains(ui.ro_zeta.Text, 'not available: no PWM data'));
tc.verifyTrue(contains(ui.ro_zeta.Text, 'TA simulation'));
tc.verifyEmpty(findobj(hd.ax_mag, 'Type', 'line'));
tc.verifyEmpty(findobj(hd.ax_phase, 'Type', 'line'));
tc.verifyTrue(contains(hd.ax_mag.Title.String, 'not available'));
s = api.select(1);                                 % must not error or plot
tc.verifyFalse(s.available);
s = api.selectFrequency(3);
tc.verifyFalse(s.available);
s = api.click(1);
tc.verifyEmpty(findobj(hd.ax_mag, 'Type', 'line'));
tc.verifyTrue(any(contains(s.order_lines, 'not available')));
api.update();                                      % stays unavailable after a refresh
tc.verifyFalse(api.state().available);
s = api.selectIo('X/F');                           % and recovers
tc.verifyTrue(s.available);
tc.verifyNotEmpty(findobj(api.handles().ax_mag, 'Type', 'line'));
end

function testYLabelUnitsAndDataOnlyForMatchingIo(tc)
app = tc.TestData.app;
usePreset(app, 'ta_caseC');
api = app.TabApi.frf; hd = api.handles();
setDataOn(api, true);
cases = {'X/F', 'mm/N'; 'X/Ym', 'mm/mm'; 'X/Ym_caseC', 'mm/mm'; 'normalized', 'dimensionless'; ...
    'Omega/U', 'rad/s per unit command'; 'Theta/U', 'rad per unit command'; ...
    'Ahat/Xdd', '(m/s^2)/(m/s^2)'; 'Vf/Va', 'V/V'; 'Vf/Xdd', 'V per m/s^2'};
withData = {'X/F', 'X/Ym', 'X/Ym_caseC'};
for i = 1:size(cases, 1)
    io = cases{i, 1};
    s = api.selectIo(io);
    yl = hd.ax_mag.YLabel.String;
    tc.verifyTrue(contains(yl, cases{i, 2}), sprintf('%s: YLabel "%s" lacks "%s"', io, yl, cases{i, 2}));
    tc.verifyTrue(contains(hd.ax_phase.YLabel.String, 'deg'));
    tc.verifyTrue(strcmp(hd.ax_mag.XScale, 'log') && strcmp(hd.ax_mag.YScale, 'log'));
    s = api.select(s.x);                           % selection works for every available pair
    tc.verifyTrue(s.available);
    tc.verifyNotEmpty(s.order_lines);
    nData = numel(findobj(hd.ax_mag, 'Marker', 'd'));
    tc.verifyEqual(nData, double(any(strcmp(io, withData))), sprintf('%s: data markers', io));
end
% refused order hypotheses are shown as such
api.selectIo('normalized');
tc.verifyTrue(any(contains(api.state().order_lines, 'refused')));
% legend names the data source for X/F and X/Ym
api.selectIo('X/F');
d = findobj(hd.ax_mag, 'Marker', 'd');
tc.verifyTrue(contains(d.DisplayName, source_label('TA_SIM')) && contains(d.DisplayName, 'X/F'));
api.selectIo('X/Ym');
d = findobj(hd.ax_mag, 'Marker', 'd');
tc.verifyTrue(contains(d.DisplayName, source_label('TA_SIM')) && contains(d.DisplayName, 'X/Yₘ'));
end

function testSimulationPointsOnlyWhereSupported(tc)
app = tc.TestData.app;
usePreset(app, 'ta_engaged_required');
api = app.TabApi.frf; ui = api.handles().ui; hd = api.handles();
api.setSimFactors([0.5 2]);                        % two frequencies keep the test fast
api.selectIo('Vf/Va');
ui.sim.Value = true; ui.sim.ValueChangedFcn(ui.sim, []);
sims = findobj(hd.ax_mag, 'Marker', 's');
tc.verifyEqual(numel(sims), 1);                    % one line object ...
tc.verifyEqual(numel(sims.XData), 2);              % ... of two simulated points
tc.verifyTrue(contains(sims.DisplayName, 'MODEL'));
api.selectIo('Vf/Xdd');                            % not supported by frf_by_simulation: theory only
tc.verifyEmpty(findobj(hd.ax_mag, 'Marker', 's'));
tc.verifyTrue(api.state().available);
api.selectIo('normalized');                        % no simulation for the prototype
tc.verifyEmpty(findobj(hd.ax_mag, 'Marker', 's'));
ui.sim.Value = false; ui.sim.ValueChangedFcn(ui.sim, []);
api.setSimFactors([0.4 0.7 1 1.4 2.5]);
end

function testNoOde45OrEquationsInTab(tc)
src = fileread(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'app', 'tab_frf.m'));
tc.verifyFalse(contains(src, 'ode45'));
tc.verifyFalse(contains(src, 'sqrt('));
end
