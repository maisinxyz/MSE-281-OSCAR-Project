function api = tab_data(app, parentTab)
%TAB_DATA  Tab 6 "Experimental Data": dataset table, preview, import, export with provenance (plan S6.8).
%   api = tab_data(app, parentTab)   builds the tab inside parentTab and returns
%     api.update()                      refresh the table and preview from app.data (called by the app)
%     api.builtinNames()                names of every usable built-in dataset (file stems under data/)
%     api.loadBuiltin(name)             load one built-in dataset, app.addData(ds), return ds (no dialog).
%                                       Also accepts the short names 'partA_trial1' / 'partA_trial2'.
%     api.importCsv(file, map, meta)    import any CSV through load_any_csv (no dialog); see below
%     api.exportTo(folder)              write results CSV (only after a run), params JSON, figure PNG and the
%                                       Section 9 table CSV into folder; returns a struct of the written paths
%                                       (fields results, params, figure, table9; a failed PNG or table gives
%                                       figure_error / table9_error text instead). Errors with
%                                       tab_data:insideData when folder is data/ or inside it.
%     api.writeResultsCsv(f), api.writeParamsJson(f), api.writePng(f), api.writeTable9(f)
%                                       the single-file exporters (same data/ guard)
%     api.select(i)                     select table row i for the preview
%   Dialogs (uigetfile, uiputfile, uigetdir, the CSV mapping dialog) open only from the buttons and only when
%   the app is visible; a hidden app (tests, matlab -batch) never opens one.
%
%   Functions called: load_lab1_peaks, load_lab2_sim, load_lab2_summary, load_any_csv, source_label, unit_conv,
%   validation_table (Section 9 table, plan S7.1; the struct-array contract is below), app.addData,
%   app.buildParams. No equations, no integration (rules 2, 5).
%   Section 9 table: R = validation_table() returns a struct array with fields configuration, method, wn_rad_s,
%   wn_text, zeta, zeta_text, evidence, source; it is written with writetable(struct2table(R), file). If the
%   function does not exist yet the export says "Section 9 table not available yet" and goes on.
%
%   Dataset contract (consumed by the Time Response tab and the Digital Twin 'Imported array' input):
%     name, label (a source_label value), t_s [s] column ([] if not a time series), x_m [m] column or [],
%     input (SI column or []), input_signal ('ym'|'F'|'u'|'xdd'|'va'|'' ), units (note of the ORIGINAL units),
%     file, io ('<source>: <input> -> <output>'), config ('<OSCAR ID or TA sim>; <configuration>'),
%     rows, notes, kind ('timeseries'|'peaks'|'frf_summary').
%   One extra field, payload, keeps the loader's own struct for the preview of peaks / FRF summaries.
%   Summaries and peaks have input_signal = '' so they can never be mistaken for an input array.
%
%   Units: every conversion goes through unit_conv inside the loaders (load_lab2_sim, load_any_csv, ...).
%   CLAUDE.md rule 6: files in data/ are only read, never written; exports go to a folder the user picks.
%   Rule 8: every dataset names its input (F, ym, ...); X/Ym, X/F and X/U are never mixed.
%   importCsv map fields (load_any_csv): time_col, time_units, signal_col, signal_units (a length unit),
%     source (REAL_OSCAR7|TA_SIM|MODEL|ILLUSTRATIVE, required), input_col, input_units; meta fields:
%     input_signal ('ym'|'F'|'u'|'xdd'|'va'), oscar_id, configuration, notes.
%   Source: IMPLEMENTATION_PLAN.md S6.8, data/README.md.

root = fileparts(fileparts(mfilename('fullpath')));
names = builtinList(root);
sel = 0;                                    % selected table row

% ------------------------------------------------------------------ layout
g = uigridlayout(parentTab, [1 2], 'ColumnWidth', {'1.25x', '1x'}, 'Padding', 8);
left = uigridlayout(g, [3 1], 'RowHeight', {'1x', 124, 124}, 'Padding', 0);
tbl = uitable(left, 'ColumnName', {'File', 'Source label', 'OSCAR ID / TA sim', 'Configuration', ...
    'Units (original)', 'Input -> output', 'Rows', 'Notes'}, ...
    'ColumnWidth', {150, 150, 90, 190, 150, 190, 50, 260}, 'RowName', {}, ...
    'CellSelectionCallback', @onSelect);

