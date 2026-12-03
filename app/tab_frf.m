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
%                           "Use data point" and "Data points" are ticked.
%     api.select(f)         same as selectFrequency but the number is in Hz ('normalized': r)
%     api.click(x)          what a click on either curve calls (x = x-coordinate [Hz or r]; nearest curve point)
%     api.setSimFactors(v)  frequencies of the optional simulation points as multiples of the characteristic
%                           frequency (default [0.4 0.7 1 1.4 2.5]); tests use two values to stay fast
%     api.state()           struct of the current readout (numbers and text) for tests and export
%     api.handles()         struct of handles: ax_mag, ax_phase, line_mag, line_phase, mark_mag, mark_phase, ui
%
%   What the tab shows
%     - I/O pair dropdown. The INPUT is named in every item (rule 8): X/F (mm/N), X/Ym (mm/mm),
%       X/Ym Case C [EXT], normalized prototype, Omega/U and Theta/U (motor), Ahat/Xdd, Vf/Va,
%       Vf/Xdd and X/U (no PWM data: shows "not available" and plots nothing).
%     - Magnitude (log-log, units in the label) and phase (deg) of the THEORY curve from frf_theory
%       with the parameters of the current controls (app.buildParams; app.p if that fails).
%     - Optional simulation points (frf_by_simulation; only for the ioTypes it supports).
%     - Data points ONLY for the matching I/O: TA X/Ym (lab2_xym_points) for X/Ym and X/Ym Case C,
%       TA X/F summary (load_lab2_summary('XF')) for X/F, labelled source_label('TA_SIM'). The X/F data
%       were produced with the TA's own cart (m 1, k 80, c 4), which is named in the legend.
%     - Select a point by clicking the theory curve (ButtonDownFcn, nearest frequency) or with the frequency spinner.
%       Markers on both axes show the selection. With "use data point" ticked and the selection within
%       5 % of a data frequency, the selection snaps to it and the readout comes from the DATA.
%     - Readout: f, w, |H|, normalized M, phi, a, 1-a, wn_est, zeta_est, validity note and the
%       likely-order hypothesis with evidence. All identification numbers come from pointwise_id and
%       order_hypothesis; this file holds no equations (CLAUDE.md rule 5).
%
%   Functions called (all in analysis/): frf_theory, frf_by_simulation, pointwise_id, order_hypothesis,
%   poles_zeros (only to size the frequency grid and seed the prototype zeta), lab2_xym_points,
%   load_lab2_summary, source_label, unit_conv; oscar_params for the TA data's reference DC gain.
%   Failures of any loader or function are shown as "not available: <reason>", never as an error.
%
%   States / ODEs: none here. Units: frequencies in Hz in the controls (rad/s in the readout);
%   magnitudes in the units printed on the axis (X/F in mm/N, as the TA data).
%   Source: IMPLEMENTATION_PLAN.md §11.1-11.3 (S6.5, verify: select w = wn on the prototype gives
%   phi = -90 deg and zeta_est = 1/(2M)); handout §7; CLAUDE.md rules 5-8.

C = struct('model', [0 0.45 0.74], 'sim', [0.47 0.67 0.19], 'data', [0.85 0.33 0.10], 'sel', [0.49 0.18 0.56]);

items = { ...
    'X/F: force F → cart x (mm/N)', 'X/F'; ...
    'X/Ym: motor-side ym → cart x (mm/mm)', 'X/Ym'; ...
    'X/Ym Case C [EXT]: ym → cart x (mm/mm)', 'X/Ym_caseC'; ...
    'Normalized prototype 1/(1 - r^2 + j2ζr)', 'normalized'; ...
    'Omega/U: motor command u → shaft speed', 'Omega/U'; ...
    'Theta/U: motor command u → shaft angle', 'Theta/U'; ...
    'Ahat/Xdd: true accel → accelerometer reading', 'Ahat/Xdd'; ...
    'Vf/Va: RC filter input → output', 'Vf/Va'; ...
    'Vf/Xdd: true accel → filtered voltage (sensor chain)', 'Vf/Xdd'; ...
    'X/U (PWM → x): not available, no PWM data', 'X/U'};

