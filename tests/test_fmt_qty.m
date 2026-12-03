function tests = test_fmt_qty
%TEST_FMT_QTY  app/fmt_qty: readable numbers for the GUI (no e-notation, unit prefix chosen from the size).
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));
startup_oscar();
end

function testLengths(tc)
tc.verifyEqual(fmt_qty(0.0123, 'm'), '12.30 mm');
tc.verifyEqual(fmt_qty(2.5e-6, 'm'), '2.500 µm');
tc.verifyEqual(fmt_qty(1.5, 'm'), '1.500 m');
tc.verifyEqual(fmt_qty(0.25, 'm'), '250.0 mm');
end

function testReferenceKeepsUnitFixed(tc)
[txt, unit, f] = fmt_qty(0.0001, 'm', 0.020);     % animating a 20 mm run: stay in mm
tc.verifyEqual(unit, 'mm'); tc.verifyEqual(f, 1e3);
tc.verifyEqual(txt, '0.10 mm');
end

function testZeroNaNAndSign(tc)
tc.verifyEqual(fmt_qty(0, 'm'), '0.000 mm');
tc.verifyEqual(fmt_qty(NaN, 'm'), '—');
tc.verifyEqual(fmt_qty([], 'm'), '—');
tc.verifyEqual(fmt_qty(-1e-7, 'm', 0.02), '0.00 mm');      % no "-0.00"
tc.verifyEqual(fmt_qty(-0.0042, 'm'), '-4.200 mm');
end

function testOtherUnits(tc)
tc.verifyEqual(fmt_qty(800, 'rad/s'), '800.0 rad/s');
tc.verifyEqual(fmt_qty(0.0035, 'V'), '3.500 mV');
tc.verifyEqual(fmt_qty(1e4, 'ohm'), '10.00 kΩ');
tc.verifyEqual(fmt_qty(1e-6, 'F'), '1.000 µF');
tc.verifyEqual(fmt_qty(2.5e10, 'm/s^2'), '25000000000 m/s²');   % huge but still plain digits
tc.verifyEqual(fmt_qty(3, 'widgets'), '3.000 widgets');
end

function testNoENotation(tc)
for v = [1e-9 3.3e-7 4e-4 0.07 12 950 4.4e5]
    tc.verifyFalse(contains(fmt_qty(v, 'm'), 'e'), sprintf('%g', v));
end
end
