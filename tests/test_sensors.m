function tests = test_sensors
%TEST_SENSORS  S5.3 / S5.4 verify: the virtual accelerometer and the RC low-pass filter.
%   S5.3  accel_rhs (2nd-order seismic sensor, a_hat = -wa^2 z) driven alone by a sine cart
%         acceleration through oscar_simulate('accel_only') and frf_by_simulation (which fits
%         whole steady-state cycles with frf_from_timeseries after discarding max(5 s, 10 tau)).
%         Checked against the closed form frf_theory('Ahat/Xdd') and against its analytic
%         values: gain -> 1 and phase -> 0 far below wa; gain = 1/(2 za) and phase = -90 deg at wa.
%   S5.4  rc_rhs (RC low-pass, R C vf' + vf = va) driven alone: gain 1/sqrt(2) and phase -45 deg at
%         fc = 1/(2 pi R C) (simulated), and the unit-step response against the closed form
%         vf(t) = 1 - exp(-(t - ts)/(R C)) written out in this file (independent of models/).
%   Sources: handout §8.2 (accelerometer), §8.3 (RC filter); PHYSICS_NOTES §7, §8; plan S5.3, S5.4.
%   Labels: the sensor and RC block are MODEL (virtual, not MPU-6050 settings, not wired to hardware).
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

% ---- S5.3 accelerometer -------------------------------------------------------------

function testAccelParamsAsSpecified(tc)
% The accelerometer and RC values used by every test below (handout / PHYSICS_NOTES §7-§8).
p = oscar_params('ta_engaged_required');
tc.verifyEqual(p.acc.wa, 800, 'RelTol', 1e-12);
tc.verifyEqual(p.acc.za, 0.02, 'RelTol', 1e-12);
tc.verifyEqual(p.rc.R, 1e4, 'RelTol', 1e-12);
tc.verifyEqual(p.rc.C, 1e-6, 'RelTol', 1e-12);
end

function testAccelLowFrequencyUnityGain(tc)
% Far below wa (2 Hz = 12.6 rad/s, r = 0.016): the reading follows the true acceleration.
% |H| = 1 - r^2 ~ 1 - 2.5e-4 and phase ~ -0.03 deg, so 1e-3 and 0.1 deg are safe.
% Simulated by ode45 (oscar_simulate 'accel_only'), fitted over whole steady-state cycles.
p = oscar_params('ta_engaged_required');
S = frf_by_simulation(p, 'Ahat/Xdd', 2);
tc.verifyLessThan(abs(S.mag - 1), 1e-3, 'accel gain at 2 Hz');
tc.verifyLessThan(abs(S.phase_deg), 0.1, 'accel phase at 2 Hz (deg)');
end

function testAccelResonanceGainAndPhase(tc)
% At w = wa (127.32 Hz): |H| = 1/(2 za) = 25 and phase = -90 deg, exactly for the
% second-order prototype. Transient: tau = 1/(za wa) = 62.5 ms; frf_by_simulation discards
% max(5 s, 10 tau) = 5 s (>= 10 tau), then fits 5 whole cycles. MaxStep is 1/(20 f) via
% oscar_simulate for sine inputs, so the ode45 step resolves the 800 rad/s dynamics.
p = oscar_params('ta_engaged_required');
fa = p.acc.wa/(2*pi);
S = frf_by_simulation(p, 'Ahat/Xdd', fa);
gainExpected = 1/(2*p.acc.za);                    % 25
tc.verifyLessThan(abs(S.mag/gainExpected - 1), 5e-3, 'accel gain at wa (relative)');
tc.verifyLessThan(abs(S.phase_deg - (-90)), 0.5, 'accel phase at wa (deg)');
end

function testAccelSimVsTheory(tc)
% Simulated gain/phase at 10, 100, 127.3 and 300 Hz against frf_theory('Ahat/Xdd'):
% gain within 0.5 %, phase within 0.5 deg. (Two independent routes: ode45 + fit vs closed form.)
p = oscar_params('ta_engaged_required');
f = [10 100 127.3 300];
S = frf_by_simulation(p, 'Ahat/Xdd', f);
T = frf_theory(p, 2*pi*f(:), 'Ahat/Xdd');
for k = 1:numel(f)
    tc.verifyLessThan(abs(S.mag(k)/T.mag(k) - 1), 5e-3, sprintf('accel gain at %g Hz (relative)', f(k)));
    tc.verifyLessThan(abs(S.phase_deg(k) - T.phase_deg(k)), 0.5, sprintf('accel phase at %g Hz (deg)', f(k)));
end
end

% ---- S5.4 RC filter -----------------------------------------------------------------

function testRcCornerGainAndPhase(tc)
% At fc = 1/(2 pi R C) = 15.915 Hz: |vf/va| = 1/sqrt(2) and phase = -45 deg (simulated).
% RC = 10 ms, so the 5 s transient discard in frf_by_simulation is 500 tau.
p = oscar_params('ta_engaged_required');
fc = 1/(2*pi*p.rc.R*p.rc.C);
tc.verifyEqual(fc, 15.9155, 'AbsTol', 1e-4);
S = frf_by_simulation(p, 'Vf/Va', fc);
tc.verifyLessThan(abs(S.mag/(1/sqrt(2)) - 1), 5e-3, 'RC gain at fc (relative)');
tc.verifyLessThan(abs(S.phase_deg - (-45)), 0.5, 'RC phase at fc (deg)');
end

function testRcStepMatchesClosedForm(tc)
% Unit step in va at ts. CROSS-CHECK: closed form vf(t) = 1 - exp(-(t - ts)/(R C)) is written
% out here, not taken from models/. Error must be < 1e-6 V; vf must be exactly 0 before the step.
p = oscar_params('ta_engaged_required');
ts = 0.02;
in = make_input('step_va', 'amp', 1, 't_s', ts);
res = oscar_simulate(p, in, [0 0.1], struct('subsystem', 'rc_only'));
RC = p.rc.R * p.rc.C;
t = res.t;
before = t < ts;
after = t >= ts;
vClosed = zeros(size(t));
vClosed(after) = 1 - exp(-(t(after) - ts)/RC);
tc.verifyLessThan(max(abs(res.vf - vClosed)), 1e-6, 'RC step error vs closed form (V)');
tc.verifyLessThan(max(abs(res.vf(before))), 1e-12, 'RC output before the step (V)');
end

% ---- S5.3 / S5.4 labels (honesty, CLAUDE.md) -------------------------------------------

function testSensorHeaderLabels(tc)
% The virtual blocks must say they are not the MPU-6050 (CLAUDE.md honesty requirement).
hAcc = evalc('help(''accel_rhs'')');
hRc = evalc('help(''rc_rhs'')');
tc.verifySubstring(hAcc, 'not MPU-6050 settings');
tc.verifySubstring(hRc, 'not wired to the MPU-6050');
end
