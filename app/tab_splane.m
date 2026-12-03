function api = tab_splane(app, parentTab)
%TAB_SPLANE  Tab 4 "s-Plane" plug-in of OscarTwinApp (plan S6.6, §11.1).
%   api = tab_splane(app, parentTab)
%
%   Builds the s-plane tab into parentTab and returns
%     api.update   no-argument function handle; the app calls it after every Run / Reset / preset change
%     api.dropdown, api.table, api.ax, api.note, api.source   handles (used by test_tab_splane)
%     api.title    handle of the plot card's title label
%
%   Calls analysis/poles_zeros.m (pz.poles, zeros, wn, zeta, wd, note, subsystem, ioType) and source_label.
%   States / inputs: none. Nothing is integrated here: the pole-zero map comes from the transfer-function
%   polynomials inside poles_zeros, so this file contains no time integration and no physics.
%   Parameters: the last run's app.p when it belongs to the selected preset, otherwise the controls
%   (app.buildParams), otherwise oscar_params(preset). So the tab never errors on an empty app.res.
%
%   Inputs:
%     app        OscarTwinApp handle. Read only: app.p, app.res, app.UI.preset (Value = preset key),
%                app.buildParams() (params from the controls when no run matches the preset).
%     parentTab  uitab created by the app.
%   Outputs: api struct as above.
%
%   Layout: left card = the plot (poles x, zeros o, shaded left half-plane, equal axes);
%   right column = subsystem selector card, pole/zero table card, collapsed "Details" card
%   (api.note = poles_zeros' note text, api.source = source / parameter label text).
%
%   Plot guides for the selected pole (largest damped frequency, else largest wn among the real poles):
%   a ray at constant zeta through the origin and a circle of constant wn. Plotting geometry only:
%   angle = acos(zeta), radius = wn.
%   Table: one row per pole (Re, Im, wn, zeta, wd) and per zero (Case C zero at -kc/cm). Units: rad/s
%   (1/s for Re and Im), zeta dimensionless. Fixed decimals, never e-notation.
%   Source label: source_label('MODEL') for the cart subsystems, source_label('MODEL_ASSUMED') for motor,
%   accelerometer and RC (ASSUMED / ILLUSTRATIVE parameters), plus the preset's own label (TA SIMULATION /
%   ILLUSTRATIVE / REAL OSCAR 7) as "Parameters:" so TA or Appendix A numbers are never shown unlabelled.

S = ui_style();

keys = {'free', 'engaged', 'caseC', 'caseA', 'motor', 'accel', 'rc'};
names = {'Disengaged cart · X/F (free)', ...
    'Engaged cart · X/Yₘ (required model)', ...
    'Engaged cart, cable damping · X/Yₘ (Case C, extension)', ...
    'Direct force · X/F (Case A)', ...
    'DC motor · Θ/U', ...
    'Accelerometer · â/ẍ', ...
    'RC low-pass filter · Vout/Vin'};

% ------------------------------------------------------------------ layout
parentTab.BackgroundColor = S.page;
g = uigridlayout(parentTab, [1 2], 'ColumnWidth', {'1x', 380}, 'RowHeight', {'1x'}, 'Padding', 12, ...
    'ColumnSpacing', 12, 'BackgroundColor', S.page);

% --- left: plot card
plotCard = uipanel(g);
ui_style('card', plotCard);
plotCard.Layout.Row = 1; plotCard.Layout.Column = 1;
pg = uigridlayout(plotCard, [3 1], 'RowHeight', {24, 32, '1x'}, 'ColumnWidth', {'1x'}, ...
    'Padding', [16 12 16 12], 'RowSpacing', 4, 'BackgroundColor', S.card);
titleLbl = ui_style('label', pg, '<b>s-plane</b>');
titleLbl.Layout.Row = 1;
titleLbl.FontSize = S.fontL;
hintLbl = ui_style('hint', pg, 'Poles (×) and zeros (○) of the selected subsystem; left half-plane = stable');
hintLbl.Layout.Row = 2;
ax = uiaxes(pg);
ax.Layout.Row = 3;
ui_style('axes', ax);
disableDefaultInteractivity(ax);