impP = uipanel(left, 'Title', 'Import');
ig = uigridlayout(impP, [3 3], 'RowHeight', {26, 26, '1x'}, 'ColumnWidth', {110, '1x', 120}, 'Padding', 6);
uilabel(ig, 'Text', 'Built-in dataset');
ddBuiltin = uidropdown(ig, 'Items', names, 'Value', names{1});
btnBuiltin = uibutton(ig, 'Text', 'Load built-in', 'ButtonPushedFcn', @(~, ~) onLoadBuiltin());
uilabel(ig, 'Text', 'Any CSV file');
uilabel(ig, 'Text', 'Pick columns, units and the source in a dialog (units converted with unit_conv).', ...
    'FontAngle', 'italic');
btnCsv = uibutton(ig, 'Text', 'Import CSV...', 'ButtonPushedFcn', @(~, ~) onImportCsv());
note = uilabel(ig, 'Text', ['Loaded datasets feed the Time Response overlay and the Digital Twin ' ...
    '"Imported array" input (matching input only: F or ym).'], 'WordWrap', 'on', 'VerticalAlignment', 'top');
note.Layout.Row = 3; note.Layout.Column = [1 3];

expP = uipanel(left, 'Title', 'Export (SI units, provenance header)');
eg = uigridlayout(expP, [3 3], 'RowHeight', {26, 26, '1x'}, 'ColumnWidth', {'1x', '1x', '1x'}, 'Padding', 6);
uibutton(eg, 'Text', 'Results CSV (last run)', 'ButtonPushedFcn', @(~, ~) onExportOne('csv'));
uibutton(eg, 'Text', 'Params JSON', 'ButtonPushedFcn', @(~, ~) onExportOne('json'));
uibutton(eg, 'Text', 'Figure PNG', 'ButtonPushedFcn', @(~, ~) onExportOne('png'));
uibutton(eg, 'Text', 'Section 9 table CSV', 'ButtonPushedFcn', @(~, ~) onExportOne('t9'), ...
    'Tooltip', 'Needs analysis/validation_table.m (plan S7.1)');
uibutton(eg, 'Text', 'Export all to folder...', 'ButtonPushedFcn', @(~, ~) onExportAll());
note2 = uilabel(eg, 'Text', ['Results/params describe the last Run of the Digital Twin tab; the PNG is ' ...
    'the whole app window as currently shown.'], 'WordWrap', 'on', 'VerticalAlignment', 'top');
note2.Layout.Row = 3; note2.Layout.Column = [1 3];

rg = uigridlayout(g, [3 1], 'RowHeight', {34, '1x', '1x'}, 'Padding', 0);
info = uilabel(rg, 'Text', 'Select a dataset in the table to preview it.', 'WordWrap', 'on', ...
    'FontAngle', 'italic', 'VerticalAlignment', 'top');
ax1 = uiaxes(rg); ax2 = uiaxes(rg);

api = struct('update', @update, 'builtinNames', @() names, 'loadBuiltin', @loadBuiltin, ...
    'importCsv', @importCsv, 'exportTo', @exportTo, 'select', @selectRow, ...
    'writeResultsCsv', @writeResultsCsv, 'writeParamsJson', @writeParamsJson, 'writePng', @writePng, ...
    'writeTable9', @writeTable9);
update();

