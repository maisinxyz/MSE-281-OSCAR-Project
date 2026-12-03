function api = tab_frf(app, parentTab)
%TAB_FRF  Tab 3 "Frequency Response" of the OSCAR 7 digital twin GUI (plan S6.5, handout §7, §8.4).
%   api = tab_frf(app, parentTab)
%
%   Plug-in contract (see OscarTwinApp header): builds all controls into the uitab parentTab and
%   returns a struct with
%     api.update()          redraw from the app's current parameters (called after every Run / Reset / preset
%                           change). Uses app.buildParams() (preset + edited controls; falls back to app.p, then
%                           oscar_params(app.presetName)); never needs app.res and never throws.
%     api.selectIo(name)    choose the I/O pair by its key ('X/F', 'X/Ym', 'X/Ym_caseC', 'normalized', 'Omega/U',
%                           'Theta/U', 'Ahat/Xdd', 'Vf/Va', 'Vf/Xdd', 'X/U'), redraw, return the readout struct
%     api.selectFrequency(w) select angular frequency w [rad/s] ('normalized': the ratio r = w/wn), return the
%                           readout struct. Same path as the spinner; snaps to a data point within 5 % when
%                           "Snap to data point" and "Data points" are ticked.
%     api.select(f)         same as selectFrequency but the number is in Hz ('normalized': r)
%     api.click(x)          what a click on either curve calls (x = x-coordinate [Hz or r]; nearest curve point)
%     api.setSimFactors(v)  frequencies of the optional simulation points as multiples of the characteristic
%                           frequency (default [0.4 0.7 1 1.4 2.5]); tests use two values to stay fast
%     api.state()           struct of the current readout (numbers and text) for tests and export
%     api.handles()         struct of handles: ax_mag, ax_phase, line_mag, line_phase, mark_mag, mark_phase, ui
%
%   Layout (display only): left column = three small cards (input/output pair, selected frequency, what to show
%   on the plots); right = title and one hint line, magnitude and phase plots, a card of value tiles for the
%   selected point (f, w, |H|, M, phi, a, 1-a, wn, zeta, source) and a collapsed "Details" card (validity note
%   and likely-order hypothesis). Controls that do not apply to the current pair are hidden, not disabled.
%
%   What the tab shows
%     - I/O pair dropdown. The INPUT is named in every item (rule 8): X/F (mm/N), X/Ym (mm/mm),
%       X/Ym Case C [EXT], normalized prototype, Omega/U and Theta/U (motor), accelerometer, RC filter,
%       sensor chain and X/U (no PWM data: shows "not available" and plots nothing).
%     - Magnitude (log-log, units in the label) and phase (deg) of the THEORY curve from frf_theory
%       with the parameters of the current controls (app.buildParams; app.p if that fails).
%     - Optional simulation points (frf_by_simulation; only for the ioTypes it supports).
%     - Data points ONLY for the matching I/O: TA X/Ym (lab2_xym_points) for X/Ym and X/Ym Case C,
%       TA X/F summary (load_lab2_summary('XF')) for X/F, labelled source_label('TA_SIM'). The X/F data
%       were produced with the TA's own cart (m 1, k 80, c 4), which is named in the source line.
%     - Select a point by clicking the theory curve (ButtonDownFcn, nearest frequency) or with the frequency spinner.
%       A marker and a crosshair on both axes show the selection. With "Snap to data point" ticked and the
%       selection within 5 % of a data frequency, the selection snaps to it and the readout comes from the DATA.
%     - Readout: f, w, |H|, normalized M, phi, a, 1-a, wn_est, zeta_est, source, validity note and the
%       likely-order hypothesis with evidence. All identification numbers come from pointwise_id and
%       order_hypothesis; this file holds no equations (CLAUDE.md rule 5).
%
%   Functions called (all in analysis/): frf_theory, frf_by_simulation, pointwise_id, order_hypothesis,
%   poles_zeros (only to size the frequency grid and seed the prototype zeta), lab2_xym_points,
%   load_lab2_summary, source_label, unit_conv; oscar_params for the TA data's reference DC gain.
%   app/: ui_style, ui_section, fmt_qty (display helpers).
%   Failures of any loader or function are shown as "not available: <reason>", never as an error.
%
%   States / ODEs: none here. Units: frequencies in Hz in the controls (rad/s in the readout);
%   magnitudes in the units printed on the axis (X/F in mm/N, as the TA data).
%   Source: IMPLEMENTATION_PLAN.md §11.1-11.3 (S6.5, verify: select w = wn on the prototype gives
%   phi = -90 deg and zeta_est = 1/(2M)); handout §7; CLAUDE.md rules 5-8.

sty = ui_style();

items = { ...
    'X/F: force → cart x (mm/N)', 'X/F'; ...
    'X/Yₘ: motor yₘ → cart x (mm/mm)', 'X/Ym'; ...
    'X/Yₘ Case C [EXT]: yₘ → x (mm/mm)', 'X/Ym_caseC'; ...
    'Normalized: 1/(1 − r² + j2ζr)', 'normalized'; ...
    'Ω/U: motor command → shaft speed', 'Omega/U'; ...
    'Θ/U: motor command → shaft angle', 'Theta/U'; ...
    'Accelerometer: true accel → reading', 'Ahat/Xdd'; ...
    'RC filter: input → output voltage', 'Vf/Va'; ...
    'Sensor chain: accel → filtered voltage', 'Vf/Xdd'; ...
    'X/U: PWM → x, not available (no PWM data)', 'X/U'};

NA_XU = 'not available: no PWM data in the TA simulation adaptation';
HINT = 'Pick an input/output pair, then click the curve to identify ωₙ and ζ at that frequency';

% ---- state shared by the nested callbacks ----
S = struct('io', 'X/F', 'p', [], 'F', [], 'sim', [], 'data', [], 'x', [], 'zetaEdited', false, ...
    'dataCache', struct(), 'st', struct(), 'useData', false, 'dIdx', [], 'orderLines', {{}}, ...
    'orderShort', '-', 'dataMsg', '', 'caution', '', 'noSim', {{'normalized'}}, 'simFactors', [0.4 0.7 1 1.4 2.5]);