% --- right column
right = uigridlayout(g, [3 1], 'RowHeight', {88, '1x', 44}, 'ColumnWidth', {'1x'}, 'Padding', 0, ...
    'RowSpacing', 12, 'BackgroundColor', S.page);
right.Layout.Row = 1; right.Layout.Column = 2;

ctrlCard = uipanel(right);
ui_style('card', ctrlCard);
ctrlCard.Layout.Row = 1;
cg = uigridlayout(ctrlCard, [2 1], 'RowHeight', {20, 30}, 'ColumnWidth', {'1x'}, ...
    'Padding', [14 10 14 10], 'RowSpacing', 4, 'BackgroundColor', S.card);
subLbl = ui_style('label', cg, '<b>Subsystem</b>');
subLbl.Layout.Row = 1;
dd = uidropdown(cg, 'Items', names, 'ItemsData', keys, 'Value', 'engaged', 'FontSize', S.fontM, ...
    'BackgroundColor', S.card, 'FontColor', S.ink, ...
    'Tooltip', 'Pole-zero map of one subsystem (analysis/poles_zeros.m)');
dd.Layout.Row = 2;

tblCard = uipanel(right);
ui_style('card', tblCard);
tblCard.Layout.Row = 2;
tg = uigridlayout(tblCard, [2 1], 'RowHeight', {22, '1x'}, 'ColumnWidth', {'1x'}, ...
    'Padding', [14 10 14 12], 'RowSpacing', 6, 'BackgroundColor', S.card);
tblLbl = ui_style('label', tg, '<b>Poles and zeros</b>');
tblLbl.Layout.Row = 1;
tbl = uitable(tg, 'ColumnName', {'Type', 'Re', 'Im', 'ωₙ', 'ζ', 'ωd'}, 'RowName', {}, ...
    'Data', cell(0, 6), 'ColumnWidth', 'auto', 'FontSize', S.fontS, ...
    'Tooltip', 'Re, Im, ωₙ and ωd in rad/s (1/s); ζ is dimensionless');
tbl.Layout.Row = 2;

sec = ui_section(right, 3, 'Details', false);
noteRow = sec.addRow(150);
note = uilabel(noteRow, 'Text', '', 'WordWrap', 'on', 'FontSize', S.fontS, 'FontColor', S.ink, ...
    'VerticalAlignment', 'top');
sourceRow = sec.addRow(64);
sourceNote = uilabel(sourceRow, 'Text', ['Values: ' source_label('MODEL') ' (analysis/poles_zeros.m).'], ...
    'WordWrap', 'on', 'FontAngle', 'italic', 'FontSize', S.fontS, 'FontColor', S.muted, ...
    'VerticalAlignment', 'top');

