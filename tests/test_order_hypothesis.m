function tests = test_order_hypothesis
%TEST_ORDER_HYPOTHESIS  S4.7 verify: likely-order hypothesis from slope, phase and pole/zero counts.
%   Theory form: oh = order_hypothesis(p, ioType); data form: order_hypothesis(struct('w','H','ioType'), [], opts).
%   Numbers below were first evaluated with frf_theory on the default grid (TA presets):
%     X/F (ta_partA_c4) and X/Ym (ta_engaged_required): hf slope -40 dB/dec, phase end -180 deg
%     X/Ym_caseC (ta_caseC): hf slope -20 dB/dec, phase min -144.1 deg at 2.44 Hz, end -91.8 deg
%     Omega/U: hf -20 dB/dec, 1 pole;  Theta/U: lf -20, hf -40 dB/dec, integrator
%   The expected values are the textbook asymptotes (CROSS-CHECK), not read from order_hypothesis.
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

function s = alltext(oh)
s = strjoin([{oh.hypothesis}, oh.evidence(:)', oh.limitations(:)'], ' ');
end

function testXFTwoPoles(tc)
oh = order_hypothesis(oscar_params('ta_partA_c4'), 'X/F');
tc.verifyEqual(oh.slope_hf_dB_dec, -40, 'AbsTol', 1);
tc.verifyEqual(oh.phase_end_deg, -180, 'AbsTol', 5);
tc.verifyEqual(oh.n_poles, 2);
tc.verifyEqual(oh.n_zeros, 0);
tc.verifyEqual(oh.n_integrators, 0);
tc.verifyEqual(oh.slope_lf_dB_dec, 0, 'AbsTol', 1);
tc.verifyTrue(contains(oh.hypothesis, 'two poles'));
tc.verifyEqual(oh.ioType, 'X/F');
tc.verifyEqual(oh.label, 'MODEL');
end

function testXYmTwoPoles(tc)
oh = order_hypothesis(oscar_params('ta_engaged_required'), 'X/Ym');
tc.verifyEqual(oh.slope_hf_dB_dec, -40, 'AbsTol', 1);
tc.verifyEqual(oh.phase_end_deg, -180, 'AbsTol', 5);
tc.verifyEqual(oh.phase_start_deg, 0, 'AbsTol', 5);
tc.verifyEqual(oh.n_poles, 2);
tc.verifyEqual(oh.n_zeros, 0);
tc.verifyTrue(contains(oh.hypothesis, 'two poles'));
tc.verifyFalse(contains(oh.hypothesis, 'infer order'));     % no dip: no warning needed
tc.verifyEqual(oh.ioType, 'X/Ym');
end

function testCaseCZeroWarning(tc)
oh = order_hypothesis(oscar_params('ta_caseC'), 'X/Ym_caseC');
tc.verifyEqual(oh.slope_hf_dB_dec, -20, 'AbsTol', 1);
tc.verifyEqual(oh.phase_min_deg, -144, 'AbsTol', 3);
tc.verifyEqual(oh.f_phase_min_Hz, 2.45, 'AbsTol', 0.2);
% recovers: the end is closer to -90 than the minimum is
tc.verifyLessThan(abs(oh.phase_end_deg + 90), abs(oh.phase_min_deg + 90));
tc.verifyEqual(oh.n_poles, 2);
tc.verifyEqual(oh.n_zeros, 1);
tc.verifyTrue(contains(oh.hypothesis, 'two poles and one zero'));
tc.verifyTrue(contains(oh.hypothesis, 'don''t infer order from phase alone'));
tc.verifyTrue(contains(lower(alltext(oh)), 'zero'));
end

function testOmegaU(tc)
oh = order_hypothesis(oscar_params('ta_engaged_required'), 'Omega/U');
tc.verifyEqual(oh.slope_hf_dB_dec, -20, 'AbsTol', 1);
tc.verifyEqual(oh.n_poles, 1);
tc.verifyEqual(oh.n_zeros, 0);
tc.verifyEqual(oh.n_integrators, 0);
tc.verifyTrue(contains(oh.hypothesis, 'one pole'));
end

function testThetaUIntegrator(tc)
oh = order_hypothesis(oscar_params('ta_engaged_required'), 'Theta/U');
tc.verifyEqual(oh.n_integrators, 1);
tc.verifyEqual(oh.n_poles, 2);
tc.verifyEqual(oh.slope_lf_dB_dec, -20, 'AbsTol', 1);
tc.verifyEqual(oh.slope_hf_dB_dec, -40, 'AbsTol', 1);
tc.verifyEqual(oh.phase_start_deg, -90, 'AbsTol', 3);
tc.verifyTrue(contains(lower(alltext(oh)), 'integrator'));
end

