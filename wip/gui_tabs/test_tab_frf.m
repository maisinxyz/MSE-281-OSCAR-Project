function tests = test_tab_frf
%TEST_TAB_FRF  S6.5 verify: Frequency Response tab (app/tab_frf.m) selection and readout.
%   Builds the app hidden, drives the tab through its api (select, click) and its controls, and
%   compares what the readout shows with analysis/pointwise_id called directly, so the tab adds
%   no identification logic of its own (CLAUDE.md rule 5).
%   - normalized prototype at r = 1: phi = -90 deg (1e-6), zeta_est = 1/(2M) = chosen zeta
%   - X/F with the TA preset at a data frequency: wn ~ 8.944 rad/s, zeta ~ 0.2236 (TA SIMULATION data)
%   - X/Ym Case C: 'not reliably identifiable'; X/U: not available, nothing plotted
%   - magnitude YLabel carries the units of each ioType
%   - tab_frf.m contains no ode45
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

function setIo(app, key)
ui = app.TabApi.frf.handles().ui;
ui.io.Value = key;
ui.io.ValueChangedFcn(ui.io, []);
end

function usePreset(app, name)
app.UI.preset.Value = name;
app.UI.preset.ValueChangedFcn(app.UI.preset, []);   % reloads controls and refreshes the tabs
end

function testNormalizedAtWn(tc)
app = tc.TestData.app;
api = app.TabApi.frf; ui = api.handles().ui;
setIo(app, 'normalized');
ui.zeta.Value = 0.2; ui.zeta.ValueChangedFcn(ui.zeta, []);
api.select(1);                           % r = 1
s = api.state();
tc.verifyEqual(s.phi_deg, -90, 'AbsTol', 1e-6);
tc.verifyEqual(s.zeta, 1/(2*s.M), 'RelTol', 1e-9);
tc.verifyEqual(s.zeta, 0.2, 'AbsTol', 1e-9);
tc.verifyEqual(s.wn, 1, 'AbsTol', 1e-9);
tc.verifyEqual(s.one_minus_a, 1, 'AbsTol', 1e-9);   % a = 0 at r = 1: 1 - a = 1 = r^2
% the same through a simulated click on the theory line
line = api.handles().line_mag;
line.ButtonDownFcn(line, struct('IntersectionPoint', [1.0 1 0]));
s2 = api.state();
tc.verifyEqual(s2.phi_deg, -90, 'AbsTol', 2);      % nearest grid point
tc.verifyEqual(api.handles().mark_phase.YData, s2.phi_deg, 'AbsTol', 1e-9);
end

function testXFTaDataPoint(tc)
app = tc.TestData.app;
usePreset(app, 'ta_partA_c4');
api = app.TabApi.frf; ui = api.handles().ui;
setIo(app, 'X/F');
ui.useDat.Value = true; ui.dat.Value = true;
SF = load_lab2_summary('XF');
f0 = SF.f_Hz(3);
api.select(f0 * 1.01);                   % within 5 %: snaps to the data frequency
s = api.state();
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
api.select(f0);
s = api.state();
tc.verifyFalse(s.fromData);
tc.verifyEqual(s.wn, 8.944, 'AbsTol', 0.01);
tc.verifyEqual(s.zeta, 0.2236, 'AbsTol', 0.001);
ui.useDat.Value = true;
end

function testTheoryReadoutEqualsPointwise(tc)
app = tc.TestData.app;
usePreset(app, 'ta_engaged_required');
api = app.TabApi.frf; ui = api.handles().ui;
setIo(app, 'X/Ym');
ui.dat.Value = false;
api.select(1.7);
s = api.state();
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
ui.dat.Value = true;
end

function testCaseCNotIdentifiable(tc)
app = tc.TestData.app;
usePreset(app, 'ta_caseC');
api = app.TabApi.frf; ui = api.handles().ui;
setIo(app, 'X/Ym_caseC');
api.select(2.0);
s = api.state();
tc.verifyTrue(contains(s.zeta_text, 'not reliably identifiable'));
tc.verifyTrue(contains(ui.ro_zeta.Text, 'not reliably identifiable'));
tc.verifyTrue(contains(ui.ro_wn.Text, 'not reliably identifiable'));
tc.verifyTrue(isnan(s.zeta) || ~s.identifiable);
tc.verifyTrue(any(contains(s.order_lines, 'Hypothesis')));
end

function testXUNotAvailable(tc)
app = tc.TestData.app;
api = app.TabApi.frf; ui = api.handles().ui; hd = api.handles();
setIo(app, 'X/U');
s = api.state();
tc.verifyFalse(s.available);
tc.verifyTrue(contains(ui.ro_zeta.Text, 'not available'));
tc.verifyEmpty(findobj(hd.ax_mag, 'Type', 'line'));
tc.verifyEmpty(findobj(hd.ax_phase, 'Type', 'line'));
tc.verifyTrue(contains(hd.ax_mag.Title.String, 'not available'));
api.select(1);                            % must not error or plot
tc.verifyEmpty(findobj(hd.ax_mag, 'Type', 'line'));
end

function testYLabelUnitsPerIoType(tc)
app = tc.TestData.app;
usePreset(app, 'ta_caseC');
api = app.TabApi.frf; hd = api.handles();
cases = {'X/F', 'mm/N'; 'X/Ym', 'mm/mm'; 'X/Ym_caseC', 'mm/mm'; 'normalized', 'dimensionless'; ...
    'Omega/U', 'rad/s per unit command'; 'Theta/U', 'rad per unit command'; ...
    'Ahat/Xdd', '(m/s^2)/(m/s^2)'; 'Vf/Va', 'V/V'; 'Vf/Xdd', 'V per m/s^2'};
for i = 1:size(cases, 1)
    setIo(app, cases{i, 1});
    yl = hd.ax_mag.YLabel.String;
    tc.verifyTrue(contains(yl, cases{i, 2}), sprintf('%s: YLabel "%s" lacks "%s"', cases{i, 1}, yl, cases{i, 2}));
    api.select(api.state().x);            % selection works for every available pair
    tc.verifyTrue(api.state().available);
    tc.verifyNotEmpty(api.state().order_lines);
end
% refused order hypotheses are shown as such
setIo(app, 'normalized');
tc.verifyTrue(any(contains(api.state().order_lines, 'refused')));
end

function testSimulationPointsOnlyWhereSupported(tc)
app = tc.TestData.app;
usePreset(app, 'ta_engaged_required');
api = app.TabApi.frf; ui = api.handles().ui; hd = api.handles();
setIo(app, 'Vf/Va');
ui.sim.Value = true; ui.sim.ValueChangedFcn(ui.sim, []);
nSim = numel(findobj(hd.ax_mag, 'Marker', 's'));
tc.verifyEqual(nSim, 1);                  % one line object of 5 simulated points
setIo(app, 'Vf/Xdd');                     % not supported by frf_by_simulation: theory only
tc.verifyEmpty(findobj(hd.ax_mag, 'Marker', 's'));
ui.sim.Value = false; ui.sim.ValueChangedFcn(ui.sim, []);
end

function testNoOde45InTab(tc)
src = fileread(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'app', 'tab_frf.m'));
tc.verifyFalse(contains(src, 'ode45'));
end
