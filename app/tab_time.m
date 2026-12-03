function api = tab_time(app, parentTab)
%TAB_TIME  Tab 2 "Time response" of OscarTwinApp (plan S6.4, section 11.1).
%   api = tab_time(app, parentTab)   builds the tab into the given uitab.
%   api.update()   redraws from app.res / app.held / app.data (called after every Run, Reset,
%                  hold, clear-held and data change). Never errors on an empty state.
%   api.h          handles (ax1, ax2, ax3, dd, clear, heldCount, hint, readout, note, details) for tests.
%   api.state()    struct: mode, rmse_mm, readout text, note text of the last redraw.
%
%   Layout (display only): title + one hint line, a toolbar card (overlay data, held runs), an optional
%   result banner (RMSE) and note banner, a white card with up to three stacked plots, and a collapsed
%   "Details" section (run description, parameter source, solver, overlay rule).
%
%   What it shows (units in every axis label, source label in every legend):
%     cart / full   ax1  x(t) [mm]: model + held runs (dashed) + matching dataset
%                   ax2  the input signal in its own units (dataset input too when overlaid)
%                   ax3  true xdd [m/s^2]; full twin adds virtual ahat [m/s^2] and vf [V, right axis]
%     motor         ax1  omega(t) [rad/s],  ax2  theta(t) [rad],  ax3  input u
%     accel_only    ax1  input xdd [m/s^2], ax2  ahat [m/s^2],    ax3  proof mass z [mm]
%     rc_only       ax1  input va [V],      ax2  vf [V]
%   Dataset overlay only when ds.input_signal equals the run's input signal (CLAUDE.md rule 8:
%   X/U, X/F and X/Ym are different pairs) and the run is a cart/full run; otherwise a note
%   explains the refusal. The RMSE comes from analysis/compare_model_data (no maths here).
%   This file holds no equations and no integration; it only plots results of oscar_simulate.
%   Functions called: source_label, unit_conv, compare_model_data (analysis/), ui_style, ui_section, fmt_qty (app/).
%   Reads app.res, app.held, app.data (Dataset contract, see OscarTwinApp.m header / plan section 0.3);
%   never modifies them.
%   A dataset without an input column (input_signal '') only overlays a free-release run (input 'none').
%   The solver name in the legends is read from res.solver.

C = ui_style();
modelLbl = '';
assumedLbl = '';
XDD = char(7821);      % x with diaeresis (acceleration)
AHAT = char(226);      % a with circumflex (virtual accelerometer reading)
SUBM = char(8344);     % subscript m
SUBA = char(8336);     % subscript a

try parentTab.BackgroundColor = C.page; catch, end
g = uigridlayout(parentTab, [5 1], 'RowHeight', {50, 56, 0, '1x', 48}, 'ColumnWidth', {'1x'}, ...
    'Padding', [14 10 14 10], 'RowSpacing', 8, 'BackgroundColor', C.page);

% ---- title + one hint line --------------------------------------------------------------
tg = uigridlayout(g, [2 1], 'RowHeight', {28, 18}, 'ColumnWidth', {'1x'}, 'Padding', [2 0 0 0], ...
    'RowSpacing', 0, 'BackgroundColor', C.page);
tg.Layout.Row = 1; tg.Layout.Column = 1;
h.title = ui_style('label', tg, '<b>Time response</b>');
h.title.FontSize = C.fontL; h.title.Layout.Row = 1;
h.hint = ui_style('hint', tg, '');
h.hint.WordWrap = 'off'; h.hint.Layout.Row = 2;

% ---- toolbar card: overlay data + held runs -----------------------------------------------
tp = uipanel(g);
ui_style('card', tp);
tp.Layout.Row = 2; tp.Layout.Column = 1;
top = uigridlayout(tp, [1 5], 'RowHeight', {'1x'}, 'ColumnWidth', {130, 300, 110, 150, '1x'}, ...
    'Padding', [14 10 14 10], 'ColumnSpacing', 10, 'BackgroundColor', C.card);
lbl = ui_style('label', top, 'Compare with data');
lbl.Layout.Column = 1;
lbl.Tooltip = 'Draw a loaded dataset on top of the cart position plot.';
h.dd = uidropdown(top, 'Items', {'None (model only)'}, 'ItemsData', 0, 'Value', 0, 'FontSize', C.fontM, 'Tooltip', ...
    ['Draw a loaded dataset (Lab Data tab) on the position plot. Only datasets recorded with the ' ...
     'same input as the current run are drawn.']);
