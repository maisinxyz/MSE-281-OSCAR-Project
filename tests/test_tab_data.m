function tests = test_tab_data
%TEST_TAB_DATA  S6.8 verify: Experimental Data tab (app/tab_data.m) - datasets, import, export, data/ untouched.
%   Built hidden (matlab -batch safe). Uses api.loadBuiltin / api.importCsv / api.exportTo so no dialog opens.
%   Asserts: every built-in dataset has all Dataset-contract fields and the right source label (TA SIMULATION for
%   Lab 2, REAL OSCAR 7 for Lab 1 peaks); the table shows every loaded dataset and every kind previews; a CSV
%   import converts to SI and refuses a missing source; export writes results CSV (provenance header), params JSON,
%   PNG (and the Section 9 table when validation_table exists), and REFUSES any folder in or under data/ (nothing
%   created); the loaded Part A step overlays the matching twin run in the Time tab with RMSE < 0.1 mm; files in
%   data/ are byte-identical afterwards; hidden dialogs never open; tab_data.m contains no ode45.
tests = functiontests(localfunctions);
end

function setupOnce(tc)
addpath(fileparts(fileparts(mfilename('fullpath'))));
startup_oscar();
tc.TestData.root = fileparts(fileparts(mfilename('fullpath')));
tc.TestData.before = snapshot(fullfile(tc.TestData.root, 'data'));
tc.TestData.app = OscarTwinApp('Visible', 'off');
tc.TestData.tmp = tempname; mkdir(tc.TestData.tmp);
end

function teardownOnce(tc)
delete(tc.TestData.app);
if isfolder(tc.TestData.tmp), rmdir(tc.TestData.tmp, 's'); end
end

function testBuiltinDatasetsMatchContract(tc)
app = tc.TestData.app; api = app.TabApi.data;
valid = struct2cell(source_label());
req = {'name','label','t_s','x_m','input','input_signal','units','file','io','config','rows','notes','kind'};
names = api.builtinNames();
tc.verifyGreaterThanOrEqual(numel(names), 11);          % 2 + 6 + 2 summaries + Lab 1
n0 = numel(app.data);
for i = 1:numel(names)
    ds = api.loadBuiltin(names{i});
    tc.verifyTrue(all(isfield(ds, req)), names{i});
    tc.verifyTrue(any(strcmp(ds.label, valid)), names{i});
    tc.verifyTrue(ischar(ds.name) && ischar(ds.io) && ischar(ds.config) && ischar(ds.notes) && ischar(ds.units));
    tc.verifyTrue(isfile(ds.file));
    switch ds.kind
        case 'timeseries'
            tc.verifyTrue(iscolumn(ds.t_s) && iscolumn(ds.x_m) && iscolumn(ds.input), names{i});
            tc.verifyEqual(numel(ds.t_s), ds.rows); tc.verifyEqual(numel(ds.x_m), ds.rows);
            tc.verifyEqual(numel(ds.input), ds.rows);
            if startsWith(names{i}, 'partA'), tc.verifyEqual(ds.input_signal, 'F'); end
            if startsWith(names{i}, 'partB'), tc.verifyEqual(ds.input_signal, 'ym'); end
            tc.verifyEqual(ds.label, source_label('TA_SIM'));
            tc.verifyLessThan(max(abs(ds.x_m)), 1);              % SI metres, not mm
            tc.verifyTrue(issorted(ds.t_s, 'strictascend'), names{i});   % usable as an imported-array input
        otherwise
            tc.verifyEmpty(ds.t_s); tc.verifyEmpty(ds.x_m); tc.verifyEmpty(ds.input);
            tc.verifyEqual(ds.input_signal, '');
    end
    if strcmp(ds.kind, 'peaks'), tc.verifyEqual(ds.label, source_label('REAL_OSCAR7')); tc.verifyEqual(ds.rows, 6); end
    if strcmp(ds.kind, 'frf_summary'), tc.verifyEqual(ds.label, source_label('TA_SIM')); end
