function tests = test_lab2_xym_points
%TEST_LAB2_XYM_POINTS  S4.8 verify: lab2_xym_points builds the TA X/Ym data set (TA SIMULATION, not hardware).
%   Raw 1-6 Hz rows are refitted with frf_from_timeseries (within 0.5 % gain, 0.5 deg of the TA summary);
%   the 1.25 / 1.5 / 1.75 Hz rows have no raw file and are copied from the summary, flagged summary_only.
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

function testRowsAndFlags(tc)
D = lab2_xym_points();
S = load_lab2_summary('XYm');
tc.verifyEqual(D.f_Hz, S.f_Hz);
tc.verifyEqual(D.w_rad_s, 2*pi*S.f_Hz, 'RelTol', 1e-12);
tc.verifyEqual(D.summary_only, S.summary_only);
tc.verifyEqual(nnz(~D.summary_only), 6);
tc.verifyEqual(D.io, 'X/Ym');
tc.verifyEqual(D.label, source_label('TA_SIM'));
tc.verifyEqual(D.units, 'mm/mm');
end

function testRefitMatchesSummary(tc)
D = lab2_xym_points();
S = load_lab2_summary('XYm');
k = ~D.summary_only;
tc.verifyLessThan(max(abs(D.gain_mm_per_mm(k)./S.gain_mm_per_mm(k) - 1)), 0.005);
tc.verifyLessThan(max(abs(D.phase_deg(k) - S.phase_deg(k))), 0.5);
tc.verifyTrue(all(D.fit_rel_resid(k) < 0.01));
tc.verifyTrue(all(isnan(D.fit_rel_resid(~k))));
end

function testSummaryOnlyCopiedNotRecomputed(tc)
D = lab2_xym_points();
S = load_lab2_summary('XYm');
k = D.summary_only;
tc.verifyEqual(D.gain_mm_per_mm(k), S.gain_mm_per_mm(k));
tc.verifyEqual(D.phase_deg(k), S.phase_deg(k));
tc.verifyTrue(all(strcmp(D.method(k), 'TA summary only (no raw file)')));
tc.verifyTrue(all(startsWith(D.method(~k), 'refit')));
end

function testComplexH(tc)
D = lab2_xym_points();
tc.verifyEqual(abs(D.H), D.gain_mm_per_mm, 'RelTol', 1e-12);
tc.verifyEqual(rad2deg(angle(D.H)), D.phase_deg, 'AbsTol', 1e-9);   % all Case C phases are in (-180, 0)
end
