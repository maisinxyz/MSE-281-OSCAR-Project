function tests = test_tab_data
%TEST_TAB_DATA  S6.8 verify: Experimental Data tab (app/tab_data.m) - datasets, import, export, data/ untouched.
%   Built hidden (matlab -batch safe). Uses api.loadBuiltin / api.importCsv / api.exportTo so no dialog opens.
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
        otherwise
            tc.verifyEmpty(ds.t_s); tc.verifyEmpty(ds.x_m); tc.verifyEmpty(ds.input);
            tc.verifyEqual(ds.input_signal, '');
    end
    if strcmp(ds.kind, 'peaks'), tc.verifyEqual(ds.label, source_label('REAL_OSCAR7')); tc.verifyEqual(ds.rows, 6); end
    if strcmp(ds.kind, 'frf_summary'), tc.verifyEqual(ds.label, source_label('TA_SIM')); end
end
tc.verifyEqual(numel(app.data), n0 + numel(names));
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

function testExportAfterRun(tc)
app = tc.TestData.app; api = app.TabApi.data;
app.UI.preset.Value = 'ta_partA_c4'; app.UI.preset.ValueChangedFcn(app.UI.preset, []);
app.UI.subsystem.Value = app.Subsystems{1};
app.UI.engaged.Value = 'Disengaged'; app.UI.engaged.ValueChangedFcn(app.UI.engaged, []);
app.UI.input.Value = 'Step F';
tc.verifyTrue(app.run());
out = api.exportTo(tc.TestData.tmp);
tc.verifyTrue(isfile(out.results) && isfile(out.params) && isfile(out.figure));
txt = fileread(out.results);
L = splitlines(txt);
hdr = L(startsWith(L, '#'));
tc.verifyGreaterThan(numel(hdr), 5);
tc.verifyTrue(contains(txt, 'ta_partA_c4') && contains(txt, 'ode45'));
tc.verifyFalse(startsWith(L{numel(hdr) + 1}, '#'));
cols = split(L{numel(hdr) + 1}, ',');
tc.verifyEqual(cols{1}, 't_s'); tc.verifyTrue(any(strcmp(cols, 'x_m')));
J = jsondecode(fileread(out.params));
tc.verifyEqual(J.m, app.p.m, 'RelTol', 1e-12);
tc.verifyEqual(J.k0, app.p.k0, 'RelTol', 1e-12);
tc.verifyTrue(isfield(J, 'src') && isfield(J, 'units'));
d = dir(out.figure); tc.verifyGreaterThan(d.bytes, 1000);
if exist('validation_table', 'file') ~= 2, tc.verifyFalse(isfield(out, 'table9')); end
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
tc.verifyFalse(contains(src, 'ode45'));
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