NA_XU = 'not available: no PWM data in the TA simulation adaptation';
HINT = 'Click the theory curve (either plot) or type a frequency.';

% ---- state shared by the nested callbacks ----
S = struct('io', 'X/F', 'p', [], 'F', [], 'sim', [], 'data', [], 'x', [], 'zetaEdited', false, ...
    'dataCache', struct(), 'st', struct(), 'useData', false, 'dIdx', [], 'orderLines', {{}}, ...
    'dataMsg', '', 'simFactors', [0.4 0.7 1 1.4 2.5]);

% ---- layout ----
g = uigridlayout(parentTab, [3 1], 'RowHeight', {64, '1x', 250}, 'Padding', [8 6 8 6], 'RowSpacing', 6);

% row 1: controls (two lines). Every component gets an explicit row/column (no reliance on auto-placement).
gc = uigridlayout(g, [2 8], 'Padding', 0, 'RowSpacing', 4, 'ColumnSpacing', 8, ...
    'ColumnWidth', {70, 330, 70, 90, 190, 190, 190, '1x'});
place(uilabel(gc, 'Text', 'I/O pair', 'FontWeight', 'bold'), 1, 1);
ui.io = uidropdown(gc, 'Items', items(:, 1)', 'ItemsData', items(:, 2)', 'Value', 'X/F');
place(ui.io, 1, 2);
ui.zetaLbl = uilabel(gc, 'Text', 'ζ (prototype)', 'HorizontalAlignment', 'right');
place(ui.zetaLbl, 1, 3);
ui.zeta = uieditfield(gc, 'numeric', 'Value', 0.2, 'Limits', [0 20], 'LowerLimitInclusive', 'on');
place(ui.zeta, 1, 4);
ui.sim = uicheckbox(gc, 'Text', 'Simulation points (sine runs)', 'Value', false);
place(ui.sim, 1, 5);
ui.dat = uicheckbox(gc, 'Text', 'Data points (matching I/O)', 'Value', true);
place(ui.dat, 1, 6);
ui.useDat = uicheckbox(gc, 'Text', 'Use data point for readout', 'Value', true);
place(ui.useDat, 1, 7);
ui.refresh = uibutton(gc, 'Text', 'Refresh from controls');
place(ui.refresh, 1, 8);
place(uilabel(gc, 'Text', 'Select f', 'FontWeight', 'bold'), 2, 1);
ui.f = uispinner(gc, 'Value', 1, 'Step', 0.1, 'Limits', [1e-4 1e5], 'RoundFractionalValues', 'off', ...
    'ValueDisplayFormat', '%.4g');
place(ui.f, 2, 2);
ui.fUnit = uilabel(gc, 'Text', 'Hz');
place(ui.fUnit, 2, 3);
ui.hint = uilabel(gc, 'Text', HINT, 'FontAngle', 'italic');
place(ui.hint, 2, [4 8]);

% row 2: axes
ga = uigridlayout(g, [2 1], 'Padding', 0, 'RowSpacing', 2);
ax_mag = uiaxes(ga); ax_phase = uiaxes(ga);
for ax = [ax_mag ax_phase]
    ax.XScale = 'log'; ax.XGrid = 'on'; ax.YGrid = 'on'; ax.Box = 'on'; hold(ax, 'on');
    try, disableDefaultInteractivity(ax); catch, end      % pan/zoom would swallow the click
    try, ax.Toolbar.Visible = 'off'; catch, end
    ax.HitTest = 'on'; ax.PickableParts = 'all';
end
ax_mag.YScale = 'log';
ax_mag.XTickLabel = {};