% ================================================================== callbacks
    function update()
        n = numel(app.data);
        D = cell(n, 8);
        for i = 1:n
            ds = app.data{i};
            cfg = getf(ds, 'config', '');
            k = find(cfg == ';', 1);
            if isempty(k), idTxt = cfg; cfgTxt = ''; else, idTxt = strtrim(cfg(1:k-1)); cfgTxt = strtrim(cfg(k+1:end)); end
            D(i, :) = {baseName(getf(ds, 'file', getf(ds, 'name', '?'))), getf(ds, 'label', ''), idTxt, cfgTxt, ...
                getf(ds, 'units', ''), getf(ds, 'io', ''), num2str(getf(ds, 'rows', 0)), getf(ds, 'notes', '')};
        end
        tbl.Data = D;
        if sel > n, sel = n; end
        if n == 0, sel = 0; end
        if sel == 0 && n > 0, sel = n; end
        preview();
    end

    function onSelect(~, ev)
        if ~isempty(ev.Indices), sel = ev.Indices(1, 1); preview(); end
    end

    function selectRow(i)
        sel = i; preview();
    end

    function onLoadBuiltin()
        try
            loadBuiltin(ddBuiltin.Value);
        catch ME
            fail('Load built-in failed', ME);
        end
    end

    function onImportCsv()
        if ~dialogsAllowed('Import CSV'), return, end
        [f, pth] = uigetfile({'*.csv;*.txt', 'CSV files'; '*.*', 'All files'}, 'Import CSV', root);
        figure(app.UIFigure);
        if isequal(f, 0), return, end
        file = fullfile(pth, f);
        try
            hdr = readtable(file, 'CommentStyle', '#', 'Delimiter', ',', 'VariableNamingRule', 'preserve');
            [map, meta] = importDialog(app.UIFigure, hdr.Properties.VariableNames, f);
            if isempty(map), return, end
            importCsv(file, map, meta);
        catch ME
            fail('Import CSV failed', ME);
        end
    end

    function onExportOne(kind)
        if ~dialogsAllowed('Export'), return, end
        try
            switch kind
                case 'csv', [f, p] = uiputfile('oscar_run_results.csv', 'Results CSV'); fn = @writeResultsCsv;
                case 'json', [f, p] = uiputfile('oscar_params.json', 'Params JSON'); fn = @writeParamsJson;
                case 'png', [f, p] = uiputfile('oscar_figure.png', 'Figure PNG'); fn = @writePng;
                case 't9', [f, p] = uiputfile('validation_table.csv', 'Section 9 table'); fn = @writeTable9;
            end
            figure(app.UIFigure);
            if isequal(f, 0), return, end
            fn(fullfile(p, f));
            app.setStatus(['Exported ' fullfile(p, f)]);
        catch ME
            fail('Export failed', ME);
        end
    end

    function onExportAll()
        if ~dialogsAllowed('Export'), return, end
        try
            d = uigetdir(root, 'Export folder');
            figure(app.UIFigure);
            if isequal(d, 0), return, end
            out = exportTo(d);
            msg = sprintf('Exported to %s: %s', d, strjoin(fieldnames(out)', ', '));
            app.setStatus(msg);
        catch ME
            fail('Export failed', ME);
        end
    end

    function ok = dialogsAllowed(what)
        % File dialogs only from a visible app; a hidden app (tests) must never block on one.
        ok = app.animate;
        if ~ok
            app.setStatus([what ': file dialogs are disabled while the app is hidden (use the tab api).']);
        end
    end

    function fail(ttl, ME)
        app.setStatus([ttl ': ' ME.message]);
        if app.animate, uialert(app.UIFigure, ME.message, ttl); end
    end

% ================================================================== import
    function ds = loadBuiltin(name)
        name = char(name);
        ds = builtinDataset(root, name);
        app.addData(ds);
        app.setStatus(sprintf('Loaded %s (%s).', ds.name, ds.label));
    end

    function ds = importCsv(file, map, meta)
        D = load_any_csv(file, map);                    % converts to SI with unit_conv, requires a source
        valid = {'ym', 'F', 'u', 'xdd', 'va'};
        if ~isfield(meta, 'input_signal') || isempty(meta.input_signal)
            meta.input_signal = '';                     % never guess an input (rule 8) ...
            if any(strcmp(D.input_name, valid)), meta.input_signal = D.input_name; end   % ... unless the map names it
        end
        if isempty(D.u), meta.input_signal = ''; end
        if ~isempty(meta.input_signal) && ~any(strcmp(meta.input_signal, valid))
            error('tab_data:badInput', 'input_signal must be one of ym, F, u, xdd, va (or empty), not "%s".', meta.input_signal);
        end
        if ~isfield(meta, 'oscar_id') || isempty(meta.oscar_id), meta.oscar_id = 'unspecified'; end
        if ~isfield(meta, 'configuration'), meta.configuration = ''; end
        if ~isfield(meta, 'notes'), meta.notes = ''; end
        u = D.units_original;
        unitTxt = sprintf('t [%s], x [%s]', u.time, u.signal);
        inTxt = 'no input';
        if ~isempty(D.u)
            unitTxt = sprintf('%s, %s [%s]', unitTxt, D.input_name, u.input);
            inTxt = sprintf('%s', D.input_name);
        end
        % Imported-array inputs need strictly increasing t: keep the LAST row at each repeated time stamp.
        [tu, iu] = unique(D.t_s, 'last');
        if numel(tu) < numel(D.t_s)
            meta.notes = strtrim(sprintf('%s %d repeated-time row(s) dropped (kept the last at each t); file unchanged.', ...
                meta.notes, numel(D.t_s) - numel(tu)));
        end
        uIn = D.u;
        if ~isempty(uIn), uIn = uIn(iu); end
        ds = makeDs(baseName(file), D.label, tu, D.y(iu), uIn, meta.input_signal, [unitTxt ' (converted to SI on import)'], ...
            file, sprintf('User CSV: %s -> %s', inTxt, D.output_name), ...
            sprintf('%s; %s', meta.oscar_id, meta.configuration), numel(tu), meta.notes, 'timeseries', D);
        app.addData(ds);
        app.setStatus(sprintf('Imported %s (%s, %d rows).', ds.name, ds.label, ds.rows));
    end

% ================================================================== preview
    function preview()
        cla(ax1); cla(ax2);
        legend(ax1, 'off'); legend(ax2, 'off');
        ax2.XScale = 'linear'; ax2.YScale = 'linear'; ax1.XScale = 'linear'; ax1.YScale = 'linear';
        if sel < 1 || sel > numel(app.data)
            info.Text = 'No dataset loaded yet. Load a built-in dataset or import a CSV.';
            title(ax1, ''); title(ax2, ''); return
        end
        ds = app.data{sel};
        info.Text = sprintf('%s | %s | %s | %s', getf(ds, 'name', ''), getf(ds, 'label', ''), ...
            getf(ds, 'io', ''), getf(ds, 'units', ''));
        try
            switch getf(ds, 'kind', 'timeseries')
                case 'peaks',       previewPeaks(ds);
                case 'frf_summary', previewFrf(ds);
                otherwise,          previewTime(ds);
            end
        catch ME
            title(ax1, ['Preview failed: ' ME.message], 'Interpreter', 'none');
        end
    end

    function previewTime(ds)
        t = ds.t_s;
        plot(ax1, t, unit_conv(ds.x_m, 'm', 'mm'), 'LineWidth', 1.2);
        grid(ax1, 'on'); xlabel(ax1, 't (s)'); ylabel(ax1, 'x (mm)  [cart displacement]');
        title(ax1, [ds.label '  -  output x'], 'Interpreter', 'none');
        if ~isempty(ds.input)
            switch ds.input_signal
                case 'ym', y = unit_conv(ds.input, 'm', 'mm'); yl = 'y_m (mm)  [motor-side input]';
                case 'F',  y = ds.input; yl = 'F (N)  [force input]';
                otherwise, y = ds.input; yl = [ds.input_signal ' (SI)  [input]'];
            end
            plot(ax2, t, y, 'Color', [0.85 0.33 0.1], 'LineWidth', 1.2);
            ylabel(ax2, yl);
            title(ax2, ['input: ' ds.input_signal], 'Interpreter', 'none');
        else
            text(ax2, 0.5, 0.5, 'This dataset has no input column.', 'Units', 'normalized', ...
                'HorizontalAlignment', 'center');
            title(ax2, 'input: none', 'Interpreter', 'none');
        end
        grid(ax2, 'on'); xlabel(ax2, 't (s)');
    end

    function previewPeaks(ds)
        L1 = getf(ds, 'payload', []);
        if isempty(L1) || ~isfield(L1, 'trials')
            title(ax1, 'No peak payload to preview.'); return
        end
        hold(ax1, 'on'); hold(ax2, 'on');
        for i = 1:numel(L1.trials)
            tr = L1.trials(i);
            plot(ax1, 1:numel(tr.peaks_raw_mm), tr.peaks_raw_mm, '-o', 'DisplayName', [tr.label ' raw']);
            plot(ax2, tr.t_s, tr.peaks_corr_mm, '-s', 'DisplayName', [tr.label ' corrected']);
        end
        yline(ax1, L1.clip_level_mm, '--', 'clip 41.08 mm', 'HandleVisibility', 'off');
        hold(ax1, 'off'); hold(ax2, 'off');
        grid(ax1, 'on'); grid(ax2, 'on');
        xlabel(ax1, 'peak number'); ylabel(ax1, 'raw peak (mm, from sensor zero)');
        xlabel(ax2, 't (s)'); ylabel(ax2, 'offset-corrected peak (mm, raw - rest)');
        title(ax1, [ds.label ' - raw peaks (no input: free release)'], 'Interpreter', 'none');
        title(ax2, 'offset-corrected peaks vs time', 'Interpreter', 'none');
        legend(ax1, 'Location', 'northeast', 'FontSize', 8); legend(ax2, 'Location', 'northeast', 'FontSize', 8);
    end

    function previewFrf(ds)
        S = getf(ds, 'payload', []);
        if isempty(S), title(ax1, 'No FRF payload to preview.'); return, end
        if strcmp(S.io, 'X/Ym')
            gn = S.gain_mm_per_mm; gl = '|X/Y_m| (mm/mm)'; pair = 'input y_m -> output x';
        else
            gn = S.gain_mm_per_N; gl = '|X/F| (mm/N)'; pair = 'input F -> output x';
        end
        loglog(ax1, S.f_Hz, gn, '-o', 'LineWidth', 1.2); grid(ax1, 'on');
        xlabel(ax1, 'f (Hz)'); ylabel(ax1, gl);
        title(ax1, [S.label ' - ' S.io ' gain (' pair ')'], 'Interpreter', 'none');
        semilogx(ax2, S.f_Hz, S.phase_deg, '-o', 'LineWidth', 1.2); grid(ax2, 'on');
        xlabel(ax2, 'f (Hz)'); ylabel(ax2, 'phase (deg, negative = lag)');
        title(ax2, [S.io ' phase'], 'Interpreter', 'none');
    end

% ================================================================== export
    function out = exportTo(folder)
        folder = char(folder);
        guardPath(root, folder);                       % refuse data/ BEFORE creating anything
        if ~isfolder(folder), mkdir(folder); end
        out = struct();
        if ~isempty(app.res)
            out.results = fullfile(folder, 'oscar_run_results.csv'); writeResultsCsv(out.results);
        end
        out.params = fullfile(folder, 'oscar_params.json'); writeParamsJson(out.params);
        try
            f = fullfile(folder, 'oscar_figure.png'); writePng(f); out.figure = f;
        catch ME
            out.figure_error = ME.message;
        end
        try
            f = fullfile(folder, 'validation_table.csv'); writeTable9(f); out.table9 = f;
        catch ME
            out.table9_error = ME.message;
        end
    end

    function writeResultsCsv(path)
        guardPath(root, fileparts(char(path)));
        r = app.res;
        if isempty(r), error('tab_data:noRun', 'No run yet: press Run in the Digital Twin tab first.'); end
        cols = {'t_s', r.t(:)};
        units = struct('x', 'x_m', 'xd', 'xd_m_s', 'xdd', 'xdd_m_s2', 'ahat', 'ahat_m_s2', 'va', 'va_V', 'vf', 'vf_V', ...
            'w', 'w_rad_s', 'theta', 'theta_rad', 'z', 'z_m', 'zd', 'zd_m_s', 'ym', 'ym_m');
        f = fieldnames(units);
        for i = 1:numel(f)
            if isfield(r, f{i}) && isnumeric(r.(f{i})) && numel(r.(f{i})) == numel(r.t)
                cols(end+1, :) = {units.(f{i}), r.(f{i})(:)}; %#ok<AGROW>
            end
        end
        inName = getf(r, 'input_name', 'none');
        if ~strcmp(inName, 'none') && isfield(r, 'input') && numel(r.input) == numel(r.t)
            cols(end+1, :) = {sprintf('input_%s_%s', inName, inputUnitTag(inName)), r.input(:)};
        end
        M = [cols{:, 2}];
        inDesc = ''; if ~isempty(app.in) && isfield(app.in, 'desc'), inDesc = app.in.desc; end
        dsTxt = cell(1, numel(app.data));
        for i = 1:numel(app.data)
            dsTxt{i} = sprintf('%s = %s', getf(app.data{i}, 'name', '?'), getf(app.data{i}, 'label', '?'));
        end
        if isempty(dsTxt), dsTxt = {'none'}; end
        fid = fopen(path, 'w', 'n', 'UTF-8');
        if fid < 0, error('tab_data:write', 'Cannot write %s', path); end
        c = onCleanup(@() fclose(fid));
        fprintf(fid, '# OSCAR 7 Digital Twin (MSE 281) - results of the last Digital Twin run\n');
        fprintf(fid, '# date: %s\n', char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss')));
        fprintf(fid, '# source label: %s (ode45 solution of the model; this is not measured data)\n', source_label('MODEL'));
        fprintf(fid, '# parameter source: %s\n', getf(r, 'label', 'unknown'));
        fprintf(fid, '# preset: %s\n', app.presetName);
        fprintf(fid, '# subsystem: %s\n', getf(r, 'subsystem', app.subsystem));
        fprintf(fid, '# input: %s (signal: %s)\n', inDesc, inName);
        fprintf(fid, '# solver: %s (steps: %s)\n', getf(r, 'solver', 'unknown'), num2str(getf(r, 'nsteps', NaN)));
        fprintf(fid, '# datasets loaded in the app: %s\n', strjoin(dsTxt, '; '));
        fprintf(fid, '# git commit: %s\n', gitCommit(root));
        fprintf(fid, '# units: SI (m, m/s, m/s^2, rad, rad/s, s, V); the unit is the last part of each column name\n');
        fprintf(fid, '%s\n', strjoin(cols(:, 1)', ','));
        fprintf(fid, [repmat('%.10g,', 1, size(M, 2) - 1) '%.10g\n'], M');
    end

    function writeParamsJson(path)
        guardPath(root, fileparts(char(path)));
        if ~isempty(app.p), P = app.p; else, P = app.buildParams(); end
        P = sanitize(P);
        P.export_provenance = struct('source_label', source_label('MODEL'), ...
            'parameter_label', getf(P, 'label', ''), 'preset', app.presetName, ...
            'date', char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss')), 'git_commit', gitCommit(root));
        txt = jsonencode(P, 'PrettyPrint', true);
        fid = fopen(path, 'w');
        if fid < 0, error('tab_data:write', 'Cannot write %s', path); end
        c = onCleanup(@() fclose(fid));
        fwrite(fid, unicode2native(txt, 'UTF-8'), 'uint8');
    end

    function writePng(path)
        guardPath(root, fileparts(char(path)));
        try
            exportapp(app.UIFigure, path);               % whole app window as currently shown
        catch
            try
                exportgraphics(app.UIFigure, path);
            catch
                exportgraphics(app.UI.traceAx, path);   % last resort: the Digital Twin trace axes
            end
        end
        if ~isfile(path), error('tab_data:png', 'PNG was not written: %s', path); end
    end

    function writeTable9(path)
        guardPath(root, fileparts(char(path)));
        if exist('validation_table', 'file') ~= 2
            error('tab_data:table9', 'Section 9 table not available yet (analysis/validation_table.m is not written).');
        end
        try
            R = validation_table();                        % plan S7.1: struct array, one row per configuration/method
            if istable(R), T = R; else, T = struct2table(R); end
            writetable(T, path);
        catch ME
            error('tab_data:table9', 'Section 9 table not available yet (%s).', ME.message);
        end
    end
end

% ====================================================================== local helpers
function names = builtinList(root)
% Every usable data file under data/, by name (file stem). Order: Part A, Part B raw, summaries, Lab 1.
a = dir(fullfile(root, 'data', 'lab2', 'partA_step', '*.csv'));
b = dir(fullfile(root, 'data', 'lab2', 'partB_sweep', '*_raw.csv'));
names = [stems({a.name}), stems({b.name}), {'partB_caseC_sweep_summary', 'xf_sweep_summary_transcribed', ...
    'lab1_peaks_transcribed'}];
end

function c = stems(c)
c = cellfun(@(s) s(1:end-4), c, 'UniformOutput', false);
end

function ds = builtinDataset(root, name)
switch name
    case 'lab1_peaks_transcribed'
        L1 = load_lab1_peaks();
        flagged = strjoin({L1.trials([L1.trials.clipped]).label}, ', ');
        notes = sprintf(['Peaks only, no time series. Raw peaks from sensor zero; corrected = raw - rest. ' ...
            'First peak clipped at %.2f mm in: %s. D2 uses the Fig 9 values (D6).'], L1.clip_level_mm, flagged);
        ds = makeDs('Lab 1 peaks', L1.label, [], [], [], '', ...
            'peaks mm (raw, from sensor zero), t s, rest mm, load kg (original: mm, s, kg)', L1.file, ...
            'REAL OSCAR 7 free release: no input -> peak positions', ...
            'OSCAR 7; motor/cable disengaged, no dampers, small/medium springs, 0.6/0.8/1.2 kg load', ...
            numel(L1.trials), notes, 'peaks', L1);
    case 'partB_caseC_sweep_summary'
        S = load_lab2_summary('XYm');
        ds = makeDs('TA X/Ym summary', S.label, [], [], [], '', 'f Hz, gain mm/mm, phase deg', S.file, ...
            'TA Lab 2 Part B sweep summary: input y_m -> output x, gain X/Ym (mm/mm)', ...
            sprintf('TA sim; Case C: m=%g kg, km=%g, k0=%g N/m, c0=%g, cm=%g N s/m, A=10 mm', S.params.m_kg, ...
            S.params.km_N_m, S.params.k0_N_m, S.params.c0_N_s_m, S.params.cm_N_s_m), S.n, ...
            'Idealized simulator, not hardware. 1.25/1.5/1.75 Hz are summary-only. Not X/U (no PWM data).', ...
            'frf_summary', S);
    case 'xf_sweep_summary_transcribed'
        S = load_lab2_summary('XF');
        ds = makeDs('TA X/F summary', S.label, [], [], [], '', 'f Hz, gain mm/N, phase deg', S.file, ...
            'TA Lab 2 Part C sweep summary: input F -> output x, gain X/F (mm/N)', ...
            sprintf('TA sim; Case A direct force: m=%g kg, k=%g N/m, c=%g N s/m, Fa=%g N', S.params.m_kg, ...
            S.params.k_N_m, S.params.c_N_s_m, S.params.Fa_N), S.n, ...
            'Hand-transcribed from the completed-measurements sheet; raw runs 18-25 not available. Not X/ym.', ...
            'frf_summary', S);
    otherwise
        file = findRaw(root, name);
        L2 = load_lab2_sim(file);
        switch L2.input_name
            case 'F_N'
                sig = 'F'; p = L2.params;
                io = 'TA Lab 2 Part A step: F -> x';
                cfg = sprintf('TA sim; Case A force step: m=%g kg, k=%g+%g N/m, c=%g N s/m, F0=%g N at t=%g s', ...
                    p.m_kg, p.k1_N_m, p.k2_N_m, p.c_N_s_m, p.step_force_N, p.step_onset_s);
                notes = 'Idealized simulator export (1 kHz, no friction/noise), not hardware. Input is force F, not PWM.';
            otherwise
                sig = 'ym'; p = L2.params;
                io = sprintf('TA Lab 2 Part B (Case C) sine %g Hz: ym -> x', p.frequency_Hz);
                cfg = sprintf('TA sim; Case C: m=%g kg, km=%g, k0=%g N/m, c0=%g, cm=%g N s/m, A=%g mm', p.m_kg, ...
                    p.km_N_m, p.k0_N_m, p.c0_N_s_m, p.cm_N_s_m, 1000*p.motor_amplitude_m);
                notes = 'Idealized simulator export, not hardware. Input is motor-side displacement ym, not X/U.';
        end
        % The TA export repeats the step instant (several rows at the same t). Imported-array inputs need strictly
        % increasing t, so keep the LAST row at each repeated time (the post-step value, matching t >= t_step).
        [tu, iu] = unique(L2.t_s, 'last');
        nDup = numel(L2.t_s) - numel(tu);
        if nDup > 0
            notes = sprintf('%s %d repeated-time row(s) dropped (kept the last at each t); file unchanged.', notes, nDup);
        end
        uo = L2.units_original;
        [~, name] = fileparts(file);                       % canonical stem (also resolves the short names)
        ds = makeDs(name, L2.label, tu, L2.x_m(iu), L2.input(iu), sig, ...
            sprintf('t %s, x %s, input %s (already SI)', uo.time, uo.x, uo.input), L2.file, io, cfg, numel(tu), notes, ...
            'timeseries', []);
end
end

function file = findRaw(root, name)
c = {fullfile(root, 'data', 'lab2', 'partA_step', [name '.csv']), fullfile(root, 'data', 'lab2', 'partB_sweep', [name '.csv'])};
for i = 1:numel(c)
    if isfile(c{i}), file = c{i}; return, end
end
tok = regexp(name, '^partA_(trial\d)$', 'tokens', 'once');      % short names: partA_trial1, partA_trial2
if ~isempty(tok)
    d = dir(fullfile(root, 'data', 'lab2', 'partA_step', ['partA_step_' tok{1} '_*.csv']));
    if ~isempty(d), file = fullfile(d(1).folder, d(1).name); return, end
end
error('tab_data:unknownDataset', 'Unknown built-in dataset "%s".', name);
end

function ds = makeDs(name, label, t, x, u, sig, units, file, io, cfg, rows, notes, kind, payload)
ds = struct('name', char(name), 'label', char(label), 't_s', t(:), 'x_m', x(:), 'input', u(:), ...
    'input_signal', sig, 'units', units, 'file', char(file), 'io', io, 'config', cfg, 'rows', rows, ...
    'notes', notes, 'kind', kind, 'payload', payload);
if isempty(t), ds.t_s = []; end
if isempty(x), ds.x_m = []; end
if isempty(u), ds.input = []; end
end

function v = getf(s, f, default)
if isstruct(s) && isfield(s, f) && ~isempty(s.(f)), v = s.(f); else, v = default; end
end

function b = baseName(file)
[~, n, e] = fileparts(char(file));
b = [n e];
end

function t = inputUnitTag(sig)
% Unit tag for the exported input column (SI units of the input signal, as make_input defines them).
switch sig
    case 'ym',  t = 'm';
    case 'F',   t = 'N';
    case 'xdd', t = 'm_s2';
    case 'va',  t = 'V';
    otherwise,  t = 'SI';
end
end

function guardPath(root, folder)
% CLAUDE.md rule 6: nothing is ever written into data/. Error tab_data:insideData when folder is data/ or below it.
dataDir = absPath(fullfile(root, 'data'));
f = absPath(folder);
if strcmpi(f, dataDir) || startsWith(lower(f), lower([dataDir filesep]))
    error('tab_data:insideData', 'Refusing to write into the project data/ folder (%s). Choose another folder.', f);
end
end

function a = absPath(p)
% Absolute, normalised path. Works for folders that do not exist yet: . and .. are resolved textually, then the
% nearest existing ancestor is resolved through fileattrib (so a relative path or a symlinked parent still compares right).
p = char(p);
if isempty(p), p = pwd; end
if isempty(regexp(p, '^([A-Za-z]:)?[\\/]', 'once')), p = fullfile(pwd, p); end
parts = regexp(p, '[\\/]', 'split');
keep = {};
for i = 1:numel(parts)
    switch parts{i}
        case {'', '.'}
        case '..', if ~isempty(keep), keep(end) = []; end
        otherwise, keep{end + 1} = parts{i}; %#ok<AGROW>
    end
end
a = strjoin(keep, filesep);
if p(1) == filesep, a = [filesep a]; end
q = a; tail = {};
while ~isempty(q) && ~isfolder(q)
    [par, nm] = fileparts(q);
    if strcmp(par, q), break, end
    tail = [{nm}, tail]; q = par; %#ok<AGROW>
end
if ~isempty(q) && isfolder(q)
    [ok, info] = fileattrib(q);
    if ok && isstruct(info), a = strjoin([{info.Name}, tail], filesep); end
end
a = regexprep(a, '[\\/]+$', '');
end

function c = gitCommit(root)
c = 'unavailable';
try
    [st, out] = system(sprintf('git -C "%s" rev-parse --short HEAD', root));
    if st == 0, c = strtrim(out); end
catch
end
end

function v = sanitize(v)
% Make a params struct JSON-safe: function handles become their text, recursively.
if isa(v, 'function_handle')
    v = func2str(v);
elseif isstruct(v)
    for k = 1:numel(v)
        f = fieldnames(v);
        for i = 1:numel(f), v(k).(f{i}) = sanitize(v(k).(f{i})); end
    end
elseif iscell(v)
    for i = 1:numel(v), v{i} = sanitize(v{i}); end
elseif isstring(v)
    v = cellstr(v);
end
end

function [map, meta] = importDialog(parentFig, cols, fname)
% Small modal dialog: column and unit mapping, source label, input signal. Returns map = [] on cancel.
map = []; meta = struct();
dlg = uifigure('Name', ['Import ' fname], 'WindowStyle', 'modal', 'Position', [0 0 520 440]);
movegui(dlg, 'center');
g = uigridlayout(dlg, [11 2], 'ColumnWidth', {160, '1x'}, 'RowHeight', repmat({26}, 1, 11));
none = '(none)';
    function d = row(txt, items, val)
        uilabel(g, 'Text', txt);
        d = uidropdown(g, 'Items', items, 'Value', val);
    end
tcol = row('Time column', cols, cols{1});
tun = row('Time units', {'s', 'ms'}, 's');
scol = row('Signal column (cart x)', cols, cols{min(2, numel(cols))});
sun = row('Signal units (length)', {'m', 'mm', 'cm'}, 'mm');
src = row('Source (required)', {'(choose)', 'REAL_OSCAR7', 'TA_SIM', 'MODEL', 'ILLUSTRATIVE'}, '(choose)');
isig = row('Input signal', {none, 'ym', 'F', 'u', 'xdd', 'va'}, none);
icol = row('Input column', [{none} cols], none);
iun = row('Input units', {'m', 'mm', 'cm'}, 'm');
isig.ValueChangedFcn = @(~, ~) setIn();
    function setIn()
        switch isig.Value
            case 'ym', iun.Items = {'m', 'mm', 'cm'};
            case 'F', iun.Items = {'N'};
            case 'xdd', iun.Items = {'m/s^2', 'mm/s^2'};
            otherwise, iun.Items = {'-'};
        end
        iun.Value = iun.Items{1};
    end
uilabel(g, 'Text', 'OSCAR ID');
idEdit = uieditfield(g, 'text', 'Value', '');
uilabel(g, 'Text', 'Configuration');
cfgEdit = uieditfield(g, 'text', 'Value', '');
b = uigridlayout(g, [1 2], 'Padding', 0);
b.Layout.Column = [1 2];
uibutton(b, 'Text', 'Import', 'ButtonPushedFcn', @(~, ~) ok());
uibutton(b, 'Text', 'Cancel', 'ButtonPushedFcn', @(~, ~) delete(dlg));
dlg.CloseRequestFcn = @(~, ~) delete(dlg);
    function ok()
        if strcmp(src.Value, '(choose)')
            uialert(dlg, 'Choose the source: imported data must be labelled.', 'Source required'); return
        end
        if strcmp(isig.Value, none) ~= strcmp(icol.Value, none)
            uialert(dlg, 'Choose both an input signal and an input column, or neither.', 'Input'); return
        end
        map = struct('time_col', tcol.Value, 'time_units', tun.Value, 'signal_col', scol.Value, ...
            'signal_units', sun.Value, 'output_name', 'x', 'source', src.Value);
        meta = struct('oscar_id', idEdit.Value, 'configuration', cfgEdit.Value, 'notes', ['imported from ' fname]);
        if ~strcmp(isig.Value, none)
            map.input_col = icol.Value; map.input_units = iun.Value; map.input_name = isig.Value;
            meta.input_signal = isig.Value;
        end
        delete(dlg);
    end
if nargin > 0 && ~isempty(parentFig), uiwait(dlg); end
end
