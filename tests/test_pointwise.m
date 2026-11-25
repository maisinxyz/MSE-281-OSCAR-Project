function tests = test_pointwise
%TEST_POINTWISE  S4.5 verify: pointwise_id (wn, zeta from one FRF value; 1 - a check; validity by ioType).
%   Round trips (ideal, no noise) must recover wn and zeta to 1e-9 relative:
%     - the normalized 2nd-order prototype at r = 0.25 ... 2
%     - the TA engaged required model, X/Ym, via frf_theory: wn = sqrt((k0+kc)/m),
%       zeta = c0 / (2 sqrt(m (k0+kc)))  (formulas written here, not taken from the code under test)
%   Also: phi = -90 deg gives wn = w, zeta = 1/(2M); 1 - a <= 0 is refused; Case C and other
%   non-prototype ioTypes are reported as not valid; the 0.1 % magnitude sensitivity is larger
%   at low r; unknown ioType raises pointwise_id:unknownIoType.
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

% ---- helpers ------------------------------------------------------------------
function H = protoH(r, wn, zeta)
% Normalized 2nd-order prototype G = wn^2/(wn^2 - w^2 + 2j zeta wn w), written out here.
w = r*wn;
H = wn^2 ./ (wn^2 - w.^2 + 2i*zeta*wn*w);
end