end
tc.verifyEqual(numel(app.data), n0 + numel(names));
end

function testShortNameAndLabel(tc)
app = tc.TestData.app; api = app.TabApi.data;
ds = api.loadBuiltin('partA_trial1');
tc.verifyEqual(app.data{end}.name, 'partA_step_trial1_c4');
tc.verifyEqual(app.data{end}.label, 'TA SIMULATION (not hardware)');
tc.verifyEqual(ds.input_signal, 'F');
tc.verifyEqual(ds.kind, 'timeseries');
tc.verifyTrue(contains(ds.io, 'F -> x'));
tc.verifyError(@() api.loadBuiltin('no_such_dataset'), 'tab_data:unknownDataset');
end

function testTableRowsEqualLoaded(tc)
app = tc.TestData.app;
tbls = findall(app.Tab.data, 'Type', 'uitable');
tc.verifyEqual(size(tbls(1).Data, 1), numel(app.data));
app.TabApi.data.select(1);                              % preview of every kind must not throw
for i = 1:numel(app.data), app.TabApi.data.select(i); end
end

function testImportCsvMapping(tc)
app = tc.TestData.app; api = app.TabApi.data;
f = fullfile(tc.TestData.tmp, 'imp.csv');
t = (0:0.01:1)'; x = 2*t; u = 5*ones(size(t));
writetable(table(t*1000, x, u, 'VariableNames', {'t_ms','x_mm','F_N'}), f);
map = struct('time_col','t_ms','time_units','ms','signal_col','x_mm','signal_units','mm','output_name','x', ...
    'source','TA_SIM','input_col','F_N','input_units','N','input_name','F');
ds = api.importCsv(f, map, struct('input_signal','F','oscar_id','TA sim','configuration','test'));
tc.verifyEqual(ds.t_s, t, 'AbsTol', 1e-12);
tc.verifyEqual(ds.x_m, x/1000, 'AbsTol', 1e-12);
tc.verifyEqual(ds.input_signal, 'F');
tc.verifyEqual(app.data{end}.name, 'imp.csv');
map.source = '';
tc.verifyError(@() api.importCsv(f, map, struct()), 'load_any_csv:noSource');
end

function testListShowsReadableNamesAndSources(tc)
% Redesigned list: 4 columns (dataset, source badge, input, kind), friendly names (no raw file stems), one table.
app = tc.TestData.app; api = app.TabApi.data;
api.loadBuiltin('lab1_peaks_transcribed'); api.loadBuiltin('partA_trial1');
tbls = findall(app.Tab.data, 'Type', 'uitable');
tc.verifyNumElements(tbls, 1);
D = tbls(1).Data;
tc.verifyEqual(size(D, 2), 4);
tc.verifyEqual(size(D, 1), numel(app.data));
tc.verifyFalse(any(contains(string(D(:, 1)), {'partA_', 'partB_', '_raw'})), 'raw file stems shown in the list');
tc.verifyTrue(any(strcmp(D(:, 2), 'REAL')) && any(strcmp(D(:, 2), 'TA SIM')));
for i = 1:numel(app.data), api.select(i); end          % every kind previews, hidden second plot included
end

function runPartAStep(app)
% The twin with the Part A preset and the file's own step: F 4 N at 1 s, 12 s (the file lasts 11.04 s).
app.UI.subsystem.Value = app.Subsystems{1};
app.UI.preset.Value = 'ta_partA_c4'; app.UI.preset.ValueChangedFcn(app.UI.preset, []);
app.UI.engaged.Value = 'Disengaged'; app.UI.engaged.ValueChangedFcn(app.UI.engaged, []);
app.UI.input.Value = 'Step F'; app.UI.input.ValueChangedFcn(app.UI.input, []);
app.UI.amp.Value = 4; app.UI.ts.Value = 1; app.UI.x0.Value = 0; app.UI.v0.Value = 0; app.UI.dur.Value = 12;
assert(app.run(), 'run failed');
end