% ---- layout: left controls (300 px) | right plots and readout ----
parentTab.BackgroundColor = sty.page;
g = uigridlayout(parentTab, [1 2], 'ColumnWidth', {300, '1x'}, 'RowHeight', {'1x'}, 'Padding', 12, ...
    'ColumnSpacing', 12, 'BackgroundColor', sty.page);

% --- left column: collapsible cards (each manages its own height; hidden rows take no space)
left = uigridlayout(g, [4 1], 'RowHeight', {0, 0, 0, '1x'}, 'ColumnWidth', {'1x'}, 'Padding', 0, ...
    'RowSpacing', 12, 'BackgroundColor', sty.page, 'Scrollable', 'on');
left.Layout.Row = 1; left.Layout.Column = 1;

secIo = ui_section(left, 1, 'Input and output', true);
rIo = secIo.addRow(36);
ui.io = uidropdown(rIo, 'Items', items(:, 1)', 'ItemsData', items(:, 2)', 'Value', 'X/F', ...
    'FontSize', sty.fontS, 'BackgroundColor', sty.card, 'FontColor', sty.ink, ...
    'Tooltip', 'Which transfer function to show. The input of the pair is named in every entry.');
rPath = secIo.addRow(40);
ui.pathLbl = ui_style('hint', rPath, '');
ui.pathLbl.VerticalAlignment = 'top';
rZeta = secIo.addRow(36, {'1x', 90});
ui.zetaLbl = ui_style('label', rZeta, '<i>ζ</i> of prototype');
ui.zetaLbl.Layout.Row = 1; ui.zetaLbl.Layout.Column = 1;
ui.zeta = uieditfield(rZeta, 'numeric', 'Value', 0.2, 'Limits', [0 20], 'LowerLimitInclusive', 'on', ...
    'FontSize', sty.fontM, 'Tooltip', 'Damping ratio of the normalized prototype curve (0 to 20).');
ui.zeta.Layout.Row = 1; ui.zeta.Layout.Column = 2;
secIo.showRow(3, false);                          % only shown for the normalized prototype

secF = ui_section(left, 2, 'Selected frequency', true);
rF = secF.addRow(36, {'1x', 84});
ui.f = uispinner(rF, 'Value', 1, 'Step', 0.1, 'Limits', [1e-4 1e5], 'RoundFractionalValues', 'off', ...
    'ValueDisplayFormat', '%.4f', 'FontSize', sty.fontM, ...
    'Tooltip', 'Frequency of the selected point. Clicking either curve sets it too.');
ui.f.Layout.Row = 1; ui.f.Layout.Column = 1;
ui.fUnit = uilabel(rF, 'Text', 'Hz', 'FontSize', sty.fontM, 'FontColor', sty.muted);
ui.fUnit.Layout.Row = 1; ui.fUnit.Layout.Column = 2;

secShow = ui_section(left, 3, 'Show on plots', true);
rSim = secShow.addRow(30);
ui.sim = uicheckbox(rSim, 'Text', 'Simulation points', 'Value', false, 'FontSize', sty.fontM, ...
    'FontColor', sty.ink, 'Tooltip', 'Add points from short sine-wave runs of the model (MODEL).');
rDat = secShow.addRow(30);
ui.dat = uicheckbox(rDat, 'Text', 'Data points', 'Value', true, 'FontSize', sty.fontM, ...
    'FontColor', sty.ink, 'Tooltip', ['Show the TA simulation points that match this pair (X/F or X/Yₘ). ' ...
    'They are not hardware data.']);
rUse = secShow.addRow(30);
ui.useDat = uicheckbox(rUse, 'Text', 'Snap to data point', 'Value', true, 'FontSize', sty.fontM, ...
    'FontColor', sty.ink, 'Tooltip', ['When the selected frequency is within 5 % of a data point, move to it ' ...
    'and identify ωₙ and ζ from the data instead of the theory curve.']);
rRef = secShow.addRow(40);
ui.refresh = uibutton(rRef, 'Text', 'Refresh from controls', ...
    'Tooltip', 'Redraw the curves with the current parameters of the Simulate tab.');
ui_style('secondary', ui.refresh);

% --- right column: title + hint (+ optional caution banner), plots, readout, details
right = uigridlayout(g, [4 1], 'RowHeight', {48, '1x', 240, 0}, 'ColumnWidth', {'1x'}, 'Padding', 0, ...
    'RowSpacing', 12, 'BackgroundColor', sty.page);
right.Layout.Row = 1; right.Layout.Column = 2;

tgrid = uigridlayout(right, [3 1], 'RowHeight', {26, 18, 0}, 'ColumnWidth', {'1x'}, 'Padding', [2 0 2 0], ...
    'RowSpacing', 2, 'BackgroundColor', sty.page);
tgrid.Layout.Row = 1;
titleLbl = ui_style('label', tgrid, '<b>Frequency response</b>');
titleLbl.Layout.Row = 1; titleLbl.FontSize = sty.fontL;
ui.hint = ui_style('hint', tgrid, HINT);
ui.hint.Layout.Row = 2;
ui.warn = uilabel(tgrid, 'Text', '', 'WordWrap', 'on', 'FontSize', sty.fontS, 'FontColor', sty.warn, ...
    'BackgroundColor', sty.warnSoft, 'Visible', 'off');
ui.warn.Layout.Row = 3;

plotCard = uipanel(right);
ui_style('card', plotCard);
plotCard.Layout.Row = 2;
pgrid = uigridlayout(plotCard, [2 1], 'RowHeight', {'1x', '1x'}, 'ColumnWidth', {'1x'}, ...
    'Padding', [10 10 10 8], 'RowSpacing', 4, 'BackgroundColor', sty.card);
ax_mag = uiaxes(pgrid); ax_mag.Layout.Row = 1;
ax_phase = uiaxes(pgrid); ax_phase.Layout.Row = 2;
for axk = [ax_mag ax_phase]
    ui_style('axes', axk);
    axk.XScale = 'log';
    hold(axk, 'on');
    try, disableDefaultInteractivity(axk); catch, end      % pan/zoom would swallow the click
    axk.HitTest = 'on'; axk.PickableParts = 'all';
end
ax_mag.YScale = 'log';
ax_mag.XTickLabel = {};

