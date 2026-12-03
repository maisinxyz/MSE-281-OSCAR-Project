function verify_all(varargin)
%VERIFY_ALL  One command that checks the whole project and screenshots the app (plan S6.9-S7.4).
%   verify_all              run every test, every demo script, then screenshot all six app tabs
%   verify_all('quick')     tests + app screenshots only (skips the demo scripts, ~5 min faster)
%
%   1. run_all_tests: every tests/test_*.m (models, analysis, GUI tabs, smoke test). Stops on failure.
%   2. demo_cp1 ... demo_cp4, demo_validation: regenerate every report figure/table in report/.
%   3. Build the app hidden, run a representative case and save one PNG per tab:
%      report/figures/app_1_digital_twin.png ... app_6_experimental_data.png (for the report §9).
%   Prints a PASS/FAIL summary at the end. Source: IMPLEMENTATION_PLAN.md S6.9, S7.4, S8.2.

quick = any(strcmpi(varargin, 'quick'));
root = startup_oscar();
summary = {};

% ---- 1. tests --------------------------------------------------------------
r = run_all_tests();            % errors (and stops here) if any test fails
summary{end + 1} = sprintf('tests: %d / %d passed', nnz([r.Passed]), numel(r));

% ---- 2. demo scripts (each subsystem on its own) --------------------------------
if ~quick
    demos = {'demo_cp1', 'demo_cp2', 'demo_cp3', 'demo_cp4', 'demo_validation'};
    for i = 1:numel(demos)
        close all force;
        fprintf('\n================ %s ================\n', demos{i});
        evalin('base', demos{i});
        summary{end + 1} = sprintf('%s: ran', demos{i}); %#ok<AGROW>
    end
    close all force;
end

% ---- 3. app screenshots ------------------------------------------------------
figDir = fullfile(root, 'report', 'figures');
app = OscarTwinApp('Visible', 'off');
cleanup = onCleanup(@() delete(app));
set1 = @(ctl, v) setCtl(ctl, v);
set1(app.UI.subsystem, 'Full twin (cart + accelerometer + RC)');
set1(app.UI.preset, 'ta_engaged_required');
set1(app.UI.engaged, 'Engaged');
set1(app.UI.input, 'Step ym');
app.UI.amp.Value = 10; app.UI.ts.Value = 0.2; app.UI.dur.Value = 4;
assert(app.run(), 'verify_all: app run failed');
app.TabApi.data.loadBuiltin('partA_trial1');
app.TabApi.frf.selectIo('X/Ym');
app.TabApi.frf.select(1.4235);
shots = {'twin', 'app_1_digital_twin'; 'time', 'app_2_time_response'; 'frf', 'app_3_frequency_response'; ...
    'splane', 'app_4_s_plane'; 'ident', 'app_5_system_identification'; 'data', 'app_6_experimental_data'};
app.UIFigure.Visible = 'on';     % built hidden (no animation, no dialogs); shown only for the screenshots
nShotFail = 0;
for i = 1:size(shots, 1)
    app.TabGroup.SelectedTab = app.Tab.(shots{i, 1});
    drawnow; pause(0.5);
    f = fullfile(figDir, [shots{i, 2} '.png']);
    try
        exportapp(app.UIFigure, f);
        summary{end + 1} = sprintf('screenshot: %s', f); %#ok<AGROW>
    catch e
        nShotFail = nShotFail + 1;
        summary{end + 1} = sprintf('SCREENSHOT FAILED (%s): %s', shots{i, 2}, e.message); %#ok<AGROW>
    end
end

fprintf('\n================ verify_all summary ================\n');
fprintf('  %s\n', summary{:});
if nShotFail > 0
    fprintf('Tests and demos passed; %d screenshot(s) failed (see above). Take them by hand if needed.\n', nShotFail);
else
    fprintf('ALL CHECKS PASSED. Open the app with:  app = OscarTwinApp;\n');
end
end

function setCtl(ctl, val)
ctl.Value = val;
if ~isempty(ctl.ValueChangedFcn), ctl.ValueChangedFcn(ctl, []); end
end
