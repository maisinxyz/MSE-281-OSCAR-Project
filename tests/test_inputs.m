function tests = test_inputs
%TEST_INPUTS  S1.2 verify: make_input values, derivatives, breaks, descriptions.
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

function testFree(tc)
in = make_input('free', 'x0', 0.03, 'v0', -0.1);
tc.verifyEqual(in.kind, 'free');
tc.verifyEqual(in.signal, 'none');
tc.verifyEqual(in.x0, [0.03; -0.1]);
tc.verifyEmpty(in.t_breaks);
tc.verifyEqual(in.fun([0 1 2]), [0 0 0]);
tc.verifySubstring(in.desc, '30 mm');
end

function testStepYm(tc)
in = make_input('step_ym', 'Y0', 0.010, 't_s', 1);
tc.verifyEqual(in.signal, 'ym');
tc.verifyEqual(in.fun([0 0.999 1 2]), [0 0 0.010 0.010]);
tc.verifyEqual(in.dfun([0 2]), [0 0]);
tc.verifyEqual(in.t_breaks, 1);
tc.verifyEqual(in.break_jumps, 0.010);
tc.verifyEqual(in.ym(2), 0.010);          % named alias
tc.verifyEmpty(in.F);                      % other signals empty
tc.verifyEqual(in.x0, [0; 0]);
tc.verifyEqual(in.desc, 'ym step 10 mm at 1 s');
end

function testStepForceAndGenericAmp(tc)
in = make_input('step_F', 'F0', 4, 't_s', 1);
tc.verifyEqual(in.signal, 'F');
tc.verifyEqual(in.F([0.5 1.5]), [0 4]);
tc.verifyEqual(in.t_breaks, 1);
tc.verifySubstring(in.desc, '4 N');
in2 = make_input('step_F', 'amp', 4, 't_s', 1);   % generic name gives the same input
tc.verifyEqual(in2.F(1.5), 4);
end

function testStepU(tc)
in = make_input('step_u', 'u0', 0.2, 't_s', 0);
tc.verifyEqual(in.signal, 'u');
tc.verifyEqual(in.u([0 1]), [0.2 0.2]);
tc.verifyEqual(in.t_breaks, 0);
end

function testSineYm(tc)
A = 0.010; f = 2;
in = make_input('sine_ym', 'A', A, 'f', f);
t = [0 0.1 0.125 0.37];
tc.verifyEqual(in.fun(t), A*sin(2*pi*f*t), 'AbsTol', 1e-15);
tc.verifyEqual(in.dfun(t), A*2*pi*f*cos(2*pi*f*t), 'AbsTol', 1e-15);
tc.verifyEmpty(in.t_breaks);
tc.verifyEqual(in.f, f);
tc.verifyEqual(in.desc, 'ym sine 10 mm at 2 Hz');
end

function testSineForce(tc)
in = make_input('sine_F', 'Fa', 1, 'f', 1.5);
tc.verifyEqual(in.signal, 'F');
tc.verifyEqual(in.F(1/(4*1.5)), 1, 'AbsTol', 1e-14);
end

function testSensorInputs(tc)
in = make_input('sine_xdd', 'amp', 2, 'f', 10);
tc.verifyEqual(in.signal, 'xdd');
tc.verifyEqual(in.xdd(1/40), 2, 'AbsTol', 1e-14);
in = make_input('step_va', 'amp', 1, 't_s', 0.01);
tc.verifyEqual(in.signal, 'va');
tc.verifyEqual(in.va([0 0.02]), [0 1]);
tc.verifyEqual(in.t_breaks, 0.01);
end

function testArray(tc)
t = (0:0.1:1)';
y = t.^2;
in = make_input('array', 't', t, 'y', y, 'signal', 'ym');
tc.verifyEqual(in.signal, 'ym');
tc.verifyEqual(in.fun(0.3), 0.09, 'AbsTol', 1e-12);
tc.verifyEqual(in.fun(0.35), (0.09+0.16)/2, 'AbsTol', 1e-12);   % linear interpolation
tc.verifyEqual(in.dfun(0.5), 1.0, 'AbsTol', 1e-12);             % gradient of t^2 at an interior node
tc.verifyEqual(in.fun(2), 1, 'AbsTol', 1e-12);                   % holds end value
tc.verifyEmpty(in.t_breaks);
tc.verifySubstring(in.desc, 'array');
end

function testMotorCrankNeedsS35(tc)
if exist('motor_to_ym', 'file') == 2
    return
end
tc.verifyError(@() make_input('motor_crank', 'u0', 0.2, 't_s', 0), 'make_input:needsMotorToYm');
end

function testUnknownKind(tc)
tc.verifyError(@() make_input('ramp'), 'make_input:unknownKind');
end

function testUnknownOption(tc)
tc.verifyError(@() make_input('step_ym', 'Yzero', 1), 'make_input:unknownOption');
end