% readout card: value tiles
readCard = uipanel(right);
ui_style('card', readCard);
readCard.Layout.Row = 3;
cardG = uigridlayout(readCard, [5 1], 'RowHeight', {20, 54, 62, 22, 28}, 'ColumnWidth', {'1x'}, ...
    'Padding', [14 10 14 10], 'RowSpacing', 6, 'BackgroundColor', sty.card);
roHead = ui_style('label', cardG, '<b>Selected point</b>');
roHead.Layout.Row = 1;
tilesA = uigridlayout(cardG, [1 5], 'ColumnWidth', {'1x', '1.2x', '1.4x', '1.4x', '1x'}, 'RowHeight', {'1x'}, ...
    'Padding', 0, 'ColumnSpacing', 8, 'BackgroundColor', sty.card);
tilesA.Layout.Row = 2;
ui.ro_f = makeTile(tilesA, 1, 'frequency <i>f</i>', 'Frequency of the selected point.', sty.fontL);
ui.ro_w = makeTile(tilesA, 2, 'angular freq. <i>ω</i>', 'Angular frequency ω = 2πf.', sty.fontL);
ui.ro_mag = makeTile(tilesA, 3, 'gain |<i>H</i>|', ...
    'Magnitude of the selected transfer function, in the units shown on the plot axis.', sty.fontL);
ui.ro_M = makeTile(tilesA, 4, '<i>M</i> = |<i>H</i>| / |<i>H</i><sub>0</sub>|', ...
    'Gain normalized by the DC gain H0 of the same pair.', sty.fontL);
ui.ro_phi = makeTile(tilesA, 5, 'phase <i>φ</i>', 'Phase of the output relative to the input, in degrees.', sty.fontL);
tilesB = uigridlayout(cardG, [1 4], 'ColumnWidth', {'1x', '1.2x', '1.6x', '2.2x'}, 'RowHeight', {'1x'}, ...
    'Padding', 0, 'ColumnSpacing', 8, 'BackgroundColor', sty.card);
tilesB.Layout.Row = 3;
ui.ro_a = makeTile(tilesB, 1, '<i>a</i> = cos <i>φ</i> / <i>M</i>', ...
    'Pointwise quantity a of the second-order prototype (dimensionless).', sty.fontM);
ui.ro_oma = makeTile(tilesB, 2, '1 − <i>a</i> check', ...
    'The pointwise formulas need 1 − a > 0, otherwise ωₙ cannot be recovered at this frequency.', sty.fontM);
ui.ro_wn = makeTile(tilesB, 3, 'ω<sub>n</sub> estimate', ...
    'Natural frequency estimated at this single frequency. Only valid for the normalized second-order prototype.', sty.fontM);
ui.ro_zeta = makeTile(tilesB, 4, '<i>ζ</i> estimate', ...
    'Damping ratio estimated at this single frequency. Hover for the full text.', sty.fontM);
ui.ro_src = uilabel(cardG, 'Text', '-', 'FontSize', sty.fontS, 'FontColor', sty.muted, 'WordWrap', 'on', ...
    'VerticalAlignment', 'top');
ui.ro_src.Layout.Row = 5;
% always-visible one-line summary: likely order + whether the pointwise formulas apply (handout §8.4)
ui.ro_sum = uilabel(cardG, 'Text', '-', 'FontSize', sty.fontS, 'FontColor', sty.ink, 'WordWrap', 'off', ...
    'Tooltip', 'Likely model order and validity of the pointwise estimate. Full evidence and limits: Details card below.');
ui.ro_sum.Layout.Row = 4;

% details (collapsed): validity note | likely order
secDet = ui_section(right, 4, 'Details: validity and likely order', false);
rDet = secDet.addRow(200, {'1x', '1.7x'});
ui.note = uitextarea(rDet, 'Editable', 'off', 'FontSize', sty.fontS, 'Value', {''}, ...
    'Tooltip', 'Whether the pointwise formulas apply at the selected point, and why not if they do not.');
ui.note.Layout.Row = 1; ui.note.Layout.Column = 1;
ui.order = uitextarea(rDet, 'Editable', 'off', 'FontSize', sty.fontS, 'Value', {''}, ...
    'Tooltip', 'Likely model order (a hypothesis with its evidence and limits).');
ui.order.Layout.Row = 1; ui.order.Layout.Column = 2;

ui.refresh.ButtonPushedFcn = @(~, ~) refreshAll();
ui.io.ValueChangedFcn = @onIo;
ui.zeta.ValueChangedFcn = @(~, ~) onZeta();
ui.sim.ValueChangedFcn = @(~, ~) redraw();
ui.dat.ValueChangedFcn = @(~, ~) redraw();
ui.useDat.ValueChangedFcn = @(~, ~) select(ui.f.Value);
ui.f.ValueChangedFcn = @(~, ~) select(ui.f.Value);
ax_mag.ButtonDownFcn = @onAxisClick;
ax_phase.ButtonDownFcn = @onAxisClick;

h = struct('ax_mag', ax_mag, 'ax_phase', ax_phase, 'line_mag', [], 'line_phase', [], ...
    'mark_mag', [], 'mark_phase', [], 'cross_mag_v', [], 'cross_mag_h', [], ...
    'cross_phase_v', [], 'cross_phase_h', [], 'ui', ui);
api = struct('update', @refreshAll, 'select', @select, 'selectFrequency', @selectFrequency, ...
    'selectIo', @selectIo, 'click', @click, 'setSimFactors', @setSimFactors, 'state', @getState, ...
    'handles', @getHandles);
redraw();

