function results = run_all_tests()
%RUN_ALL_TESTS  Run every tests/test_*.m and print a pass/fail table.
%   results = run_all_tests() returns the matlab.unittest result array.
%   Under `matlab -batch "run_all_tests"` a failure raises an error, so the
%   MATLAB process exits with a non-zero status.
%   Only files named test_*.m are run: demo_cp*.m scripts and smoke_app.m
%   also live in tests/ but are demos, not unit tests.
%   Source: IMPLEMENTATION_PLAN.md S0.3.

root = startup_oscar();
files = dir(fullfile(root, 'tests', 'test_*.m'));
paths = fullfile({files.folder}, {files.name});
suite = testsuite(paths);
results = run(suite);

disp(table(results));
nFail = nnz([results.Failed]) + nnz([results.Incomplete]);
fprintf('\n%d tests: %d passed, %d failed/incomplete.\n', ...
    numel(results), nnz([results.Passed]), nFail);
if nFail > 0
    error('run_all_tests:failed', '%d test(s) failed or were incomplete.', nFail);
end
end
