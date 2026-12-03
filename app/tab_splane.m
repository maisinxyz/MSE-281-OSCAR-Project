function api = tab_splane(app, parentTab)
%TAB_SPLANE  Tab 4 "s-Plane" plug-in of OscarTwinApp (plan S6.6, §11.1).
%   api = tab_splane(app, parentTab)
%
%   Builds the s-plane tab into parentTab and returns
%     api.update   no-argument function handle; the app calls it after every Run / Reset / preset change
%     api.dropdown, api.table, api.ax, api.note, api.title   handles (used by test_tab_splane)
%
%   Calls analysis/poles_zeros.m (pz.poles, zeros, wn, zeta, wd, note, subsystem, ioType) and source_label.
%   States / inputs: none. Nothing is integrated here: the pole-zero map comes from the transfer-function
%   polynomials inside poles_zeros, so this file contains no time integration and no physics.
%   Parameters: the last run's app.p when it belongs to the selected preset, otherwise the controls
%   (app.buildParams), otherwise oscar_params(preset). So the tab never errors on an empty app.res.
%
%   Inputs:
%     app        OscarTwinApp handle. Read only: app.p, app.res, app.presetName, app.UI.preset,
%                app.buildParams() (params from the controls when no run matches the preset).
%     parentTab  uitab created by the app.
%   Outputs: api struct as above.
%
%   Controls and plots:
%     - subsystem dropdown: the seven poles_zeros subsystems with readable names
%     - uiaxes: poles (x) and zeros (o) in rad/s, Re(s) horizontal, Im(s) vertical, zero lines
%     - guide lines for the selected pole (largest damped frequency, else largest wn among the real
%       poles): rays at constant zeta through the origin, and a circle of constant wn through the pole.
%       These are plotting geometry only: angle = acos(zeta), radius = wn.
%     - uitable: one row per pole (s, wn, zeta, wd) and one row per zero (Case C zero at -kc/cm)
%     - note: poles_zeros' note text (limits, zeros, integrator). Title: source label and preset name.
%   Source label: source_label('MODEL') for the cart subsystems, source_label('MODEL_ASSUMED') for motor,
%   accelerometer and RC (ASSUMED / ILLUSTRATIVE parameters), plus the preset's own label (TA SIMULATION /
%   ILLUSTRATIVE / REAL OSCAR 7) as "parameters:" so TA or Appendix A numbers are never shown unlabelled.

keys = {'free', 'engaged', 'caseC', 'caseA', 'motor', 'accel', 'rc'};
names = {'Disengaged cart, X/F (free)', ...
    'Engaged cart, required model X/Ym', ...
    'Engaged cart, Case C cable damping [EXT], X/Ym', ...
    'Case A direct force, X/F', ...
    'DC motor, Theta/U', ...
    'Virtual accelerometer, Ahat/Xdd', ...
    'RC low-pass filter, Vf/Va'};

% ------------------------------------------------------------------ layout
g = uigridlayout(parentTab, [1 2], 'ColumnWidth', {370, '1x'}, 'Padding', 6);
left = uigridlayout(g, [5 1], 'RowHeight', {22, 28, 110, '1x', 44}, 'Padding', 4, 'RowSpacing', 6);
left.Layout.Row = 1; left.Layout.Column = 1;

lbl = uilabel(left, 'Text', 'Subsystem', 'FontWeight', 'bold');
lbl.Layout.Row = 1;
dd = uidropdown(left, 'Items', names, 'ItemsData', keys, 'Value', 'engaged', ...
    'Tooltip', 'Pole-zero map of one subsystem (analysis/poles_zeros.m)');
dd.Layout.Row = 2;

note = uilabel(left, 'Text', '', 'WordWrap', 'on', 'FontSize', 11, 'VerticalAlignment', 'top');
note.Layout.Row = 3;