% ---- tests --------------------------------------------------------------------
function testRoundTripNormalizedPrototype(tc)
wn = sqrt(80); zeta = 0.1118;                 % 8.944 rad/s, as in the TA engaged case
r = [0.25 0.5 0.75 1 1.25 1.5 2];
w = r*wn;
H = protoH(r, wn, zeta);
pw = pointwise_id(H, w, 1, 'normalized');
tc.verifyTrue(all(pw.identifiable));
tc.verifyEqual(pw.wn, wn*ones(size(r))', 'RelTol', 1e-9, 'wn normalized round trip');
tc.verifyEqual(pw.zeta, zeta*ones(size(r))', 'RelTol', 1e-9, 'zeta normalized round trip');
end

function testRoundTripTAEngagedX_Ym(tc)
p = oscar_params('ta_engaged_required');
wnTrue = sqrt((p.k0 + p.kc)/p.m);
zTrue = p.c0/(2*sqrt(p.m*(p.k0 + p.kc)));
r = [0.25 0.5 0.75 1 1.25 1.5 2];
w = r*wnTrue;
F = frf_theory(p, w(:), 'X/Ym');
pw = pointwise_id(F.H, F.w, F.H0, 'X/Ym');
tc.verifyTrue(pw.valid);
tc.verifyTrue(all(pw.identifiable));
tc.verifyEqual(pw.wn, wnTrue*ones(size(r))', 'RelTol', 1e-9, 'wn X/Ym round trip');
tc.verifyEqual(pw.zeta, zTrue*ones(size(r))', 'RelTol', 1e-9, 'zeta X/Ym round trip');
end

function testPhaseMinus90(tc)
% At phi = -90 deg: a = 0, so wn = w and zeta = 1/(2M) with no special case.
zeta0 = 0.3;
M = 1/(2*zeta0);
w = [2; 5];
H = M*exp(-1i*pi/2)*ones(size(w));
pw = pointwise_id(H, w, 1, 'normalized');
tc.verifyEqual(pw.phi_deg, -90*ones(size(w)), 'RelTol', 1e-9, 'phase');
tc.verifyEqual(pw.wn, w, 'RelTol', 1e-9, 'wn = w at -90 deg');
tc.verifyEqual(pw.zeta, zeta0*ones(size(w)), 'RelTol', 1e-9, 'zeta = 1/(2M)');
end

function testRefusesOneMinusAAtOrBelowZero(tc)
% H = 0.5 H0 at phase 0: a = 2, so 1 - a = -1 <= 0.
pw = pointwise_id(0.5, 1, 1, 'normalized');
tc.verifyTrue(isnan(pw.wn(1)));
tc.verifyTrue(isnan(pw.zeta(1)));
tc.verifyFalse(pw.identifiable(1));
tc.verifyTrue(contains(pw.reason{1}, '1 - a <= 0'));
% DC point: H = H0 gives a = 1, so 1 - a = 0 is refused too.
pw0 = pointwise_id(1, 0, 1, 'normalized');
tc.verifyFalse(pw0.identifiable(1));
tc.verifyTrue(contains(pw0.reason{1}, '1 - a <= 0'));
end

function testLowFrequencyWarningKeepsNumbers(tc)
% r = 0.2: 1 - a = 0.04 < 0.05, so a warning is written but the numbers are still returned.
wn = sqrt(80); zeta = 0.1118;
r = 0.2;
pw = pointwise_id(protoH(r, wn, zeta), r*wn, 1, 'normalized');
tc.verifyTrue(pw.identifiable(1));
tc.verifyEqual(pw.wn, wn, 'RelTol', 1e-9, 'wn still returned at low r');
tc.verifyTrue(contains(pw.reason{1}, 'numerically sensitive: 1 - a < 0.05 (low frequency)'));
end

function testCaseCNotValid(tc)
p = oscar_params('ta_caseC');
w = 2*pi*[1 1.5 2 3]';
F = frf_theory(p, w, 'X/Ym_caseC');
pw = pointwise_id(F.H, F.w, F.H0, 'X/Ym_caseC');
tc.verifyFalse(pw.valid);
tc.verifyTrue(all(~pw.identifiable));
tc.verifyTrue(all(startsWithCell(pw.reason, 'not reliably identifiable')));
tc.verifyTrue(contains(pw.validity_note, 'zero'));
end

function testNonPrototypeIoTypesNotValid(tc)
pw = pointwise_id(protoH(0.5, sqrt(80), 0.1), 0.5*sqrt(80), 1, 'X/U');
tc.verifyFalse(pw.valid);
tc.verifyFalse(pw.identifiable(1));
tc.verifyTrue(contains(pw.validity_note, 'PWM'));
for io = {'Omega/U', 'Ahat/Xdd', 'Vf/Va'}
    pwi = pointwise_id(protoH(0.5, sqrt(80), 0.1), 0.5*sqrt(80), 1, io{1});
    tc.verifyFalse(pwi.valid, io{1});
    tc.verifyFalse(pwi.identifiable(1), io{1});
end
for io = {'normalized', 'X/F', 'X/Ym'}
    pwv = pointwise_id(protoH(0.5, sqrt(80), 0.1), 0.5*sqrt(80), 1, io{1});
    tc.verifyTrue(pwv.valid, io{1});
end
end

function testSensitivityLargerAtLowR(tc)
% A +0.1 % magnitude error: wn error is large at r = 0.25 and essentially zero at r = 1
% (there a = 0, so the magnitude error does not enter wn).
wn = sqrt(80); zeta = 0.1118;
errAt = @(r) relWnError(r, wn, zeta);
eLow = errAt(0.25);
eHigh = errAt(1);
tc.verifyGreaterThan(eLow, 1e-3, 'wn error at r = 0.25 (0.1 % |H| error)');
tc.verifyLessThan(eHigh, 1e-9, 'wn error at r = 1');
tc.verifyGreaterThan(eLow, eHigh);
end

function e = relWnError(r, wn, zeta)
w = r*wn;
H = protoH(r, wn, zeta)*1.001;
pw = pointwise_id(H, w, 1, 'normalized');
e = abs(pw.wn/wn - 1);
end

function testUnknownIoTypeErrors(tc)
tc.verifyError(@() pointwise_id(1, 1, 1, 'X/Z'), 'pointwise_id:unknownIoType');
end

function tf = startsWithCell(c, prefix)
tf = true;
for i = 1:numel(c)
    if ~strncmp(c{i}, prefix, numel(prefix))
        tf = false;
        return
    end
end
end
