function api = tab_time(app, parentTab)
%TAB_TIME  Tab 2 "Time Response" of OscarTwinApp (plan S6.4, section 11.1).
%   api = tab_time(app, parentTab)   builds the tab into the given uitab.
%   api.update()   redraws from app.res / app.held / app.data (called after every Run, Reset,
%                  hold, clear-held and data change). Never errors on an empty state.
%   api.h          handles (ax1, ax2, ax3, dd, readout, note, ...) for tests.
%   api.state()    struct: mode, rmse_mm, readout text, note text of the last redraw.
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
%   Functions called: source_label, unit_conv, compare_model_data (all in analysis/). Reads app.res, app.held,
%   app.data (Dataset contract, see OscarTwinApp.m header / plan section 0.3); never modifies them.
%   A dataset without an input column (input_signal '') only overlays a free-release run (input 'none').
%   The solver name in the legends is read from res.solver.

modelLbl = '';
assumedLbl = '';

g = uigridlayout(parentTab, [4 1], 'RowHeight', {30, 22, 22, '1x'}, 'Padding', [8 6 8 6], 'RowSpacing', 4);
top = uigridlayout(g, [1 5], 'ColumnWidth', {90, 300, 110, 150, '1x'}, 'Padding', 0, 'ColumnSpacing', 8);
uilabel(top, 'Text', 'Overlay data:', 'HorizontalAlignment', 'right');
h.dd = uidropdown(top, 'Items', {'none'}, 'ItemsData', 0, 'Value', 0, 'Tooltip', ...
    'Pick a loaded dataset (Experimental Data tab) to overlay on x(t). Only datasets with the same input as the run are accepted.');
h.clear = uibutton(top, 'Text', 'Clear held', 'ButtonPushedFcn', @(~, ~) app.clearHeld());
h.heldCount = uilabel(top, 'Text', '0 held runs');
h.hint = uilabel(top, 'Text', '', 'FontAngle', 'italic');
h.readout = uilabel(g, 'Text', '', 'FontWeight', 'bold');
h.note = uilabel(g, 'Text', '', 'FontColor', [0.70 0.25 0.05]);
ag = uigridlayout(g, [3 1], 'Padding', 0, 'RowSpacing', 6);
h.ax1 = uiaxes(ag); h.ax2 = uiaxes(ag); h.ax3 = uiaxes(ag);
h.dd.ValueChangedFcn = @(~, ~) redraw();