h.dd.Layout.Column = 2;
h.heldCount = ui_style('hint', top, '0 held runs');
h.heldCount.WordWrap = 'off'; h.heldCount.Layout.Column = 3;
h.heldCount.Tooltip = 'Runs kept for comparison (dashed grey lines). Use Keep run on the Simulate tab to add one.';
h.clear = uibutton(top, 'push', 'Text', 'Clear held runs', 'ButtonPushedFcn', @(~, ~) app.clearHeld(), ...
    'Tooltip', 'Remove all held runs from the plots.');
ui_style('secondary', h.clear);
h.clear.Layout.Column = 4;

% ---- result banner (RMSE) and note banner; rows collapse when empty -------------------------
banner = uigridlayout(g, [2 1], 'RowHeight', {0, 0}, 'ColumnWidth', {'1x'}, 'Padding', 0, 'RowSpacing', 0, ...
    'BackgroundColor', C.page);
banner.Layout.Row = 3; banner.Layout.Column = 1;
h.readout = uilabel(banner, 'Text', '', 'WordWrap', 'on', 'FontColor', C.ink, 'FontSize', C.fontM, ...
    'BackgroundColor', C.accentSoft, 'Visible', 'off', 'Tooltip', ...
    'Residual = model x minus data x, over the time window shared by the run and the data.');
h.readout.Layout.Row = 1;
h.note = uilabel(banner, 'Text', '', 'WordWrap', 'on', 'FontColor', C.warn, 'FontSize', C.fontM, ...
    'BackgroundColor', C.warnSoft, 'Visible', 'off');
h.note.Layout.Row = 2;

% ---- plots card ---------------------------------------------------------------------------
pnl = uipanel(g);
ui_style('card', pnl);
pnl.Layout.Row = 4; pnl.Layout.Column = 1;
ag = uigridlayout(pnl, [3 1], 'RowHeight', {'2x', '1x', '1x'}, 'ColumnWidth', {'1x'}, ...
    'Padding', [10 10 14 6], 'RowSpacing', 6, 'BackgroundColor', C.card);
h.ax1 = uiaxes(ag); h.ax1.Layout.Row = 1;
h.ax2 = uiaxes(ag); h.ax2.Layout.Row = 2;
h.ax3 = uiaxes(ag); h.ax3.Layout.Row = 3;
ui_style('axes', h.ax1); ui_style('axes', h.ax2); ui_style('axes', h.ax3);

% ---- collapsed details ----------------------------------------------------------------------
sec = ui_section(g, 5, 'Details', false);
rowD = sec.addRow(110, {'1x'});
h.details = ui_style('label', rowD, '', 'WordWrap', 'on', 'VerticalAlignment', 'top');
h.details.FontSize = C.fontS; h.details.FontColor = C.muted;

h.dd.ValueChangedFcn = @(~, ~) redraw();

