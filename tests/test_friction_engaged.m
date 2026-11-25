function tests = test_friction_engaged
%TEST_FRICTION_ENGAGED  S3.9 verify: friction in the engaged ym step and ym sine (TA cart, ASSUMED Fc).
%   Cart: 'ta_engaged_required' (m 1, k0 40, kc 40, c0 0.8), friction ON, Fc = 0.05 N ASSUMED
%   (kc*Y0 = 0.4 N at Y0 = 10 mm and 0.08 N at 2 mm both exceed Fc, so the cart moves).
%   ym step, Y0 = 10 mm (x_ss = 5 mm):
%     - friction OFF and 'eqviscous': final x = x_ss (1e-4 rel)
%     - 'coulomb_stick': final x inside x_ss +- Fc/(k0+kc) (+1e-9 slack) and not x_ss (> 1e-6 m away),
%       the cart is stuck (xd = 0), at least one stick event
%     - friction_stick_band returns the band from the closed form
%   ym sine, 1 Hz, amplitudes 2 and 10 mm (gain = |X|/|Ym| fitted on the last 5 cycles):
%     - 'coulomb_stick': the gain differs between amplitudes by more than 10 % of the larger
%     - 'eqviscous' with FIXED Xref and wref: equal within 1e-4 relative (linear damper)
%     - 'eqviscous' with automatic Xref = |H|*A: c_eq ~ 1/A, the gain depends on amplitude (> 1 %)
%     - friction OFF: gain equals the closed form |H| (1e-4), independent of amplitude
%   The closed forms are written here independently of models/ (handout §12, CROSS-CHECK).
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

% ---- helpers -------------------------------------------------------------
function p = cart(model, Fc, varargin)
% TA engaged cart, friction ON with the given model (model 'off' = friction OFF).
on = ~strcmp(model, 'off');
p = oscar_params('ta_engaged_required', 'fric.on', on, 'fric.Fc', Fc, varargin{:});
if on; p.fric.model = model; end    % oscar_params has no units entry for fric.model: set directly
end

function [p, f] = fixedXref(Fc)
f = 1;
p = cart('eqviscous', Fc, 'fric.Xref', 0.003, 'fric.wref', 2*pi*f);   % FIXED Xref = 3 mm (ASSUMED)
end

% ---- step ----------------------------------------------------------------
function testStepOffAndViscousReachXss(tc)
Y0 = 0.010; xss = 0.5*Y0;
in = make_input('step_ym', 'Y0', Y0, 't_s', 0.2);
rOff = oscar_simulate(cart('off', 0.05), in, [0 40]);   % sigma = c0/2m = 0.4 1/s
tc.verifyEqual(rOff.x(end), xss, 'RelTol', 1e-4);
rV = oscar_simulate(cart('eqviscous', 0.05), in, [0 25]);
tc.verifyEqual(rV.x(end), xss, 'RelTol', 1e-4);
end

function testStepCoulombStopsInsideBandNotAtXss(tc)
Fc = 0.05; Y0 = 0.010;
p = cart('coulomb_stick', Fc);
res = oscar_simulate(p, make_input('step_ym', 'Y0', Y0, 't_s', 0.2), [0 15]);
xss = 0.5*Y0; hw = Fc/80;
tc.verifyLessThanOrEqual(abs(res.x(end) - xss), hw + 1e-9);
tc.verifyGreaterThan(abs(res.x(end) - xss), 1e-6);          % stuck short of / past x_ss, not on it
tc.verifyEqual(res.xd(end), 0, 'AbsTol', 1e-12);
tc.verifyGreaterThanOrEqual(res.stick.n_stick, 1);
end

function testStickBandHelperMatchesClosedForm(tc)
p = cart('coulomb_stick', 0.05);
B = friction_stick_band(p, 0.010);
tc.verifyEqual(B.x_ss, 0.005, 'RelTol', 1e-12);
tc.verifyEqual(B.half_width, 0.05/80, 'RelTol', 1e-12);
tc.verifyEqual([B.lo B.hi], [0.005 - 0.05/80, 0.005 + 0.05/80], 'RelTol', 1e-12);
tc.verifyTrue(B.moves);
tc.verifyFalse(friction_stick_band(cart('coulomb_stick', 0.5), 0.010).moves);   % kc*Y0 = 0.4 N < 0.5 N
end

% ---- sine ----------------------------------------------------------------
function testSineCoulombGainDependsOnAmplitude(tc)
p = cart('coulomb_stick', 0.05);
g2 = friction_sine_gain(p, 0.002, 1).G;
g10 = friction_sine_gain(p, 0.010, 1).G;
tc.verifyGreaterThan(abs(g2 - g10), 0.10*max(g2, g10));
end

function testSineFixedXrefViscousGainIsAmplitudeIndependent(tc)
[p, f] = fixedXref(0.05);
S2 = friction_sine_gain(p, 0.002, f);
S10 = friction_sine_gain(p, 0.010, f);
tc.verifyEqual(S2.G, S10.G, 'RelTol', 1e-4);
tc.verifyEqual(S2.c_eq, S10.c_eq, 'RelTol', 1e-12);
tc.verifyEqual(S2.c_eq, 4*0.05/(pi*2*pi*f*0.003), 'RelTol', 1e-12);
end

function testSineAutomaticXrefViscousGainDependsOnAmplitude(tc)
p = cart('eqviscous', 0.05);                                  % Xref = NaN -> automatic |H|*A
S2 = friction_sine_gain(p, 0.002, 1);
S10 = friction_sine_gain(p, 0.010, 1);
tc.verifyGreaterThan(S2.c_eq, S10.c_eq);                      % c_eq ~ 1/A
tc.verifyGreaterThan(abs(S2.G - S10.G), 0.01*max(S2.G, S10.G));
end

function testSineFrictionOffGainIsClosedFormAndFlat(tc)
p = cart('off', 0.05);
o = struct('t_end', 50);                                       % lightly damped: wait for the transient
w = 2*pi*1;
H = abs(40/(80 - 1*w^2 + 1i*0.8*w));
tc.verifyEqual(friction_sine_gain(p, 0.002, 1, o).G, H, 'RelTol', 1e-4);
tc.verifyEqual(friction_sine_gain(p, 0.010, 1, o).G, H, 'RelTol', 1e-4);
end