% row 3: readout (below the graphs)
gr = uigridlayout(g, [1 2], 'Padding', 0, 'ColumnWidth', {540, '1x'}, 'ColumnSpacing', 8);
pl = uipanel(gr, 'Title', 'Selected point readout');
gl = uigridlayout(pl, [7 4], 'Padding', [6 4 6 4], 'RowSpacing', 2, 'ColumnSpacing', 6, ...
    'ColumnWidth', {96, '1x', 96, '1x'}, 'RowHeight', {20, 20, 20, 20, 36, 36, '1x'});
names = {'f (Hz)', 'f', 1, 1; 'ω (rad/s)', 'w', 1, 3; '|H| (units)', 'mag', 2, 1; 'M = |H|/|H0|', 'M', 2, 3; ...
    'φ (deg)', 'phi', 3, 1; 'a = cos φ / M', 'a', 3, 3; '1 − a', 'oma', 4, 1; 'ωn_est (rad/s)', 'wn', 4, 3};
for i = 1:size(names, 1)
    place(uilabel(gl, 'Text', names{i, 1}, 'FontWeight', 'bold', 'FontSize', 11), names{i, 3}, names{i, 4});
    ui.(['ro_' names{i, 2}]) = uilabel(gl, 'Text', '-', 'FontSize', 11);
    place(ui.(['ro_' names{i, 2}]), names{i, 3}, names{i, 4} + 1);
end
wide = {'ζ_est', 'zeta', 5; 'source', 'src', 6};
for i = 1:size(wide, 1)
    place(uilabel(gl, 'Text', wide{i, 1}, 'FontWeight', 'bold', 'FontSize', 11), wide{i, 3}, 1);
    ui.(['ro_' wide{i, 2}]) = uilabel(gl, 'Text', '-', 'FontSize', 11, 'WordWrap', 'on');
    place(ui.(['ro_' wide{i, 2}]), wide{i, 3}, [2 4]);
end
ui.note = uitextarea(gl, 'Editable', 'off', 'FontSize', 11, 'Value', {''});
place(ui.note, 7, [1 4]);
ptxt = uipanel(gr, 'Title', 'Likely order (hypothesis, with limits) and validity');
gt = uigridlayout(ptxt, [1 1], 'Padding', 4);
ui.order = uitextarea(gt, 'Editable', 'off', 'FontSize', 11, 'Value', {''});

ui.refresh.ButtonPushedFcn = @(~, ~) redraw();
ui.io.ValueChangedFcn = @onIo;
ui.zeta.ValueChangedFcn = @(~, ~) onZeta();
ui.sim.ValueChangedFcn = @(~, ~) redraw();
ui.dat.ValueChangedFcn = @(~, ~) redraw();
ui.useDat.ValueChangedFcn = @(~, ~) select(ui.f.Value);
ui.f.ValueChangedFcn = @(~, ~) select(ui.f.Value);
ax_mag.ButtonDownFcn = @onAxisClick;
ax_phase.ButtonDownFcn = @onAxisClick;

h = struct('ax_mag', ax_mag, 'ax_phase', ax_phase, 'line_mag', [], 'line_phase', [], ...
    'mark_mag', [], 'mark_phase', [], 'ui', ui);
api = struct('update', @redraw, 'select', @select, 'selectFrequency', @selectFrequency, ...
    'selectIo', @selectIo, 'click', @click, 'setSimFactors', @setSimFactors, 'state', @getState, ...
    'handles', @getHandles);
redraw();

