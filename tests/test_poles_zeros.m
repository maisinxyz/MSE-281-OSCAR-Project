function tests = test_poles_zeros
%TEST_POLES_ZEROS  S4.4 verify: poles, zeros and (wn, zeta, wd) per subsystem (MODEL).
%   Closed forms below are CROSS-CHECKS (analytic), not model output.
%   - TA engaged (m 1, k0 40, kc 40, c0 0.8): poles -zeta*wn +/- j*wd, wn = sqrt(80)
%   - TA Case C (cm 1.2): zero at -kc/cm = -33.333
%   - motor Theta/U: poles {0, -1/tau} with tau 0.05 (integrator, zeta NaN)
%   - RC filter: pole -1/(R C) = -100
%   - virtual accelerometer: wn = wa = 800, zeta = 0.02
%   - OSCAR 7 demos: overdamped has two real negative poles, critical has a repeated pole
%   - unknown subsystem is an error
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

function testEngagedPoles(tc)
p = oscar_params('ta_engaged_required');
pz = poles_zeros(p, 'engaged');
wn = sqrt(80);                                   % (k0 + kc) / m = 80
zeta = 0.8/(2*sqrt(80));                         % c0 / (2 sqrt(m (k0+kc)))
wd = wn*sqrt(1 - zeta^2);
expected = [-zeta*wn - 1i*wd; -zeta*wn + 1i*wd];   % CROSS-CHECK
tc.verifyEqual(pz.poles, expected, 'AbsTol', 1e-12);
tc.verifyEqual(pz.wn, [wn; wn], 'AbsTol', 1e-12);
tc.verifyEqual(pz.zeta, [zeta; zeta], 'AbsTol', 1e-12);
tc.verifyEqual(pz.wd, [wd; wd], 'AbsTol', 1e-12);
tc.verifyTrue(isempty(pz.zeros));               % required model: no zero
tc.verifyEqual(pz.ioType, 'X/Ym');
tc.verifyEqual(pz.label, 'MODEL');
end

function testCaseCZero(tc)
p = oscar_params('ta_caseC');
pz = poles_zeros(p, 'caseC');
tc.verifyEqual(pz.zeros, -40/1.2, 'AbsTol', 1e-9);       % -kc/cm = -33.333
tc.verifyEqual(pz.zeros, -33.333333333, 'AbsTol', 1e-6);
tc.verifyEqual(pz.ioType, 'X/Ym_caseC');
tc.verifyTrue(contains(pz.note, '-kc/cm'));
% the Case C poles are the engaged poles with cm damping added
tc.verifyEqual(numel(pz.poles), 2);
end

function testMotorPoles(tc)
p = oscar_params('ta_engaged_required');
pz = poles_zeros(p, 'motor');
tau = p.mot.tau;                                 % 0.05 s -> -20 rad/s
tc.verifyEqual(sort(real(pz.poles)), sort([0; -1/tau]), 'AbsTol', 1e-12);
tc.verifyEqual(imag(pz.poles), [0; 0], 'AbsTol', 1e-12);
tc.verifyEqual(pz.wn(pz.poles == 0), 0, 'AbsTol', 1e-12);
tc.verifyTrue(isnan(pz.zeta(pz.poles == 0)));    % integrator: zeta undefined
tc.verifyEqual(pz.zeta(abs(real(pz.poles) + 1/tau) < 1e-9), 1, 'AbsTol', 1e-12);
tc.verifyTrue(contains(pz.note, 'integrator'));
tc.verifyTrue(contains(pz.note, 'Omega/U'));     % speed transfer function pole -1/tau
end

function testRcPole(tc)
p = oscar_params('ta_engaged_required');
pz = poles_zeros(p, 'rc');
tc.verifyEqual(pz.poles, -1/(p.rc.R*p.rc.C), 'AbsTol', 1e-9);   % -100
tc.verifyEqual(pz.poles, -100, 'AbsTol', 1e-9);
tc.verifyEqual(pz.wn, 100, 'AbsTol', 1e-9);
tc.verifyEqual(pz.zeta, 1, 'AbsTol', 1e-12);
tc.verifyEqual(pz.ioType, 'Vf/Va');
end