tbl = uitable(left, 'ColumnName', {'Type', 's (rad/s)', 'wn (rad/s)', 'zeta (-)', 'wd (rad/s)'}, ...
    'RowName', {}, 'Data', cell(0, 5));
tbl.Layout.Row = 4;

sourceNote = uilabel(left, 'Text', ['Values: ' source_label('MODEL') ' (analysis/poles_zeros.m).'], ...
    'WordWrap', 'on', 'FontAngle', 'italic', 'FontSize', 10);
sourceNote.Layout.Row = 5;

ax = uiaxes(g);
ax.Layout.Row = 1; ax.Layout.Column = 2;
ax.Toolbar.Visible = 'off';
disableDefaultInteractivity(ax);

api = struct('update', @update, 'dropdown', dd, 'table', tbl, 'ax', ax, 'note', note, 'source', sourceNote);

% refresh when the preset changes (the app's own preset callback runs first, then this one)
oldPresetFcn = app.UI.preset.ValueChangedFcn;
app.UI.preset.ValueChangedFcn = @(s, e) presetChanged(oldPresetFcn, s, e, @update);
dd.ValueChangedFcn = @(~, ~) update();

update();

% ================================================================== nested functions
    function update()
        % Recompute the pole-zero map for the selected subsystem and redraw everything.
        key = dd.Value;
        try
            p = currentParams();
            pz = poles_zeros(p, key);
            note.Text = pz.note;
            sourceNote.Text = ['Values: ' srcLabel(key) '; parameters: ' p.label ' (preset ' p.name ').'];
            showTable(pz);
            drawPlot(pz, p);
        catch ME
            note.Text = ['Could not compute the s-plane: ' ME.message];
            tbl.Data = cell(0, 5);
            cla(ax);
        end
    end

    function p = currentParams()
        % Last run's params when they belong to the current preset; otherwise the controls' params.
        if isstruct(app.p) && ~isempty(app.res) && isfield(app.p, 'name') && ...
                strcmp(app.p.name, app.UI.preset.Value)
            p = app.p;
        else
            try
                p = app.buildParams();
            catch
                % the controls are not initialised yet (the app builds its tabs before loading the first preset)
                p = oscar_params(app.UI.preset.Value);
            end
        end
    end

    function showTable(pz)
        rows = {};
        for i = 1:numel(pz.poles)
            s = pz.poles(i);
            if pz.wn(i) == 0 && imag(s) == 0 && real(s) == 0
                kind = 'pole (integrator)';
            else
                kind = 'pole';
            end
            rows(end + 1, :) = {kind, fmtS(s), fmtNum(pz.wn(i)), fmtNum(pz.zeta(i)), fmtNum(pz.wd(i))}; %#ok<AGROW>
        end
        for i = 1:numel(pz.zeros)
            rows(end + 1, :) = {'zero', fmtS(pz.zeros(i)), '-', '-', '-'}; %#ok<AGROW>
        end
        if isempty(rows), rows = cell(0, 5); end
        tbl.Data = rows;
    end

    function drawPlot(pz, p)
        cla(ax); hold(ax, 'on'); grid(ax, 'on');
        poles = pz.poles(:); zs = pz.zeros(:);
        R = max([1; abs(poles); abs(zs)]) * 1.2;

        % guide lines for the selected pole
        sel = selectPole(pz);
        if ~isempty(sel)
            z = pz.zeta(sel); wn = pz.wn(sel);
            th = linspace(0, 2*pi, 361);
            plot(ax, wn*cos(th), wn*sin(th), '--', 'Color', [0.55 0.55 0.55], 'LineWidth', 0.8, ...
                'HandleVisibility', 'off');
            text(ax, -wn, 0, sprintf(' \\omega_n = %.4g', wn), 'Color', [0.4 0.4 0.4], 'FontSize', 9, ...
                'VerticalAlignment', 'bottom', 'HorizontalAlignment', 'left');
            u = [-z, sqrt(max(0, 1 - z^2))];                       % geometry: ray at angle acos(zeta)
            for sgn = [1 -1]
                d = R * [u(1), sgn*u(2)];
                plot(ax, [0 d(1)], [0 d(2)], ':', 'Color', [0.25 0.45 0.75], 'LineWidth', 1, ...
                    'HandleVisibility', 'off');
            end
            text(ax, R*u(1)*0.9, R*u(2)*0.9, sprintf(' \\zeta = %.4g', z), 'Color', [0.25 0.45 0.75], ...
                'FontSize', 9, 'VerticalAlignment', 'bottom');
        end

        hP = plot(ax, real(poles), imag(poles), 'x', 'Color', [0.10 0.25 0.60], 'MarkerSize', 10, ...
            'LineWidth', 2, 'Tag', 'poles', 'DisplayName', 'poles (x)');
        hZ = [];
        if ~isempty(zs)
            hZ = plot(ax, real(zs), imag(zs), 'o', 'Color', [0.80 0.35 0.10], 'MarkerSize', 9, ...
                'LineWidth', 1.6, 'Tag', 'zeros', 'DisplayName', 'zeros (o)');
        end
        xline(ax, 0, 'k-', 'HandleVisibility', 'off');
        yline(ax, 0, 'k-', 'HandleVisibility', 'off');
        xlim(ax, [-R, 0.2*R]); ylim(ax, [-R, R]);
        xlabel(ax, 'Re(s) (rad/s)'); ylabel(ax, 'Im(s) (rad/s)');
        if isempty(hZ), lg = legend(ax, hP, 'Location', 'southwest'); else, lg = legend(ax, [hP hZ], 'Location', 'southwest'); end
        lg.FontSize = 9;
        ttl = {sprintf('s-plane, %s: %s', pz.subsystem, pz.ioType), ...
            sprintf('Source: %s.  Parameters: %s.  Preset: %s', srcLabel(pz.subsystem), p.label, p.name)};
        title(ax, ttl, 'FontSize', 10, 'Interpreter', 'none');
        daspect(ax, [1 1 1]);                       % circles and rays drawn at their true angles
        xlim(ax, [-R, 0.2*R]); ylim(ax, [-R, R]);
        hold(ax, 'off');
    end
end

% ================================================================== local functions
function presetChanged(oldFcn, s, e, updateFcn)
% Run the app's own preset callback first (it loads the controls), then refresh this tab.
if isa(oldFcn, 'function_handle'), oldFcn(s, e); end
updateFcn();
end

function s = srcLabel(key)
% Motor, accelerometer and RC parameters are ASSUMED / ILLUSTRATIVE (D8): say so. Cart subsystems: MODEL.
if any(strcmp(key, {'motor', 'accel', 'rc'}))
    s = source_label('MODEL_ASSUMED');
else
    s = source_label('MODEL');
end
end

function idx = selectPole(pz)
% The pole the guide lines refer to: the one with the largest damped frequency; if all poles are
% real, the one with the largest wn. Poles with an undefined zeta (integrator) are never selected.
idx = [];
cand = find(pz.wn > 0 & ~isnan(pz.zeta));
if isempty(cand), return; end
[~, k] = max(pz.wd(cand));
if pz.wd(cand(k)) == 0
    [~, k] = max(pz.wn(cand));
end
idx = cand(k);
end

function s = fmtS(z)
% Complex number as text, 4 significant digits: '-1 + 8.888j', '-33.33', '0'.
if imag(z) == 0
    s = sprintf('%.4g', real(z));
else
    sg = '+'; if imag(z) < 0, sg = '-'; end
    s = sprintf('%.4g %s %.4gj', real(z), sg, abs(imag(z)));
end
end

function s = fmtNum(x)
% Real number as text; NaN (undefined, e.g. zeta of the integrator) is shown as a dash.
if isnan(x), s = '-'; else, s = sprintf('%.4g', x); end
end