% =============================================================== callbacks
    function refreshAll()
        % api.update and the Refresh button: forget which pairs failed to simulate, then redraw
        S.noSim = {'normalized'};
        redraw();
    end

    function onIo(~, ~)
        S.io = char(ui.io.Value);
        S.x = [];
        redraw();
    end

    function onZeta()
        S.zetaEdited = true;
        redraw();
    end

    function onAxisClick(src, ev)
        % ButtonDownFcn of the axes and of the theory lines. The event carries the clicked point in data
        % coordinates (IntersectionPoint); the axes' CurrentPoint is the fallback.
        x = NaN;
        try, x = ev.IntersectionPoint(1); catch, end
        if ~isfinite(x)
            try, axc = ancestor(src, 'axes'); x = axc.CurrentPoint(1, 1); catch, end
        end
        click(x);
    end

    function st = click(x)
        % nearest theory-curve frequency of the clicked x (clamped to the plotted range)
        if ~isempty(S.F) && isfinite(x) && x > 0
            x = min(max(x, S.F.x(1)), S.F.x(end));
            [~, k] = min(abs(log(S.F.x) - log(x)));
            select(S.F.x(k));
        end
        st = getState();
    end

    function st = select(x, ~)
        % select a frequency [Hz] (r for 'normalized'); snap to a data point if allowed
        st = getState();
        if strcmp(S.io, 'X/U') || isempty(S.F), return, end
        x = double(x);
        if ~(isfinite(x) && x > 0), return, end
        S.x = x;
        S.useData = false; S.dIdx = [];
        if ui.useDat.Value && ui.dat.Value && ~isempty(S.data)
            [dmin, k] = min(abs(log(S.data.x) - log(x)));
            if dmin < log(1.05)
                S.x = S.data.x(k); S.useData = true; S.dIdx = k;
            end
        end
        ui.f.Value = min(max(S.x, ui.f.Limits(1)), ui.f.Limits(2));
        updateReadout();
        st = getState();
    end

    function st = selectFrequency(w)
        % w in rad/s (for 'normalized' the ratio r = w/wn); same path as the spinner
        if strcmp(S.io, 'normalized'), x = w; else, x = unit_conv(w, 'rad/s', 'Hz'); end
        st = select(x);
    end

    function st = selectIo(name)
        name = char(name);
        if ~any(strcmp(name, items(:, 2)))
            error('tab_frf:unknownIo', 'Unknown I/O pair "%s".', name);
        end
        ui.io.Value = name;
        onIo();
        st = getState();
    end

    function setSimFactors(v)
        S.simFactors = double(v(:)');
        if ui.sim.Value, redraw(); end
    end

    function redraw()
        try
            doRedraw();
        catch ME
            % last resort: the tab must never take the app down
            try, drawNA(['not available: ' ME.message]); catch, end
        end
        try, applyVisibility(); catch, end
    end

    function doRedraw()
        S.io = char(ui.io.Value);
        isNorm = strcmp(S.io, 'normalized');
        if isNorm, ui.fUnit.Text = 'r = ω/ωₙ'; else, ui.fUnit.Text = 'Hz'; end
        S.p = currentParams();
        if isNorm && ~S.zetaEdited
            try
                if isfield(S.p, 'engaged') && S.p.engaged, sub = 'engaged'; else, sub = 'free'; end
                pzN = poles_zeros(S.p, sub);
                z = pzN.zeta(1);
                if isfinite(z) && z >= 0, ui.zeta.Value = min(z, 20); end
            catch
            end
        end
        resetAxes();
        S.F = []; S.sim = []; S.data = []; S.dataMsg = ''; S.caution = '';
        if strcmp(S.io, 'X/U')
            drawNA(NA_XU);
            return
        end
        try
            buildTheory();
        catch ME
            drawNA(['not available: ' ME.message]);
            return
        end
        buildSim();
        buildData();
        drawCurves();
        if isempty(S.x) || (isNorm && S.x <= 0)
            S.x = defaultX();
        end
        select(clampX(S.x));
        updateBanner();
    end

    function applyVisibility()
        % show only the controls that apply to the current pair (hidden rows take no space)
        io = S.io;
        isNA = strcmp(io, 'X/U');
        isNorm = strcmp(io, 'normalized');
        canSim = ~isNA && ~any(strcmp(io, S.noSim));
        canData = any(strcmp(io, {'X/F', 'X/Ym', 'X/Ym_caseC'}));
        secIo.showRow(3, isNorm);
        secF.setShown(~isNA);
        secShow.showRow(1, canSim);
        secShow.showRow(2, canData);
        secShow.showRow(3, canData && logical(ui.dat.Value));
        secShow.showRow(4, ~isNA);
        secShow.setShown(~isNA);
    end

    function resetAxes()
        % empty both axes (also hidden children) and restore the normal tick / grid state
        for ax = [ax_mag ax_phase]
            delete(allchild(ax));
            set(ax, 'XTickMode', 'auto', 'YTickMode', 'auto', 'YTickLabelMode', 'auto', ...
                'XLimMode', 'auto', 'YLimMode', 'auto');
            ax.XGrid = 'on'; ax.YGrid = 'on';
            xlabel(ax, ''); ylabel(ax, ''); title(ax, '');
            hold(ax, 'on');
        end
        ax_phase.XTickLabelMode = 'auto';
        ax_mag.XTickLabel = {};
        legend(ax_mag, 'off');
    end

% =============================================================== builders
    function p = currentParams()
        p = [];
        try
            p = app.buildParams();
            if isprop(app, 'UI') && isfield(app.UI, 'engaged')
                p.engaged = app.UI.engaged.Value == "Engaged";
            end
        catch
        end
        if isempty(p)
            p = app.p;                       % params of the last run
        end
        if isempty(p)
            p = oscar_params(app.presetName);   % tab built before the controls exist
        end
    end

    function buildTheory()
        io = S.io;
        if strcmp(io, 'normalized')
            r = logspace(log10(0.05), log10(10), 600)';
            F = frf_theory(S.p, r, io, ui.zeta.Value);
            x = r;
        else
            wc = charFreq(S.p, io);
            w = logspace(log10(wc/30), log10(wc*30), 600)';
            F = frf_theory(S.p, w, io);
            x = F.f;
        end
        if ~all(isfinite(F.mag)) || all(F.mag <= 0)
            error('the %s response is identically zero or not finite for these parameters (e.g. kc = 0 gives no coupling)', io);
        end
        S.F = F;
        S.F.x = x;
        S.F.scale = dispScale(io);
        S.F.unitsDisp = dispUnits(io, F.units);
        S.F.magDisp = F.mag * S.F.scale;
    end

    function buildSim()
        if ~ui.sim.Value || any(strcmp(S.io, S.noSim)), return, end
        try
            wc = charFreq(S.p, S.io);
            fl = unit_conv(wc, 'rad/s', 'Hz') * S.simFactors;
            fs = frf_by_simulation(S.p, S.io, fl);
            S.sim = struct('x', fs.f, 'mag', fs.mag*S.F.scale, 'phase', fs.phase_deg, 'label', fs.label);
        catch ME
            S.noSim{end+1} = S.io;           % this pair has no simulation points: hide the checkbox
            app.setStatus(['FRF tab: simulation points not available for ' S.io ': ' ME.message]);
        end
    end

    function buildData()
        if ~ui.dat.Value, return, end
        try
            switch S.io
                case {'X/Ym', 'X/Ym_caseC'}
                    if ~isfield(S.dataCache, 'xym')
                        D = lab2_xym_points();
                        % reference DC gain of the TA engaged configuration, from frf_theory (no formula here)
                        Fref = frf_theory(oscar_params('ta_engaged_required'), 1, 'X/Ym');
                        H0 = Fref.H0;
                        S.dataCache.xym = struct('D', D, 'H0', H0);
                    end
                    D = S.dataCache.xym.D;
                    S.data = struct('x', D.f_Hz, 'w', D.w_rad_s, 'mag', D.gain_mm_per_mm, 'phase', D.phase_deg, ...
                        'H', D.H, 'H0', S.dataCache.xym.H0, 'label', D.label, ...
                        'legend', sprintf('%s: X/Yₘ Case C sweep', source_label('TA_SIM')), ...
                        'note', 'TA X/Ym Case C sweep');
                case 'X/F'
                    if ~isfield(S.dataCache, 'xf')
                        SF = load_lab2_summary('XF');
                        pp = SF.params;
                        pTa = oscar_params('ta_partA_c4', 'm', pp.m_kg, 'k0', pp.k_N_m, 'c0', pp.c_N_s_m);
                        Fref = frf_theory(pTa, 1, 'X/F');
                        S.dataCache.xf = struct('SF', SF, 'H0', Fref.H0);
                    end
                    SF = S.dataCache.xf.SF; pp = SF.params;
                    S.data = struct('x', SF.f_Hz, 'w', SF.w_rad_s, 'mag', SF.gain_mm_per_N, 'phase', SF.phase_deg, ...
                        'H', SF.gain_m_per_N .* exp(1i*unit_conv(SF.phase_deg, 'deg', 'rad')), ...
                        'H0', S.dataCache.xf.H0, 'label', SF.label, ...
                        'legend', sprintf('%s: X/F', source_label('TA_SIM')), ...
                        'note', sprintf('TA X/F force sweep with the TA cart (m %g kg, k %g N/m, c %g N·s/m)', ...
                            pp.m_kg, pp.k_N_m, pp.c_N_s_m));
                otherwise
                    S.data = [];
            end
        catch ME
            S.data = [];
            S.dataMsg = ['Data points not available: ' ME.message];
        end
    end

    function drawNA(reason)
        % nothing to plot: X/U (CLAUDE.md rules 7, 8) or a failure, shown as "not available: <reason>"
        io = S.io;
        S.x = []; S.F = []; S.sim = []; S.data = []; S.caution = '';
        resetAxes();
        for ax = [ax_mag ax_phase]
            set(ax, 'XTick', [], 'YTick', [], 'XGrid', 'off', 'YGrid', 'off');
        end
        title(ax_mag, [io ': not available'], 'Interpreter', 'none', 'FontSize', sty.fontM, 'Color', sty.muted);
        if strcmp(io, 'X/U')
            bigTxt = 'not available: no PWM data';
            smallTxt = {'X/U maps a PWM count to cart displacement (mm per PWM count).', ...
                'The TA simulation has no PWM data, and X/U is never replaced by', ...
                'X/F or X/Yₘ (different input and units).'};
        else
            bigTxt = wrapText(reason, 64);
            smallTxt = {};
        end
        text(ax_mag, 0.5, 0.58, bigTxt, 'Units', 'normalized', 'HorizontalAlignment', 'center', ...
            'VerticalAlignment', 'bottom', 'FontSize', sty.fontL, 'FontWeight', 'bold', 'Color', sty.ink, ...
            'Interpreter', 'none', 'PickableParts', 'none');
        if ~isempty(smallTxt)
            text(ax_mag, 0.5, 0.50, smallTxt, 'Units', 'normalized', 'HorizontalAlignment', 'center', ...
                'VerticalAlignment', 'top', 'FontSize', sty.fontS, 'Color', sty.muted, ...
                'Interpreter', 'none', 'PickableParts', 'none');
        end
        if strcmp(io, 'X/U')
            loaderMsg = '';
            try, load_lab2_summary('XU'); catch ME, loaderMsg = ME.message; end
            note = ['X/U = PWM count -> cart displacement (mm per PWM count). ' NA_XU '; there is nothing to ' ...
                'plot or identify. It is never replaced by X/F or X/Ym (different input and units). ' loaderMsg];
        else
            note = reason;
        end
        S.st = struct('ioType', io, 'available', false, 'reason', reason, 'zeta_text', reason, ...
            'wn_text', reason, 'identifiable', false, 'x', []);
        clearReadout(reason);
        ui.note.Value = {note};
        ui.order.Value = {reason};
        S.orderLines = {reason};
        ui.pathLbl.Text = '';
        ui.hint.Text = HINT;
        h.line_mag = []; h.line_phase = []; h.mark_mag = []; h.mark_phase = [];
        h.cross_mag_v = []; h.cross_mag_h = []; h.cross_phase_v = []; h.cross_phase_h = [];
        updateBanner();
    end

    function clearReadout(reason)
        for key = {'f', 'w', 'mag', 'M', 'phi', 'a', 'oma', 'wn'}
            setRo(key{1}, '-');
        end
        ui.ro_zeta.Text = reason; ui.ro_zeta.Tooltip = reason;
        ui.ro_wn.Tooltip = '';
        ui.ro_src.Text = '-';
        ui.ro_sum.Text = '-';
    end

    function drawCurves()
        F = S.F; io = S.io;
        isNorm = strcmp(io, 'normalized');
        lbl = sprintf('Theory (%s): %s', source_label('MODEL'), theoryTag());
        h.line_mag = plot(ax_mag, F.x, F.magDisp, '-', 'Color', sty.accent, 'LineWidth', 1.8, 'DisplayName', lbl, ...
            'HitTest', 'on', 'PickableParts', 'visible', 'ButtonDownFcn', @onAxisClick);
        h.line_phase = plot(ax_phase, F.x, F.phase_deg, '-', 'Color', sty.accent, 'LineWidth', 1.8, ...
            'HandleVisibility', 'off', 'HitTest', 'on', 'PickableParts', 'visible', 'ButtonDownFcn', @onAxisClick);
        if ~isempty(S.sim)
            plot(ax_mag, S.sim.x, S.sim.mag, 's', 'Color', sty.good, 'MarkerFaceColor', sty.good, 'MarkerSize', 7, ...
                'DisplayName', sprintf('%s: sine runs', source_label('MODEL')), 'PickableParts', 'none');
            plot(ax_phase, S.sim.x, S.sim.phase, 's', 'Color', sty.good, 'MarkerFaceColor', sty.good, 'MarkerSize', 7, ...
                'HandleVisibility', 'off', 'PickableParts', 'none');
        end
        if ~isempty(S.data)
            plot(ax_mag, S.data.x, S.data.mag, 'd', 'Color', sty.data, 'MarkerFaceColor', sty.data, 'MarkerSize', 7, ...
                'DisplayName', S.data.legend, 'PickableParts', 'none');
            plot(ax_phase, S.data.x, S.data.phase, 'd', 'Color', sty.data, 'MarkerFaceColor', sty.data, 'MarkerSize', 7, ...
                'HandleVisibility', 'off', 'PickableParts', 'none');
        end
        % selection: crosshair (dashed) + ring marker, kept out of the legend
        xhair = {'--', 'Color', sty.muted, 'LineWidth', 0.8, 'HandleVisibility', 'off', 'PickableParts', 'none'};
        h.cross_mag_v = plot(ax_mag, [NaN NaN], [NaN NaN], xhair{:});
        h.cross_mag_h = plot(ax_mag, [NaN NaN], [NaN NaN], xhair{:});
        h.cross_phase_v = plot(ax_phase, [NaN NaN], [NaN NaN], xhair{:});
        h.cross_phase_h = plot(ax_phase, [NaN NaN], [NaN NaN], xhair{:});
        ring = {'o', 'Color', sty.ink, 'MarkerFaceColor', sty.card, 'LineWidth', 2, 'MarkerSize', 10, ...
            'HandleVisibility', 'off', 'PickableParts', 'none'};
        h.mark_mag = plot(ax_mag, NaN, NaN, ring{:});
        h.mark_phase = plot(ax_phase, NaN, NaN, ring{:});
        if isNorm
            xlabel(ax_phase, 'frequency ratio  r = \omega/\omega_n');
            ylabel(ax_mag, '|H| (dimensionless)');
        else
            xlabel(ax_phase, 'f (Hz)');
            ylabel(ax_mag, sprintf('|%s| (%s)', texIo(io), F.unitsDisp));
        end
        ylabel(ax_phase, '\phi (deg)');
        legend(ax_mag, 'Location', 'northeast', 'FontSize', sty.fontS - 1, 'Interpreter', 'none');
        % data may lie outside the theory range: widen
        allx = F.x(:);
        if ~isempty(S.data), allx = [allx; S.data.x(:)]; end
        xlim(ax_mag, [min(allx) max(allx)]); xlim(ax_phase, [min(allx) max(allx)]);
        ax_mag.YLim = ax_mag.YLim; ax_phase.YLim = ax_phase.YLim;    % freeze so the crosshair spans the plot
        ui.pathLbl.Text = ['Input: ' F.input_name '. Output: ' F.output_name '.'];
        ui.hint.Text = HINT;
    end

    function t = theoryTag()
        % short legend tag: preset name (or the prototype's zeta)
        p = S.p; io = S.io;
        if isempty(p), t = ''; return, end
        nm = '';
        if isfield(p, 'name'), nm = p.name; end
        if strcmp(io, 'normalized'), t = sprintf('ζ = %.4g', ui.zeta.Value); else, t = nm; end
    end

    function t = theoryDetail()
        % parameter list of the theory curve for the source line
        p = S.p; io = S.io;
        if isempty(p), t = ''; return, end
        nm = '';
        if isfield(p, 'name'), nm = p.name; end
        switch io
            case 'normalized', t = sprintf('ζ = %.4g', ui.zeta.Value);
            case 'X/F', t = sprintf('%s: m %s kg, k₀ %s N/m, c₀ %s N·s/m', nm, fmtNum(p.m), fmtNum(p.k0), fmtNum(p.c0));
            case 'X/Ym'
                t = sprintf('%s: m %s kg, k₀ %s N/m, c₀ %s N·s/m, k_c %s N/m', nm, fmtNum(p.m), fmtNum(p.k0), ...
                    fmtNum(p.c0), fmtNum(p.kc));
            case 'X/Ym_caseC'
                t = sprintf('%s: m %s kg, k₀ %s N/m, c₀ %s N·s/m, k_c %s N/m, c_m %s N·s/m', nm, fmtNum(p.m), ...
                    fmtNum(p.k0), fmtNum(p.c0), fmtNum(p.kc), fmtNum(p.cm));
            otherwise, t = nm;
        end
    end

% =============================================================== readout
    function updateReadout()
        if strcmp(S.io, 'X/U') || isempty(S.F), return, end
        try
            doReadout();
        catch ME
            reason = ['not available: ' ME.message];
            clearReadout(reason);
            ui.note.Value = {reason};
            S.st = struct('ioType', S.io, 'available', true, 'identifiable', false, 'reason', reason, ...
                'zeta_text', reason, 'wn_text', reason, 'x', S.x);
        end
    end

    function doReadout()
        io = S.io; x = S.x;
        isNorm = strcmp(io, 'normalized');
        useData = S.useData && ~isempty(S.data);
        noH0 = false;
        if useData
            k = S.dIdx;
            Hs = S.data.H(k); w = S.data.w(k); H0 = S.data.H0;
            magDisp = S.data.mag(k); f = S.data.x(k);
            srcTxt = sprintf('%s  (data point, %s)', source_label('TA_SIM'), S.data.note);
        else
            if isNorm
                w = x; f = NaN;
                Fs = frf_theory(S.p, x, io, ui.zeta.Value);
            else
                w = unit_conv(x, 'Hz', 'rad/s'); f = x;
                Fs = frf_theory(S.p, w, io);
            end
            Hs = Fs.H;
            H0 = Fs.H0;
            if ~isfinite(H0) || H0 == 0, H0 = 1; noH0 = true; end   % Theta/U (integrator): refused anyway
            magDisp = Fs.mag * S.F.scale;
            srcTxt = sprintf('%s  (theory curve, %s)', source_label('MODEL'), theoryDetail());
        end
        pw = pointwise_id(Hs, w, H0, io);
        st = struct('ioType', io, 'available', true, 'fromData', useData, 'f_Hz', f, 'w', w, ...
            'H', Hs, 'mag', magDisp, 'units', S.F.unitsDisp, 'M', pw.M, 'phi_deg', pw.phi_deg, 'a', pw.a, ...
            'one_minus_a', pw.one_minus_a, 'wn', pw.wn, 'zeta', pw.zeta, 'identifiable', pw.identifiable, ...
            'reason', pw.reason{1}, 'valid', pw.valid, 'validity_note', pw.validity_note, 'pw', pw, ...
            'x', x, 'source', srcTxt);
        % wn, zeta text (the words "not reliably identifiable" stay exactly as the tests and CLAUDE.md rule 7 expect)
        if pw.identifiable
            if isNorm, wnTxt = sprintf('%s (× ωₙ)', fmtNum(pw.wn)); else, wnTxt = fmt_qty(pw.wn, 'rad/s'); end
            zTxt = fmtNum(pw.zeta);
            if ~isempty(pw.reason{1}), zTxt = [zTxt '   (' pw.reason{1} ')']; end
        else
            wnTxt = 'not reliably identifiable';
            if ~isempty(pw.reason{1}), zTxt = pw.reason{1}; else, zTxt = 'not reliably identifiable'; end
            if ~startsWith(zTxt, 'not reliably identifiable'), zTxt = ['not reliably identifiable: ' zTxt]; end
        end
        if ~pw.valid && ~isempty(pw.reason{1})
            wnTxt = 'not reliably identifiable';
        end
        if isNorm
            setRo('f', 'n/a (normalized)');
            setRo('w', ['r = ' fmtNum(w)]);
        else
            setRo('f', fmt_qty(f, 'Hz'));
            setRo('w', fmt_qty(w, 'rad/s'));
        end
        unitTxt = S.F.unitsDisp;
        if strcmp(unitTxt, '-'), unitTxt = ''; end
        setRo('mag', strtrim([fmtNum(magDisp) ' ' unitTxt]));
        if noH0
            setRo('M', 'n/a (no finite DC gain)'); setRo('a', 'n/a'); setRo('oma', 'n/a');
        else
            setRo('M', fmtNum(pw.M));
            setRo('a', fmtNum(pw.a));
            if pw.one_minus_a > 0, chk = '  (OK, > 0)'; else, chk = '  (fails: must be > 0)'; end
            setRo('oma', [fmtNum(pw.one_minus_a) chk]);
        end
        if isfinite(pw.phi_deg), setRo('phi', sprintf('%.2f°', pw.phi_deg)); else, setRo('phi', '—'); end
        setRo('wn', wnTxt);
        ui.ro_wn.Tooltip = wnTxt;
        ui.ro_zeta.Text = zTxt;
        ui.ro_zeta.Tooltip = zTxt;
        ui.ro_src.Text = ['Source: ' srcTxt];
        st.wn_text = wnTxt; st.zeta_text = zTxt;
        S.st = st;
        note = sprintf('Validity: %s', validityLine(pw));
        if ~pw.identifiable, note = [note '  Result: ' zTxt '.']; end
        S.caution = '';
        if useData && strcmp(io, 'X/Ym')
            note = [note ' CAUTION: the TA data are Case C (cm > 0) but the required X/Ym model has cm = 0, so this ' ...
                'estimate treats Case C data as the required model (tests/demo_cp3.m); use X/Ym Case C for the honest label.'];
            S.caution = ['Caution: the TA data are Case C (cₘ ≠ 0) but this pair is the required model (cₘ = 0). ' ...
                'Choose X/Yₘ Case C to compare like with like.'];
        end
        ui.note.Value = {note};
        updateBanner();
        % markers
        if useData
            yph = S.data.phase(S.dIdx);
        else
            yph = pw.phi_deg;
        end
        placeMarkers(x, magDisp, yph);
        updateOrder();
        if pw.valid, vTxt = 'pointwise ζ, ωₙ valid (prototype)'; else, vTxt = 'pointwise ζ, ωₙ NOT valid for this pair'; end
        ui.ro_sum.Text = sprintf('Likely order: %s   ·   %s   (details below)', S.orderShort, vTxt);
    end

    function placeMarkers(x, ymag, yphase)
        % ring marker + crosshair at the selected point on both plots
        set(h.mark_mag, 'XData', x, 'YData', ymag);
        set(h.mark_phase, 'XData', x, 'YData', yphase);
        try
            xl = ax_mag.XLim; yl = ax_mag.YLim;
            set(h.cross_mag_v, 'XData', [x x], 'YData', yl);
            set(h.cross_mag_h, 'XData', xl, 'YData', [ymag ymag]);
            xl = ax_phase.XLim; yl = ax_phase.YLim;
            set(h.cross_phase_v, 'XData', [x x], 'YData', yl);
            set(h.cross_phase_h, 'XData', xl, 'YData', [yphase yphase]);
        catch
        end
    end

    function updateBanner()
        % one amber line under the hint, only when there is something to warn about
        msgs = {};
        if ~isempty(S.dataMsg), msgs{end+1} = S.dataMsg; end
        if ~isempty(S.caution), msgs{end+1} = S.caution; end
        if isempty(msgs)
            ui.warn.Visible = 'off';
            ui.warn.Text = '';
            tgrid.RowHeight = {26, 18, 0};
            right.RowHeight{1} = 48;
        else
            ui.warn.Text = strjoin(msgs, '  ');
            ui.warn.Visible = 'on';
            tgrid.RowHeight = {26, 18, 34};
            right.RowHeight{1} = 84;
        end
    end

    function s = validityLine(pw)
        if pw.valid
            s = 'the pair is the normalized 2nd-order prototype, so the pointwise formulas apply (check 1 − a > 0).';
        else
            s = pw.validity_note;
        end
    end

    function updateOrder()
        io = S.io;
        lines = {};
        try
            oh = order_hypothesis(S.p, io);
            lines{end+1} = ['Hypothesis: ' oh.hypothesis];
            lines{end+1} = ['Source: ' oh.label];
            lines{end+1} = 'Evidence:';
            lines = [lines, cellfun(@(e) ['  - ' e], oh.evidence(:)', 'UniformOutput', false)];
            lines{end+1} = 'Limitations:';
            lines = [lines, cellfun(@(e) ['  - ' e], oh.limitations(:)', 'UniformOutput', false)];
        catch ME
            lines = {['Order hypothesis refused for ' io ': ' ME.message]};
            if strcmp(io, 'normalized')
                lines{end+1} = 'The prototype is a 2nd-order shape by construction; there is no model to hypothesise about.';
            end
        end
        if ~isempty(S.data) && ui.dat.Value
            try
                d = struct('w', S.data.w, 'H', S.data.H, 'ioType', io, 'label', source_label('TA_SIM'));
                od = order_hypothesis(d, []);
                lines{end+1} = '';
                lines{end+1} = ['From the data points alone (' source_label('TA_SIM') '): ' od.hypothesis];
            catch ME
                lines{end+1} = ['Data-only order hypothesis refused: ' ME.message];
            end
        end
        ui.order.Value = lines(:);
        S.orderLines = lines;
        S.orderShort = '-';
        try
            hyp = oh.hypothesis;
            c = find(hyp == ':', 1);                 % 'two poles and no zeros: two-pole model ...' -> first clause
            if ~isempty(c), hyp = hyp(1:c-1); end
            S.orderShort = hyp;
        catch
            if strcmp(io, 'normalized'), S.orderShort = 'second order (prototype by construction)'; end
        end
    end

% =============================================================== helpers
    function setRo(key, txt)
        ui.(['ro_' key]).Text = txt;
    end

    function hh = getHandles()
        hh = h;
    end

    function s = getState()
        s = S.st;
        s.order_lines = S.orderLines;
        s.n_lines = numel(findobj(ax_mag, 'Type', 'line'));
    end

    function x = clampX(x)
        if ~isempty(S.F), x = min(max(x, S.F.x(1)), S.F.x(end)); end
    end

    function x = defaultX()
        if strcmp(S.io, 'normalized')
            x = 1;
        else
            x = S.F.x(round(end/2));
            try
                [~, k] = max(S.F.mag);
                if S.F.mag(k) > 1.2*S.F.mag(1), x = S.F.x(k); end
            catch
            end
        end
    end

end

% ================================================================ local functions (no nesting needed)
function lbl = makeTile(parent, col, capHtml, tip, fs)
%MAKETILE  One value tile: small muted HTML caption over a bold value label; returns the value label.
sty = ui_style();
tg = uigridlayout(parent, [2 1], 'RowHeight', {16, '1x'}, 'ColumnWidth', {'1x'}, 'Padding', [10 6 10 6], ...
    'RowSpacing', 0, 'BackgroundColor', sty.page);
tg.Layout.Row = 1; tg.Layout.Column = col;
cap = ui_style('label', tg, capHtml);
cap.FontSize = sty.fontS; cap.FontColor = sty.muted; cap.Tooltip = tip;
cap.Layout.Row = 1;
lbl = uilabel(tg, 'Text', '-', 'FontSize', fs, 'FontWeight', 'bold', 'FontColor', sty.ink, 'WordWrap', 'on', ...
    'VerticalAlignment', 'top', 'Tooltip', tip);
lbl.Layout.Row = 2;
end

function t = fmtNum(v)
%FMTNUM  About 4 significant figures in fixed decimals (never e-notation); '—' for NaN / empty.
if isempty(v) || ~isfinite(v), t = '—'; return, end
if abs(v) < 1e-12, t = '0'; return, end
d = min(max(3 - floor(log10(abs(v))), 0), 8);
t = sprintf('%.*f', d, v);
end

function c = wrapText(txt, n)
%WRAPTEXT  Split text at spaces into a cell array of lines of about n characters (for text objects).
words = strsplit(char(txt), ' ');
c = {};
cur = '';
for k = 1:numel(words)
    if isempty(cur), cand = words{k}; else, cand = [cur ' ' words{k}]; end
    if numel(cand) > n && ~isempty(cur)
        c{end+1} = cur; %#ok<AGROW>
        cur = words{k};
    else
        cur = cand;
    end
end
c{end+1} = cur;
end

function t = texIo(io)
%TEXIO  TeX axis-label form of an I/O key (subscripts, Greek letters).
switch io
    case 'X/F', t = 'X/F';
    case 'X/Ym', t = 'X/Y_m';
    case 'X/Ym_caseC', t = 'X/Y_m (Case C)';
    case 'Omega/U', t = '\Omega/U';
    case 'Theta/U', t = '\Theta/U';
    case 'Ahat/Xdd', t = 'a_{sensor}/a_{true}';
    case 'Vf/Va', t = 'V_f/V_a';
    case 'Vf/Xdd', t = 'V_f/a_{true}';
    otherwise, t = strrep(io, '_', '\_');
end
end

function wc = charFreq(p, io)
%CHARFREQ  Characteristic frequency [rad/s] = largest nonzero |pole| or |zero| of the I/O pair's model.
switch io
    case 'X/F', subs = {'free'};
    case 'X/Ym', subs = {'engaged'};
    case 'X/Ym_caseC', subs = {'caseC'};
    case {'Omega/U', 'Theta/U'}, subs = {'motor'};
    case 'Ahat/Xdd', subs = {'accel'};
    case 'Vf/Va', subs = {'rc'};
    case 'Vf/Xdd', subs = {'accel', 'rc'};
    otherwise, subs = {};
end
wc = 1;
m = 0;
for i = 1:numel(subs)
    pz = poles_zeros(p, subs{i});
    v = abs([pz.poles(:); pz.zeros(:)]);
    v = v(v > 0);
    if ~isempty(v), m = max(m, max(v)); end
end
if m > 0, wc = m; end
end

function s = dispScale(io)
%DISPSCALE  Factor from the SI magnitude of frf_theory to the displayed unit (X/F shown in mm/N).
if strcmp(io, 'X/F')
    s = unit_conv(1, 'm/N', 'mm/N');
else
    s = 1;
end
end

function u = dispUnits(io, units)
switch io
    case 'X/F', u = 'mm/N';
    case {'X/Ym', 'X/Ym_caseC'}, u = 'mm/mm';
    case 'normalized', u = '-';
    otherwise, u = units;
end
end