function testPartAOverlayInTimeTabRmse(tc)
app = tc.TestData.app; api = app.TabApi.data;
ds = api.loadBuiltin('partA_trial1');
k = numel(app.data);
runPartAStep(app);
th = app.TabApi.time.h;
th.dd.Value = k; th.dd.ValueChangedFcn(th.dd, []);
st = app.TabApi.time.state();
tc.verifyNotEmpty(st.rmse_mm, 'no RMSE: ' + string(th.note.Text));
tc.verifyLessThan(st.rmse_mm, 0.1);
tc.verifyTrue(contains(th.readout.Text, 'RMSE'));
tc.verifyTrue(any(contains(th.ax1.Legend.String, ds.label)));
% a Part B (ym) dataset must NOT overlay this force run (rule 8)
api.loadBuiltin('partB_caseC_1Hz_raw');
th.dd.Value = numel(app.data); th.dd.ValueChangedFcn(th.dd, []);
tc.verifyEmpty(app.TabApi.time.state().rmse_mm);
tc.verifyTrue(contains(th.note.Text, 'does not match run input'));
end

function testExportAfterRun(tc)
app = tc.TestData.app; api = app.TabApi.data;
runPartAStep(app);
out = api.exportTo(tc.TestData.tmp);
tc.verifyTrue(isfile(out.results) && isfile(out.params));
tc.verifyTrue(isfield(out, 'figure') && isfile(out.figure), 'PNG not written');
txt = fileread(out.results);
L = splitlines(txt);
hdr = L(startsWith(L, '#'));
tc.verifyGreaterThan(numel(hdr), 5);
tc.verifyTrue(contains(txt, 'ta_partA_c4') && contains(txt, 'ode45'));
tc.verifyTrue(contains(txt, source_label('MODEL')) && contains(txt, source_label('TA_SIM')));   % source + parameter source
tc.verifyTrue(contains(txt, '# date:') && contains(txt, '# preset:'));
tc.verifyFalse(startsWith(L{numel(hdr) + 1}, '#'));
cols = split(L{numel(hdr) + 1}, ',');
tc.verifyEqual(cols{1}, 't_s'); tc.verifyTrue(any(strcmp(cols, 'x_m')));
tc.verifyTrue(any(strcmp(cols, 'input_F_N')));
T = readtable(out.results, 'CommentStyle', '#');
tc.verifyEqual(height(T), numel(app.res.t));
tc.verifyEqual(T.x_m, app.res.x(:), 'AbsTol', 1e-9);
J = jsondecode(fileread(out.params));
tc.verifyEqual(J.m, app.p.m, 'RelTol', 1e-12);
tc.verifyEqual(J.k0, app.p.k0, 'RelTol', 1e-12);
tc.verifyTrue(isfield(J, 'src') && isfield(J, 'units'));
tc.verifyTrue(isfield(J, 'export_provenance') && strcmp(J.export_provenance.preset, 'ta_partA_c4'));
d = dir(out.figure); tc.verifyGreaterThan(d.bytes, 1000);
% Section 9 table: written when analysis/validation_table.m exists, otherwise reported, never an error
if exist('validation_table', 'file') == 2
    tc.verifyTrue(isfield(out, 'table9') && isfile(out.table9));
    T = readtable(out.table9);
    tc.verifyTrue(all(ismember({'configuration', 'method', 'wn_rad_s', 'zeta', 'evidence', 'source'}, T.Properties.VariableNames)));
else
    tc.verifyTrue(isfield(out, 'table9_error') && contains(out.table9_error, 'not available yet'));
end
end

function testExportWithoutRunSkipsResults(tc)
app = tc.TestData.app; api = app.TabApi.data;
app.reset();
out = api.exportTo(fullfile(tc.TestData.tmp, 'norun'));
tc.verifyFalse(isfield(out, 'results'));
tc.verifyTrue(isfile(out.params));
end