% =============================================================== callbacks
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
            try, x = ancestor(src, 'axes').CurrentPoint(1, 1); catch, end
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
    end

    function doRedraw()
        S.io = char(ui.io.Value);
        isNorm = strcmp(S.io, 'normalized');
        ui.zeta.Visible = isNorm; ui.zetaLbl.Visible = isNorm;
        if isNorm, ui.fUnit.Text = 'r = ω/ωn'; else, ui.fUnit.Text = 'Hz'; end
        S.p = currentParams();
        if isNorm && ~S.zetaEdited
            try
                if isfield(S.p, 'engaged') && S.p.engaged, sub = 'engaged'; else, sub = 'free'; end
                z = poles_zeros(S.p, sub).zeta(1);
                if isfinite(z) && z >= 0, ui.zeta.Value = min(z, 20); end
            catch
            end
        end
        cla(ax_mag); cla(ax_phase);
        S.F = []; S.sim = []; S.data = []; S.dataMsg = '';
        hold(ax_mag, 'on'); hold(ax_phase, 'on');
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
        if ~ui.sim.Value || strcmp(S.io, 'normalized'), return, end
        try
            wc = charFreq(S.p, S.io);
            fl = unit_conv(wc, 'rad/s', 'Hz') * S.simFactors;
            fs = frf_by_simulation(S.p, S.io, fl);
            S.sim = struct('x', fs.f, 'mag', fs.mag*S.F.scale, 'phase', fs.phase_deg, 'label', fs.label);
        catch ME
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
                        H0 = frf_theory(oscar_params('ta_engaged_required'), 1, 'X/Ym').H0;
                        S.dataCache.xym = struct('D', D, 'H0', H0);
                    end
                    D = S.dataCache.xym.D;
                    S.data = struct('x', D.f_Hz, 'w', D.w_rad_s, 'mag', D.gain_mm_per_mm, 'phase', D.phase_deg, ...
                        'H', D.H, 'H0', S.dataCache.xym.H0, 'label', D.label, ...
                        'legend', sprintf('%s: X/Ym Case C sweep', source_label('TA_SIM')), ...
                        'note', 'TA X/Ym Case C sweep');
                case 'X/F'
                    if ~isfield(S.dataCache, 'xf')
                        SF = load_lab2_summary('XF');
                        pp = SF.params;
                        pTa = oscar_params('ta_partA_c4', 'm', pp.m_kg, 'k0', pp.k_N_m, 'c0', pp.c_N_s_m);
                        S.dataCache.xf = struct('SF', SF, 'H0', frf_theory(pTa, 1, 'X/F').H0);
                    end
                    SF = S.dataCache.xf.SF; pp = SF.params;
                    S.data = struct('x', SF.f_Hz, 'w', SF.w_rad_s, 'mag', SF.gain_mm_per_N, 'phase', SF.phase_deg, ...
                        'H', SF.gain_m_per_N .* exp(1i*unit_conv(SF.phase_deg, 'deg', 'rad')), ...
                        'H0', S.dataCache.xf.H0, 'label', SF.label, ...
                        'legend', sprintf('%s: X/F summary, TA cart m %g, k %g, c %g', source_label('TA_SIM'), ...
                            pp.m_kg, pp.k_N_m, pp.c_N_s_m), ...
                        'note', sprintf('TA X/F force sweep with the TA cart (m %g kg, k %g N/m, c %g N*s/m)', ...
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
        S.x = []; S.F = []; S.sim = []; S.data = [];
        cla(ax_mag); cla(ax_phase);
        title(ax_mag, [io ':  ' reason], 'FontSize', 11, 'Interpreter', 'none');
        ylabel(ax_mag, sprintf('|%s|', io), 'Interpreter', 'none');
        ylabel(ax_phase, 'phase (deg)'); xlabel(ax_phase, 'frequency f (Hz)');
        legend(ax_mag, 'off');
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
        setRo('f', '-'); setRo('w', '-'); setRo('mag', '-'); setRo('M', '-'); setRo('phi', '-');
        setRo('a', '-'); setRo('oma', '-'); setRo('wn', '-');
        ui.ro_zeta.Text = reason;
        ui.ro_src.Text = '-';
        ui.note.Value = {note};
        ui.order.Value = {reason};
        S.orderLines = {reason};
        ui.hint.Text = HINT;
        h.line_mag = []; h.line_phase = []; h.mark_mag = []; h.mark_phase = [];
    end

    function drawCurves()
        F = S.F; io = S.io;
        isNorm = strcmp(io, 'normalized');
        lbl = sprintf('theory (%s): %s', source_label('MODEL'), theoryTag());
        h.line_mag = plot(ax_mag, F.x, F.magDisp, '-', 'Color', C.model, 'LineWidth', 1.8, 'DisplayName', lbl, ...
            'HitTest', 'on', 'PickableParts', 'visible', 'ButtonDownFcn', @onAxisClick);
        h.line_phase = plot(ax_phase, F.x, F.phase_deg, '-', 'Color', C.model, 'LineWidth', 1.8, ...
            'HandleVisibility', 'off', 'HitTest', 'on', 'PickableParts', 'visible', 'ButtonDownFcn', @onAxisClick);
        if ~isempty(S.sim)
            plot(ax_mag, S.sim.x, S.sim.mag, 's', 'Color', C.sim, 'MarkerFaceColor', C.sim, 'MarkerSize', 7, ...
                'DisplayName', sprintf('%s (simulated sine runs)', source_label('MODEL')), 'PickableParts', 'none');
            plot(ax_phase, S.sim.x, S.sim.phase, 's', 'Color', C.sim, 'MarkerFaceColor', C.sim, 'MarkerSize', 7, ...
                'HandleVisibility', 'off', 'PickableParts', 'none');
        end
        if ~isempty(S.data)
            plot(ax_mag, S.data.x, S.data.mag, 'd', 'Color', C.data, 'MarkerFaceColor', C.data, 'MarkerSize', 7, ...
                'DisplayName', S.data.legend, 'PickableParts', 'none');
            plot(ax_phase, S.data.x, S.data.phase, 'd', 'Color', C.data, 'MarkerFaceColor', C.data, 'MarkerSize', 7, ...
                'HandleVisibility', 'off', 'PickableParts', 'none');
        end
        h.mark_mag = plot(ax_mag, NaN, NaN, 'o', 'Color', C.sel, 'LineWidth', 2, 'MarkerSize', 13, ...
            'DisplayName', 'selected point', 'PickableParts', 'none');
        h.mark_phase = plot(ax_phase, NaN, NaN, 'o', 'Color', C.sel, 'LineWidth', 2, 'MarkerSize', 13, ...
            'HandleVisibility', 'off', 'PickableParts', 'none');
        if isNorm
            xlabel(ax_phase, 'frequency ratio r = ω/ω_n');
            ylabel(ax_mag, '|H| = |1/(1 - r^2 + j2ζr)| (dimensionless)');
        else
            xlabel(ax_phase, 'frequency f (Hz)');
            ylabel(ax_mag, sprintf('|%s| (%s)', io, F.unitsDisp), 'Interpreter', 'none');
        end
        ylabel(ax_phase, 'phase of output rel. to input (deg)');
        title(ax_mag, sprintf('%s   |   input: %s   |   output: %s', io, F.input_name, F.output_name), ...
            'FontSize', 10, 'Interpreter', 'none');
        legend(ax_mag, 'Location', 'southwest', 'FontSize', 9, 'Interpreter', 'none');
        % data may lie outside the theory range: widen
        allx = F.x(:);
        if ~isempty(S.data), allx = [allx; S.data.x(:)]; end
        xlim(ax_mag, [min(allx) max(allx)]); xlim(ax_phase, [min(allx) max(allx)]);
        if isempty(S.dataMsg), ui.hint.Text = HINT; else, ui.hint.Text = [HINT '  ' S.dataMsg]; end
    end

    function t = theoryTag()
        p = S.p; io = S.io;
        if isempty(p), t = ''; return, end
        nm = '';
        if isfield(p, 'name'), nm = p.name; end
        switch io
            case 'normalized', t = sprintf('ζ = %.4g', ui.zeta.Value);
            case 'X/F', t = sprintf('%s: m %.3g, k0 %.3g, c0 %.3g', nm, p.m, p.k0, p.c0);
            case 'X/Ym'
                t = sprintf('%s: m %.3g, k0 %.3g, c0 %.3g, kc %.3g', nm, p.m, p.k0, p.c0, p.kc);
            case 'X/Ym_caseC'
                t = sprintf('%s: m %.3g, k0 %.3g, c0 %.3g, kc %.3g, cm %.3g', nm, p.m, p.k0, p.c0, p.kc, p.cm);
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
            for key = {'f', 'w', 'mag', 'M', 'phi', 'a', 'oma', 'wn'}, setRo(key{1}, '-'); end
            ui.ro_zeta.Text = reason; ui.ro_src.Text = '-';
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
            srcTxt = sprintf('%s  (theory curve, %s)', source_label('MODEL'), theoryTag());
        end
        pw = pointwise_id(Hs, w, H0, io);
        st = struct('ioType', io, 'available', true, 'fromData', useData, 'f_Hz', f, 'w', w, ...
            'H', Hs, 'mag', magDisp, 'units', S.F.unitsDisp, 'M', pw.M, 'phi_deg', pw.phi_deg, 'a', pw.a, ...
            'one_minus_a', pw.one_minus_a, 'wn', pw.wn, 'zeta', pw.zeta, 'identifiable', pw.identifiable, ...
            'reason', pw.reason{1}, 'valid', pw.valid, 'validity_note', pw.validity_note, 'pw', pw, ...
            'x', x, 'source', srcTxt);
        % wn, zeta text
        if pw.identifiable
            wnTxt = sprintf('%.5g', pw.wn);
            zTxt = sprintf('%.5g', pw.zeta);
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
            setRo('w', sprintf('r = %.6g', w));
            if pw.identifiable, wnTxt = sprintf('%.5g (in units of ωn)', pw.wn); end
        else
            setRo('f', sprintf('%.5g', f));
            setRo('w', sprintf('%.5g', w));
        end
        setRo('mag', sprintf('%.5g %s', magDisp, S.F.unitsDisp));
        if noH0
            setRo('M', 'n/a (no finite DC gain)'); setRo('a', 'n/a'); setRo('oma', 'n/a');
        else
            setRo('M', sprintf('%.5g', pw.M));
            setRo('a', sprintf('%.5g', pw.a));
            setRo('oma', sprintf('%.5g', pw.one_minus_a));
        end
        setRo('phi', sprintf('%.5g', pw.phi_deg));
        setRo('wn', wnTxt);
        ui.ro_zeta.Text = zTxt;
        ui.ro_src.Text = srcTxt;
        st.wn_text = wnTxt; st.zeta_text = zTxt;
        S.st = st;
        note = sprintf('Validity: %s', validityLine(pw));
        if useData && strcmp(io, 'X/Ym')
            note = [note ' CAUTION: the TA data are Case C (cm > 0) but the required X/Ym model has cm = 0, so this ' ...
                'estimate treats Case C data as the required model (tests/demo_cp3.m); use X/Ym Case C for the honest label.'];
        end
        ui.note.Value = {note};
        % markers
        if useData
            yph = S.data.phase(S.dIdx);
        else
            yph = pw.phi_deg;
        end
        set(h.mark_mag, 'XData', x, 'YData', magDisp);
        set(h.mark_phase, 'XData', x, 'YData', yph);
        updateOrder();
    end

    function s = validityLine(pw)
        if pw.valid
            s = 'the pair is the normalized 2nd-order prototype, so the pointwise formulas apply (check 1 - a > 0).';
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
function place(c, row, col)
%PLACE  Put a uicomponent at an explicit grid row/column (scalar or [first last]).
c.Layout.Row = row;
c.Layout.Column = col;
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