S = struct('mode', 'empty', 'rmse_mm', [], 'readout', '', 'note', '');
api = struct('update', @redraw, 'h', h, 'state', @getState);
redraw();

    % ------------------------------------------------------------------
    function redraw()
        syncDropdown();
        modelLbl = [source_label('MODEL') ' (' solverName() ')'];
        assumedLbl = [source_label('MODEL_ASSUMED') ' (' solverName() ')'];
        setRows({'2x', '1x', '1x'});
        h.ax2.Visible = 'on'; h.ax3.Visible = 'on';
        for a = [h.ax1 h.ax2 h.ax3]
            legend(a, 'off'); cla(a, 'reset'); ui_style('axes', a); hold(a, 'on');
        end
        nH = numel(app.held);
        h.heldCount.Text = sprintf('%d held run%s', nH, plural(nH));
        h.clear.Visible = onoff(nH > 0);
        if nH > 0, top.ColumnWidth{4} = 150; else, top.ColumnWidth{4} = 0; end
        h.readout.Text = ''; h.note.Text = ''; h.hint.Text = ''; h.details.Text = '';
        S = struct('mode', 'empty', 'rmse_mm', [], 'readout', '', 'note', '');
        r = app.res;
        if isempty(r)
            h.hint.Text = 'No run yet: press ▶ Run on the Simulate tab.';
            text(h.ax1, 0.5, 0.5, 'Press ▶ Run on the Simulate tab to see the response here.', 'Units', 'normalized', ...
                'HorizontalAlignment', 'center', 'Color', C.muted, 'FontSize', C.fontM);
            h.ax1.XLim = [0 1]; h.ax1.YLim = [0 1]; h.ax1.XTick = []; h.ax1.YTick = [];
            h.ax2.Visible = 'off'; h.ax3.Visible = 'off';
            setRows({'1x', 0, 0});
            layoutBanner();
            return
        end
        S.mode = r.subsystem;
        switch r.subsystem
            case {'cart', 'full'}, drawCart(r);
            case 'motor',          drawMotor(r);
            case 'accel_only',     drawAccel(r);
            case 'rc_only',        drawRC(r);
            otherwise
                text(h.ax1, 0.5, 0.5, ['Unknown subsystem ' r.subsystem], 'Units', 'normalized', ...
                    'HorizontalAlignment', 'center', 'Color', C.muted);
        end
        if ~isempty(S.readout), h.readout.Text = ['  ' S.readout]; end
        if ~isempty(S.note), h.note.Text = ['  ' S.note]; end
        h.details.Text = detailsText(r);
        layoutBanner();
    end

    % ---------------------------------------------------------- cart / full
    function drawCart(r)
        t = r.t;
        h.hint.Text = 'Solid blue = current run, dashed grey = held runs. Pick a dataset above to compare.';
        ax = h.ax1;
        plot(ax, t, unit_conv(r.x, 'm', 'mm'), '-', 'LineWidth', 1.8, 'Color', C.accent, 'Tag', 'model_x', ...
            'DisplayName', modelLbl);
        for k = 1:numel(app.held)
            hr = app.held(k).res;
            if ~isempty(hr.x) && ismember(hr.subsystem, {'cart', 'full'})
                shade = C.held .* (1 - 0.12 * mod(k - 1, 4));
                plot(ax, hr.t, unit_conv(hr.x, 'm', 'mm'), '--', 'LineWidth', 1.3, 'Color', shade, ...
                    'Tag', 'held_x', 'DisplayName', sprintf('Held %d: %s', k, app.held(k).desc));
            end
        end
        ds = pickedDataset();
        if ~isempty(ds)
            [ok, why] = datasetMatches(ds, r);
            if ok
                plot(ax, ds.t_s, unit_conv(ds.x_m, 'm', 'mm'), '.', 'MarkerSize', 7, 'Color', C.data, 'Tag', 'data_x', ...
                    'DisplayName', sprintf('Data: %s', ds.label));
                try
                    w = struct('window', [0 r.t(end)]);
                    cmp = compare_model_data(r, ds, w);
                    S.rmse_mm = cmp.rmse_mm;
                    S.readout = sprintf('Model vs data: RMSE %s, max |residual| %s, %d samples. %s (%s)', ...
                        fmt_qty(cmp.rmse_mm * 1e-3, 'm'), fmt_qty(cmp.maxabs_mm * 1e-3, 'm'), cmp.n, ...
                        ds.name, ds.io);
                    if ds.t_s(end) > r.t(end) + 1e-9
                        S.note = sprintf('Data run to %s but this run stops at %s, so the RMSE uses only the first %s. Increase Duration to compare more.', ...
                            fmt_qty(ds.t_s(end), 's'), fmt_qty(r.t(end), 's'), fmt_qty(r.t(end), 's'));
                    end
                catch ME
                    S.note = ['RMSE not computed: ' ME.message];
                end
            else
                S.note = why;
            end
        end
        ylabel(ax, 'x (mm)');
        leg(ax);

        % input panel, own units
        ax = h.ax2;
        if strcmp(r.input_name, 'none') || isempty(r.input)
            text(ax, 0.5, 0.5, 'Free release: no input signal', 'Units', 'normalized', ...
                'HorizontalAlignment', 'center', 'Color', C.muted, 'FontSize', C.fontM);
            ylabel(ax, 'input'); ax.XLim = [t(1) t(end)]; ax.YLim = [0 1]; ax.YTick = [];
        else
            [toDisp, un] = inputScale(r.input_name, getf(r.in, 'signal_units', ''));
            nm = inName(r.input_name);
            plot(ax, t, toDisp(r.input), '-', 'LineWidth', 1.6, 'Color', C.good, 'Tag', 'model_input', ...
                'DisplayName', sprintf('Input %s: %s', nm, modelLbl));
            if ~isempty(ds) && ~isempty(ds.input) && datasetMatches(ds, r)
                plot(ax, ds.t_s, toDisp(ds.input), '.', 'MarkerSize', 6, 'Color', C.data, 'Tag', 'data_input', ...
                    'DisplayName', sprintf('Input data: %s', ds.label));
            end
            ylabel(ax, sprintf('input %s (%s)', texName(r.input_name), un));
            leg(ax);
        end

        % acceleration panel
        ax = h.ax3;
        if ~isempty(r.xdd)
            plot(ax, t, r.xdd, '-', 'LineWidth', 1.5, 'Color', C.accent, 'Tag', 'model_xdd', ...
                'DisplayName', sprintf('True %s: %s', XDD, modelLbl));
        end
        if strcmp(r.subsystem, 'full')
            yyaxis(ax, 'left'); hold(ax, 'on');
            plot(ax, t, r.ahat, '-', 'LineWidth', 1.3, 'Color', C.cart, 'Tag', 'model_ahat', ...
                'DisplayName', sprintf('Virtual %s: %s', AHAT, modelLbl));
            ylabel(ax, 'acceleration (m/s^2)');
            yyaxis(ax, 'right'); hold(ax, 'on');
            plot(ax, t, r.vf, '-', 'LineWidth', 1.3, 'Color', [0.45 0.15 0.60], 'Tag', 'model_vf', ...
                'DisplayName', sprintf('RC output voltage, gain assumed: %s', assumedLbl));
            ylabel(ax, 'v_f (V), sensor gain assumed');
            ax.YAxis(2).Color = [0.45 0.15 0.60];
            yyaxis(ax, 'left'); ax.YAxis(1).Color = C.muted;
        else
            ylabel(ax, [XDD ' true (m/s^2)']);
        end
        xlabel(ax, 't (s)');
        leg(ax);
    end

    % ---------------------------------------------------------------- motor
    function drawMotor(r)
        setRows({'1x', '1x', '1x'});
        h.hint.Text = 'Motor module alone (first-order DC motor, angle = integral of speed). The cart is not driven here.';
        simpleLine(h.ax1, r.t, r.w, '\omega (rad/s)', 'model_w', C.accent);
        simpleLine(h.ax2, r.t, r.theta, '\theta (rad)', 'model_theta', C.accent);
        uu = getf(r.in, 'signal_units', '');
        if isempty(uu) || strcmp(uu, '-'), uu = 'command'; end
        simpleLine(h.ax3, r.t, r.input, sprintf('input u (%s)', uu), 'model_input', C.good);
        xlabel(h.ax3, 't (s)');
        noteData(r);
    end

    function drawAccel(r)
        setRows({'1x', '1x', '1x'});
        h.hint.Text = 'Accelerometer alone: input acceleration, sensor reading and sensing-mass motion.';
        simpleLine(h.ax1, r.t, r.xdd, ['input ' XDD ' (m/s^2)'], 'model_input', C.good);
        simpleLine(h.ax2, r.t, r.ahat, ['output ' AHAT ' (m/s^2)'], 'model_ahat', C.cart);
        simpleLine(h.ax3, r.t, unit_conv(r.z, 'm', 'mm'), 'z (mm)', 'model_z', C.accent);
        xlabel(h.ax3, 't (s)');
        noteData(r);
    end

    function drawRC(r)
        setRows({'1x', '1x', 0});
        h.hint.Text = 'RC filter alone: input voltage and filtered output voltage.';
        simpleLine(h.ax1, r.t, r.va, 'input v_a (V)', 'model_input', C.good);
        simpleLine(h.ax2, r.t, r.vf, 'output v_f (V)', 'model_vf', [0.45 0.15 0.60]);
        xlabel(h.ax2, 't (s)');
        h.ax3.Visible = 'off';
        noteData(r);
    end

    function simpleLine(ax, t, y, ylab, tag, col)
        plot(ax, t, y, '-', 'LineWidth', 1.8, 'Color', col, 'Tag', tag, 'DisplayName', modelLbl);
        ylabel(ax, ylab);
        leg(ax);
    end

    function noteData(r)
        if ~isempty(pickedDataset())
            S.note = strtrim(sprintf('%s Data overlay is only available for cart/full runs (this is a %s run).', S.note, r.subsystem));
        end
    end

    % -------------------------------------------------------------- layout helpers
    function layoutBanner()
        hasR = ~isempty(h.readout.Text);
        hasN = ~isempty(h.note.Text);
        h1 = 0; h2 = 0;
        if hasR, h1 = 30 + 18 * (numel(h.readout.Text) > 120); end
        if hasN, h2 = 30 + 18 * (numel(h.note.Text) > 120); end
        h.readout.Visible = onoff(hasR);
        h.note.Visible = onoff(hasN);
        banner.RowHeight = {h1, h2};
        g.RowHeight{3} = h1 + h2;
    end

    function setRows(spec)
        ag.RowHeight = spec;
    end

    function leg(ax)
        legend(ax, 'Location', 'northeast', 'Interpreter', 'none', 'FontSize', C.fontS, 'Box', 'off');
    end

    function s = onoff(tf)
        if tf, s = 'on'; else, s = 'off'; end
    end

    % -------------------------------------------------------------- helpers
    function [ok, why] = datasetMatches(ds, r)
        ok = false;
        sig = '';
        if isfield(ds, 'input_signal'), sig = ds.input_signal; end
        if isempty(sig) && isfield(ds, 'input') && isempty(ds.input), sig = 'none';   % dataset without input = free release
        end
        if ~isfield(ds, 'x_m') || isempty(ds.x_m)
            why = sprintf('Dataset "%s" has no displacement column, so there is nothing to overlay on x(t).', ds.name);
        elseif isempty(sig)
            why = sprintf('Dataset input is unknown, so it is not overlaid on a run driven by %s (rule 8).', inName(r.input_name));
        elseif ~strcmp(sig, r.input_name)
            why = sprintf('Dataset input %s does not match run input %s, so it is not overlaid (X/U, X/F and X/Y%s are different input-output pairs).', ...
                inName(sig), inName(r.input_name), SUBM);
        else
            ok = true; why = '';
        end
    end

    function ds = pickedDataset()
        ds = [];
        k = h.dd.Value;
        if isnumeric(k) && k >= 1 && k <= numel(app.data)
            ds = app.data{k};
        end
    end

    function syncDropdown()
        names = {'None (model only)'}; idx = 0;
        for k = 1:numel(app.data)
            names{end + 1} = sprintf('%d: %s', k, app.data{k}.name); %#ok<AGROW>
            idx(end + 1) = k; %#ok<AGROW>
        end
        cur = h.dd.Value;
        if ~ismember(cur, idx), cur = 0; end
        h.dd.Items = names; h.dd.ItemsData = idx; h.dd.Value = cur;
    end

    function [toDisp, un] = inputScale(sig, units)
        % display conversion of the input signal (ym is shown in mm, the others in their own units)
        if strcmp(sig, 'ym')
            toDisp = @(v) unit_conv(v, 'm', 'mm'); un = 'mm';
        else
            toDisp = @(v) v; un = units;
        end
    end

    function s = inName(sig)
        % plain-text (Unicode) name of an input signal for legends and messages
        switch sig
            case 'ym', s = ['y' SUBM];
            case 'va', s = ['v' SUBA];
            otherwise, s = sig;
        end
    end

    function s = texName(sig)
        % TeX name of an input signal for axis labels
        switch sig
            case 'ym', s = 'y_m';
            case 'va', s = 'v_a';
            otherwise, s = sig;
        end
    end

    function v = getf(s, name, def)
        v = def;
        if isstruct(s) && isfield(s, name) && ~isempty(s.(name)), v = s.(name); end
    end

    function txt = detailsText(r)
        % what was run and where its numbers come from (res.label = params.label)
        txt = sprintf(['Run: %s<br>Input: %s<br>Parameters: %s<br>Solver: %s<br>' ...
            'Data overlay rule: a dataset is drawn only when its input equals the run input ' ...
            '(X/U, X/F and X/Y%s are different pairs).'], ...
            char(string(getf(r.in, 'desc', 'n/a'))), inName(getf(r, 'input_name', 'n/a')), ...
            char(string(getf(r, 'label', 'n/a'))), solverName(), SUBM);
    end

    function s = getState()
        s = S;
    end

    function s = solverName()
        % solver name as reported by the simulation result itself
        s = 'solver';
        if ~isempty(app.res) && isfield(app.res, 'solver'), s = app.res.solver; end
    end

    function s = plural(n)
        if n == 1, s = ''; else, s = 's'; end
    end
end