function testExportRefusesDataFolder(tc)
app = tc.TestData.app; api = app.TabApi.data;
runPartAStep(app);
root = tc.TestData.root;
tc.verifyError(@() api.exportTo(fullfile(root, 'data')), 'tab_data:insideData');
tc.verifyError(@() api.exportTo(fullfile(root, 'data', 'lab2')), 'tab_data:insideData');
newSub = fullfile(root, 'data', 'created_by_test');
tc.verifyError(@() api.exportTo(newSub), 'tab_data:insideData');
tc.verifyFalse(isfolder(newSub), 'a folder was created inside data/');
tc.verifyError(@() api.exportTo(fullfile(root, 'app', '..', 'data', 'x')), 'tab_data:insideData');   % .. is resolved
tc.verifyError(@() api.writeResultsCsv(fullfile(root, 'data', 'r.csv')), 'tab_data:insideData');
tc.verifyError(@() api.writeParamsJson(fullfile(root, 'data', 'p.json')), 'tab_data:insideData');
tc.verifyError(@() api.writePng(fullfile(root, 'data', 'f.png')), 'tab_data:insideData');
tc.verifyError(@() api.writeTable9(fullfile(root, 'data', 't.csv')), 'tab_data:insideData');
tc.verifyFalse(isfile(fullfile(root, 'data', 'r.csv')));
% a sibling folder whose name merely starts with "data" is fine
ok = fullfile(tc.TestData.tmp, 'database_like');
out = api.exportTo(ok);
tc.verifyTrue(isfile(out.params));
end

function testHiddenAppNeverOpensDialogs(tc)
app = tc.TestData.app;
tc.verifyFalse(app.animate);
btns = findall(app.Tab.data, 'Type', 'uibutton');
for txt = {'Import CSV...', 'Export all to folder...', 'Params JSON'}
    b = btns(strcmp({btns.Text}, txt{1}));
    tc.verifyNumElements(b, 1, txt{1});
    b.ButtonPushedFcn(b, []);                  % would block on a dialog if the guard failed
    tc.verifyTrue(contains(app.UI.status.Text, 'disabled while the app is hidden'), txt{1});
end
end

function testImportedPartAUsedByTwin(tc)
app = tc.TestData.app; api = app.TabApi.data;
api.loadBuiltin('partA_step_trial1_c4');
app.UI.subsystem.Value = app.Subsystems{1};
app.UI.preset.Value = 'ta_partA_c4'; app.UI.preset.ValueChangedFcn(app.UI.preset, []);
app.UI.engaged.Value = 'Disengaged'; app.UI.engaged.ValueChangedFcn(app.UI.engaged, []);
app.UI.input.Value = 'Imported array (F)';
tc.verifyTrue(app.run(), 'Imported array (F) run failed');
tc.verifyEqual(app.in.signal, 'F');
end

function testDataUntouchedAndNoOde45(tc)
after = snapshot(fullfile(tc.TestData.root, 'data'));
tc.verifyEqual(after, tc.TestData.before, 'data/ changed');
src = fileread(fullfile(tc.TestData.root, 'app', 'tab_data.m'));
% no ode45 CALL; the word itself is allowed (the export header says "ode45 solution of the model")
tc.verifyEmpty(regexp(src, 'ode45\s*\(', 'once'), 'tab_data.m calls ode45');
end

function s = snapshot(folder)
% name, size, date and a byte checksum of every file under folder
d = dir(fullfile(folder, '**', '*'));
d = d(~[d.isdir]);
s = cell(numel(d), 4);
for i = 1:numel(d)
    f = fullfile(d(i).folder, d(i).name);
    fid = fopen(f, 'r'); b = fread(fid, Inf, 'uint8'); fclose(fid);
    s(i, :) = {f, d(i).bytes, d(i).datenum, sum(double(b) .* mod((1:numel(b))', 251))};
end
[~, k] = sort(s(:, 1)); s = s(k, :);
end