function testAccelAndRc(tc)
p = oscar_params('ta_engaged_required');
oa = order_hypothesis(p, 'Ahat/Xdd');
tc.verifyEqual(oa.slope_hf_dB_dec, -40, 'AbsTol', 1);
tc.verifyEqual(oa.n_poles, 2);
orc = order_hypothesis(p, 'Vf/Va');
tc.verifyEqual(orc.slope_hf_dB_dec, -20, 'AbsTol', 1);
tc.verifyEqual(orc.n_poles, 1);
end

function testOutputFieldsAndGrid(tc)
p = oscar_params('ta_engaged_required');
oh = order_hypothesis(p, 'X/Ym');
fn = {'hypothesis','evidence','limitations','slope_hf_dB_dec','slope_lf_dB_dec','phase_start_deg', ...
    'phase_min_deg','phase_end_deg','f_phase_min_Hz','n_poles','n_zeros','n_integrators','ioType','label'};
for i = 1:numel(fn)
    tc.verifyTrue(isfield(oh, fn{i}), fn{i});
end
tc.verifyTrue(ischar(oh.hypothesis) && iscell(oh.evidence) && iscell(oh.limitations));
% limitations always cover the standard list
lim = lower(strjoin(oh.limitations, ' '));
tc.verifyTrue(contains(lim, 'friction'));
tc.verifyTrue(contains(lim, 'bandwidth'));
tc.verifyTrue(contains(lim, 'x/u'));
% explicit grid is honoured: a grid wholly below resonance sees slope ~0 at the top
oh2 = order_hypothesis(p, 'X/Ym', struct('w', logspace(-2, -1, 20)));
tc.verifyEqual(oh2.slope_hf_dB_dec, 0, 'AbsTol', 1);
end

function testBadInputs(tc)
p = oscar_params('ta_engaged_required');
tc.verifyError(@() order_hypothesis(p, 'X/U'), 'frf_theory:unknownIoType');
tc.verifyError(@() order_hypothesis(p, 'normalized'), 'order_hypothesis:unsupportedIoType');
end

function testDataForm(tc)
p = oscar_params('ta_engaged_required');
w = logspace(-1, 3, 9)';                         % 4 decades, 3 points in the top decade
F = frf_theory(p, w, 'X/Ym');
d = struct('w', w, 'H', F.H, 'ioType', 'X/Ym');
oh = order_hypothesis(d, [], struct());
tc.verifyEqual(oh.slope_hf_dB_dec, -40, 'AbsTol', 1.5);
tc.verifyEqual(oh.phase_end_deg, -180, 'AbsTol', 5);
tc.verifyTrue(isnan(oh.n_poles) && isnan(oh.n_zeros) && isnan(oh.n_integrators));
tc.verifyTrue(contains(lower(strjoin(oh.limitations, ' ')), 'counts come from the model'));
tc.verifyEqual(oh.ioType, 'X/Ym');
tc.verifyTrue(contains(oh.hypothesis, 'two'));   % slope -40 -> relative degree two
end

function testDataFormSpanTooSmall(tc)
p = oscar_params('ta_engaged_required');
w = linspace(5, 30, 8)';                         % ratio 6 < 10: less than one decade
F = frf_theory(p, w, 'X/Ym');
oh = order_hypothesis(struct('w', w, 'H', F.H, 'ioType', 'X/Ym'), [], struct());
tc.verifyTrue(isnan(oh.slope_hf_dB_dec));
tc.verifyTrue(isnan(oh.slope_lf_dB_dec));
tc.verifyTrue(contains(oh.hypothesis, 'not reliably identifiable'));
tc.verifyTrue(contains(lower(strjoin(oh.limitations, ' ')), 'decade'));
end

function testDataFormCaseCDip(tc)
% a data set that dips and recovers is flagged even without pole/zero counts
p = oscar_params('ta_caseC');
w = 2*pi*logspace(-1, 2, 30)';
F = frf_theory(p, w, 'X/Ym_caseC');
oh = order_hypothesis(struct('w', w, 'H', F.H, 'ioType', 'X/Ym_caseC'), [], struct());
tc.verifyEqual(oh.slope_hf_dB_dec, -20, 'AbsTol', 1.5);
tc.verifyTrue(contains(oh.hypothesis, 'don''t infer order from phase alone'));
end