function testAccelPole(tc)
p = oscar_params('ta_engaged_required');
pz = poles_zeros(p, 'accel');
wa = 800;  za = 0.02;                            % preset defaults (ILLUSTRATIVE)
wd = wa*sqrt(1 - za^2);
tc.verifyEqual(pz.wn, [wa; wa], 'AbsTol', 1e-9);
tc.verifyEqual(pz.zeta, [za; za], 'AbsTol', 1e-12);
tc.verifyEqual(pz.wd, [wd; wd], 'AbsTol', 1e-9);
tc.verifyEqual(pz.poles, [-za*wa - 1i*wd; -za*wa + 1i*wd], 'AbsTol', 1e-8);
tc.verifyEqual(pz.ioType, 'Ahat/Xdd');
end

function testFreeAndCaseA(tc)
% free and Case A are both X/F: m s^2 + c0 s + k0 with m 1, c0 4, k0 80
p = oscar_params('ta_partA_c4');
pzF = poles_zeros(p, 'free');
pzA = poles_zeros(p, 'caseA');
wn = sqrt(80); zeta = 4/(2*sqrt(80));
tc.verifyEqual(pzF.wn, [wn; wn], 'AbsTol', 1e-12);
tc.verifyEqual(pzF.zeta, [zeta; zeta], 'AbsTol', 1e-12);
tc.verifyEqual(pzA.poles, pzF.poles, 'AbsTol', 1e-12);
tc.verifyEqual(pzA.ioType, 'X/F');
tc.verifyEqual(pzF.ioType, 'X/F');
tc.verifyTrue(isempty(pzF.zeros));
end

function testOverdampedRealPoles(tc)
p = oscar_params('demo_overdamped');
pz = poles_zeros(p, 'free');
tc.verifyEqual(numel(pz.poles), 2);
tc.verifyEqual(imag(pz.poles), [0; 0], 'AbsTol', 1e-9);
tc.verifyTrue(all(real(pz.poles) < 0));
tc.verifyTrue(abs(real(pz.poles(1)) - real(pz.poles(2))) > 1);   % two distinct real poles
end

function testCriticalRepeatedPole(tc)
p = oscar_params('demo_critical');
pz = poles_zeros(p, 'free');
wn = sqrt(p.k0/p.m);
% double root at -wn; roots of a double root are ill-conditioned (error ~ sqrt(eps)*wn)
tc.verifyEqual(pz.poles(1), -wn, 'AbsTol', 1e-6*wn);
tc.verifyEqual(pz.poles(2), -wn, 'AbsTol', 1e-6*wn);
tc.verifyEqual(imag(pz.poles), [0; 0], 'AbsTol', 1e-6*wn);
end

function testSortedAndOutputFields(tc)
p = oscar_params('ta_engaged_required');
pz = poles_zeros(p, 'engaged');
tc.verifyTrue(issorted(imag(pz.poles)));           % sorted by imaginary part
tc.verifyEqual(pz.subsystem, 'engaged');
tc.verifyTrue(iscolumn(pz.poles) && iscolumn(pz.wn) && iscolumn(pz.zeta));
tc.verifyTrue(isfield(pz, 'num') && isfield(pz, 'den') && isfield(pz, 'note') && isfield(pz, 'label'));
tc.verifyEqual(pz.den, [p.m p.c0 p.k0+p.kc], 'AbsTol', 1e-12);
end

function testUnknownSubsystem(tc)
p = oscar_params('ta_engaged_required');
tc.verifyError(@() poles_zeros(p, 'bogus'), 'poles_zeros:unknownSubsystem');
tc.verifyError(@() poles_zeros(p, 'X/U'), 'poles_zeros:unknownSubsystem');
end