S = struct('mode', 'empty', 'rmse_mm', [], 'readout', '', 'note', '');
api = struct('update', @redraw, 'h', h, 'state', @getState);
redraw();

    % ------------------------------------------------------------------
    function redraw()
        syncDropdown();
        modelLbl = [source_label('MODEL') ' (' solverName() ')'];
        assumedLbl = [source_label('MODEL_ASSUMED') ' (' solverName() ')'];
        axs = [h.ax1 h.ax2 h.ax3];
        for a = axs
            legend(a, 'off'); cla(a, 'reset'); a.Box = 'on'; grid(a, 'on'); hold(a, 'on');
            a.FontSize = 11;
        end
        h.heldCount.Text = sprintf('%d held run%s', numel(app.held), plural(numel(app.held)));
        h.readout.Text = ''; h.note.Text = ''; h.hint.Text = '';
        S = struct('mode', 'empty', 'rmse_mm', [], 'readout', '', 'note', '');
        r = app.res;
        if isempty(r)
            h.hint.Text = 'No run yet: press Run on the Digital Twin tab.';
            for a = axs
                text(a, 0.5, 0.5, 'No run yet', 'Units', 'normalized', 'HorizontalAlignment', 'center', ...
                    'Color', [0.5 0.5 0.5], 'FontAngle', 'italic');
                a.XLim = [0 1]; a.YLim = [0 1];
                xlabel(a, 't [s]'); ylabel(a, '-');
            end
            title(h.ax1, 'Time response: run a simulation');
            return
        end
        S.mode = r.subsystem;
        switch r.subsystem
            case {'cart', 'full'}, drawCart(r);
            case 'motor',          drawMotor(r);
            case 'accel_only',     drawAccel(r);
            case 'rc_only',        drawRC(r);
            otherwise
                text(h.ax1, 0.5, 0.5, ['Unknown subsystem ' r.subsystem], 'Units', 'normalized');
        end
        h.readout.Text = S.readout; h.note.Text = S.note;
    end

    % ---------------------------------------------------------- cart / full
    function drawCart(r)
        t = r.t;
        ax = h.ax1;
        plot(ax, t, unit_conv(r.x, 'm', 'mm'), '-', 'LineWidth', 1.6, 'Color', [0.00 0.35 0.65], 'Tag', 'model_x', ...
            'DisplayName', sprintf('x: %s, parameters: %s', modelLbl, paramLabel(r)));
        cols = lines(8);
        for k = 1:numel(app.held)
            hr = app.held(k).res;
            if ~isempty(hr.x) && ismember(hr.subsystem, {'cart', 'full'})
                plot(ax, hr.t, unit_conv(hr.x, 'm', 'mm'), '--', 'LineWidth', 1.2, 'Color', cols(mod(k, 7) + 2, :), ...
                    'Tag', 'held_x', 'DisplayName', sprintf('held %d: %s [%s]', k, app.held(k).desc, modelLbl));
            end
        end
        ds = pickedDataset();
        if ~isempty(ds)
            [ok, why] = datasetMatches(ds, r);
            if ok
                plot(ax, ds.t_s, unit_conv(ds.x_m, 'm', 'mm'), '.', 'MarkerSize', 5, 'Color', [0.85 0.33 0.10], 'Tag', 'data_x', ...
                    'DisplayName', sprintf('x data: %s', ds.label));
                try
                    w = struct('window', [0 r.t(end)]);
                    cmp = compare_model_data(r, ds, w);
                    S.rmse_mm = cmp.rmse_mm;
                    S.readout = sprintf('Model vs data (%s; %s; %d samples): RMSE = %.4g mm, max |residual| = %.4g mm  [x model - x data; %s]', ...
                        ds.name, ds.label, cmp.n, cmp.rmse_mm, cmp.maxabs_mm, ds.io);
                    if ds.t_s(end) > r.t(end) + 1e-9
                        S.note = sprintf('Data extend to %.4g s but the run is %.4g s: RMSE uses only the first %.4g s (increase Duration to compare more).', ds.t_s(end), r.t(end), r.t(end));
                    end
                catch ME
                    S.note = ['RMSE not computed: ' ME.message];
                end
            else
                S.note = why;
            end
        end
        title(ax, ['Cart displacement x(t)  -  run: ' r.in.desc], 'FontSize', 11);
        xlabel(ax, 't [s]'); ylabel(ax, 'x [mm]');
        legend(ax, 'Location', 'best', 'Interpreter', 'none', 'FontSize', 9);

        % input panel, own units
        ax = h.ax2;
        if strcmp(r.input_name, 'none') || isempty(r.input)
            text(ax, 0.5, 0.5, 'Free release: no input signal', 'Units', 'normalized', ...
                'HorizontalAlignment', 'center', 'Color', [0.5 0.5 0.5], 'FontAngle', 'italic');
            ylabel(ax, '-'); ax.XLim = [t(1) t(end)]; ax.YLim = [0 1];
        else
            [toDisp, un] = inputScale(r.input_name, r.in.signal_units);
            plot(ax, t, toDisp(r.input), '-', 'LineWidth', 1.4, 'Color', [0.10 0.50 0.25], 'Tag', 'model_input', ...
                'DisplayName', sprintf('input %s: %s', r.input_name, modelLbl));
            if ~isempty(ds) && ~isempty(ds.input) && datasetMatches(ds, r)
                plot(ax, ds.t_s, toDisp(ds.input), '.', 'MarkerSize', 4, 'Color', [0.85 0.33 0.10], 'Tag', 'data_input', ...
                    'DisplayName', sprintf('input data: %s', ds.label));
            end
            ylabel(ax, sprintf('%s input [%s]', r.input_name, un));
            legend(ax, 'Location', 'best', 'Interpreter', 'none', 'FontSize', 9);
        end
        xlabel(ax, 't [s]'); title(ax, 'Input signal (its own units)', 'FontSize', 11);

        % acceleration panel
        ax = h.ax3;
        if ~isempty(r.xdd)
            plot(ax, t, r.xdd, '-', 'LineWidth', 1.3, 'Color', [0.00 0.35 0.65], 'Tag', 'model_xdd', ...
                'DisplayName', sprintf('true xdd: %s', modelLbl));
        end
        if strcmp(r.subsystem, 'full')
            yyaxis(ax, 'left'); hold(ax, 'on');
            plot(ax, t, r.ahat, '-', 'LineWidth', 1.1, 'Color', [0.80 0.40 0.00], 'Tag', 'model_ahat', ...
                'DisplayName', sprintf('virtual ahat: %s', modelLbl));
            ylabel(ax, 'acceleration [m/s^2]');
            yyaxis(ax, 'right'); hold(ax, 'on');
            plot(ax, t, r.vf, '-', 'LineWidth', 1.1, 'Color', [0.45 0.15 0.60], 'Tag', 'model_vf', ...
                'DisplayName', sprintf('vf [V], sens.g ASSUMED: %s', assumedLbl));
            ylabel(ax, 'vf, after RC [V] (sens.g ASSUMED)');
            ax.YAxis(2).Color = [0.45 0.15 0.60];
            yyaxis(ax, 'left'); ax.YAxis(1).Color = [0.15 0.15 0.15];
            title(ax, 'Acceleration: true, virtual accelerometer, RC-filtered', 'FontSize', 11);
        else
            ylabel(ax, 'true xdd [m/s^2]');
            title(ax, 'Cart acceleration (true)', 'FontSize', 11);
        end
        xlabel(ax, 't [s]');
        legend(ax, 'Location', 'best', 'Interpreter', 'none', 'FontSize', 9);
    end

    % ---------------------------------------------------------------- motor
    function drawMotor(r)
        simpleLine(h.ax1, r.t, r.w, 'omega [rad/s]', 'Motor speed omega(t)', 'model_w', [0.00 0.35 0.65]);
        simpleLine(h.ax2, r.t, r.theta, 'theta [rad]', 'Motor angle theta(t)', 'model_theta', [0.00 0.35 0.65]);
        simpleLine(h.ax3, r.t, r.input, sprintf('u input [%s]', r.in.signal_units), 'Motor command u(t)', 'model_input', [0.10 0.50 0.25]);
        S.note = 'Motor module only (first-order DC motor model, theta_dot = omega); the cart is not driven here.';
        noteData(r);
    end

    function drawAccel(r)
        simpleLine(h.ax1, r.t, r.xdd, 'input xdd [m/s^2]', 'Block input: prescribed acceleration', 'model_input', [0.10 0.50 0.25]);
        simpleLine(h.ax2, r.t, r.ahat, 'ahat output [m/s^2]', 'Block output: virtual accelerometer reading', 'model_ahat', [0.80 0.40 0.00]);
        simpleLine(h.ax3, r.t, unit_conv(r.z, 'm', 'mm'), 'z [mm]', 'Sensing mass relative motion z', 'model_z', [0.00 0.35 0.65]);
        noteData(r);
    end

    function drawRC(r)
        simpleLine(h.ax1, r.t, r.va, 'input va [V]', 'Block input: voltage into the RC filter', 'model_input', [0.10 0.50 0.25]);
        simpleLine(h.ax2, r.t, r.vf, 'output vf [V]', 'Block output: RC-filtered voltage', 'model_vf', [0.45 0.15 0.60]);
        text(h.ax3, 0.5, 0.5, 'RC filter alone: input and output shown above', 'Units', 'normalized', ...
            'HorizontalAlignment', 'center', 'Color', [0.5 0.5 0.5], 'FontAngle', 'italic');
        h.ax3.XLim = [0 1]; h.ax3.YLim = [0 1]; xlabel(h.ax3, '-'); ylabel(h.ax3, '-');
        noteData(r);
    end

    function simpleLine(ax, t, y, ylab, ttl, tag, col)
        plot(ax, t, y, '-', 'LineWidth', 1.5, 'Color', col, 'Tag', tag, 'DisplayName', modelLbl);
        xlabel(ax, 't [s]'); ylabel(ax, ylab); title(ax, ttl, 'FontSize', 11);
        legend(ax, 'Location', 'best', 'Interpreter', 'none', 'FontSize', 9);
    end

    function noteData(r)
        if ~isempty(pickedDataset())
            S.note = strtrim(sprintf('%s Data overlay is only available for cart/full runs (this is a %s run).', S.note, r.subsystem));
        end
    end

    % -------------------------------------------------------------- helpers
    function [ok, why] = datasetMatches(ds, r)
        ok = false;
        sig = '';
        if isfield(ds, 'input_signal'), sig = ds.input_signal; end
        if isempty(sig) && isfield(ds, 'input') && isempty(ds.input), sig = 'none';   % dataset without input = free release
        end
        if ~isfield(ds, 'x_m') || isempty(ds.x_m)
            why = sprintf('Dataset "%s" has no displacement column x, so there is nothing to overlay on x(t).', ds.name);
        elseif isempty(sig)
            why = sprintf('Dataset input unknown (no input_signal) vs run input %s: not overlaid (rule 8).', r.input_name);
        elseif ~strcmp(sig, r.input_name)
            why = sprintf('Dataset input %s does not match run input %s: not overlaid (X/U, X/F and X/Ym are different pairs).', ...
                sig, r.input_name);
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
        names = {'none'}; idx = 0;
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

    function s = paramLabel(r)
        % where the parameter values behind the run come from (res.label = params.label)
        s = 'n/a';
        if isfield(r, 'label') && ~isempty(r.label), s = r.label; end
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
