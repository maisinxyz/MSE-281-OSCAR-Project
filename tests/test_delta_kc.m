function tests = test_delta_kc
%TEST_DELTA_KC  S3.8 verify: Delta k and Delta c are reported as NOT reliably identifiable for OSCAR 7.
%   Checks (plan S3.8):
%   - value_oscar7 is NaN for both quantities (no number is invented);
%   - status text is exact; the reason names the TA SIMULATION, the 80 N/m Lab 2 total stiffness
%     and the OSCAR 7 k0 read from oscar_params (never typed in);
%   - the TA Case C settings quoted equal the presets (kc = km = 40 N/m, cm = 1.2 N*s/m);
%   - labels: the TA settings carry source_label('TA_SIM').
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

function testValuesAreNaN(tc)
R = delta_kc();
tc.verifyEqual(numel(R.value_oscar7), 2);
tc.verifyTrue(all(isnan(R.value_oscar7)));
tc.verifyEqual(numel(R.quantity), 2);
tc.verifyEqual(R.quantity{1}, 'Delta k');
tc.verifyEqual(R.quantity{2}, 'Delta c');
end

function testStatusText(tc)
R = delta_kc();
tc.verifyEqual(R.status, 'not reliably identifiable');
end

function testReasonContent(tc)
R = delta_kc();
p7 = oscar_params('oscar7_1200g_medium');
pB = oscar_params('ta_partA_c4');
msg = R.reason;
tc.verifyTrue(ischar(msg));
tc.verifyTrue(contains(msg, 'Lab 1'));
tc.verifyTrue(contains(msg, 'TA SIMULATION') || contains(msg, 'simulation'));
tc.verifyTrue(contains(msg, sprintf('%.0f', pB.k0)));          % 80 N/m Lab 2 total stiffness
tc.verifyTrue(contains(msg, sprintf('%.1f', p7.k0)));          % OSCAR 7 k0 from oscar_params
tc.verifyTrue(contains(msg, 'engag'));                         % engaged data missing
end

function testTASettingsMatchPreset(tc)
R = delta_kc();
pC = oscar_params('ta_caseC');
tc.verifyEqual(R.ta_setting_dk, 40, 'AbsTol', 1e-12);
tc.verifyEqual(R.ta_setting_dk, pC.kc, 'AbsTol', 1e-12);
tc.verifyEqual(R.ta_setting_dc, 1.2, 'AbsTol', 1e-12);
tc.verifyEqual(R.ta_setting_dc, pC.cm, 'AbsTol', 1e-12);
end

function testUnitsAndLabels(tc)
R = delta_kc();
tc.verifyEqual(R.units{1}, 'N/m');
tc.verifyEqual(R.units{2}, 'N*s/m');
tc.verifyEqual(R.ta_label, 'TA SIMULATION (not hardware)');
tc.verifyEqual(R.ta_label, source_label('TA_SIM'));
tc.verifyTrue(contains(R.ta_note, 'simulator setting'));
tc.verifyTrue(contains(R.ta_note, 'not identified'));
end