api = struct('update', @update, 'dropdown', dd, 'table', tbl, 'ax', ax, 'note', note, ...
    'source', sourceNote, 'title', titleLbl);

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
            sourceNote.Text = ['Values: ' srcLabel(key) '; parameters: ' p.label ' (cart setup: ' presetWords(p.name) ').'];
            showTable(pz);
            drawPlot(pz, p);
        catch ME
            note.Text = ['Could not compute the s-plane: ' ME.message];
            tbl.Data = cell(0, 6);
            cla(ax);
        end
    end

    function w = presetWords(name)
        % Readable cart-setup name with its preset key, e.g. 'TA cart · Case C (cable damping) (ta_caseC)'.
        w = name;
        k = find(strcmp(app.Presets, name), 1);
        if ~isempty(k), w = sprintf('%s (%s)', app.PresetNames{k}, name); end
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
                kind = 'integrator';
            else
                kind = 'pole';
            end
            rows(end + 1, :) = {kind, fmtFixed(real(s), 3), fmtFixed(imag(s), 3), ...
                fmtFixed(pz.wn(i), 3), fmtFixed(pz.zeta(i), 4), fmtFixed(pz.wd(i), 3)}; %#ok<AGROW>
        end
        for i = 1:numel(pz.zeros)
            rows(end + 1, :) = {'zero', fmtFixed(real(pz.zeros(i)), 3), fmtFixed(imag(pz.zeros(i)), 3), ...
                '-', '-', '-'}; %#ok<AGROW>
        end
        if isempty(rows), rows = cell(0, 6); end
        tbl.Data = rows;
    end

    function drawPlot(pz, p)
        cla(ax); hold(ax, 'on'); grid(ax, 'on');
        poles = pz.poles(:); zs = pz.zeros(:);
        R = max([1; abs(poles); abs(zs)]) * 1.2;

        % shaded left half-plane (stable region) and the imaginary axis
        patch(ax, [-3*R -3*R 0 0], [-3*R 3*R 3*R -3*R], S.accentSoft, 'EdgeColor', 'none', ...
            'FaceAlpha', 0.6, 'HandleVisibility', 'off', 'Tag', 'lhp');
        text(ax, -0.96*R, 0.93*R, 'stable: Re(s) < 0', 'Color', S.muted, 'FontSize', S.fontS, ...
            'VerticalAlignment', 'top', 'HandleVisibility', 'off');

        % guide lines for the selected pole
        sel = selectPole(pz);
        if ~isempty(sel)
            z = pz.zeta(sel); wn = pz.wn(sel);
            th = linspace(0, 2*pi, 361);
            plot(ax, wn*cos(th), wn*sin(th), '--', 'Color', S.held, 'LineWidth', 1, ...
                'HandleVisibility', 'off');
            text(ax, -wn, 0, sprintf(' \\omega_n = %.3f', wn), 'Color', S.muted, 'FontSize', S.fontS, ...
                'VerticalAlignment', 'bottom', 'HorizontalAlignment', 'left', 'HandleVisibility', 'off');
            u = [-z, sqrt(max(0, 1 - z^2))];                       % geometry: ray at angle acos(zeta)
            for sgn = [1 -1]
                d = R * [u(1), sgn*u(2)];
                plot(ax, [0 d(1)], [0 d(2)], ':', 'Color', S.held, 'LineWidth', 1.2, ...
                    'HandleVisibility', 'off');
            end
            text(ax, R*u(1)*0.9, R*u(2)*0.9, sprintf(' \\zeta = %.4f', z), 'Color', S.muted, ...
                'FontSize', S.fontS, 'VerticalAlignment', 'bottom', 'HandleVisibility', 'off');
        end

        xline(ax, 0, 'Color', S.steel, 'LineWidth', 1.2, 'HandleVisibility', 'off');
        yline(ax, 0, 'Color', S.ground, 'LineWidth', 1, 'HandleVisibility', 'off');
        hP = plot(ax, real(poles), imag(poles), 'x', 'Color', S.accent, 'MarkerSize', 12, ...
            'LineWidth', 2, 'Tag', 'poles', 'DisplayName', 'poles');
        hZ = [];
        if ~isempty(zs)
            hZ = plot(ax, real(zs), imag(zs), 'o', 'Color', S.data, 'MarkerSize', 10, ...
                'LineWidth', 1.8, 'Tag', 'zeros', 'DisplayName', 'zeros');
        end
        xlabel(ax, 'Re(s) (1/s)'); ylabel(ax, 'Im(s) (rad/s)');
        if isempty(hZ)
            lg = legend(ax, hP, 'Location', 'southwest');
        else
            lg = legend(ax, [hP hZ], 'Location', 'southwest');
        end
        lg.FontSize = S.fontS;
        lg.Box = 'off';
        ttl = {names{strcmp(keys, pz.subsystem)}, ...
            sprintf('Source: %s.  Parameters: %s.  Cart setup: %s', srcLabel(pz.subsystem), p.label, presetWords(p.name))};
        th2 = title(ax, ttl, 'FontSize', S.fontS, 'Interpreter', 'none');
        th2.FontWeight = 'normal'; th2.Color = S.muted;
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

function s = fmtFixed(x, nd)
% Real number with nd fixed decimals (no e-notation, no "-0.000"); NaN (e.g. zeta of the integrator) is a dash.
if isnan(x)
    s = '-';
    return
end
if abs(x) < 0.5 * 10^(-nd), x = 0; end
s = sprintf('%.*f', nd, x);
end
