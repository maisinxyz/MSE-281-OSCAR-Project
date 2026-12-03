classdef OscarTwinApp < handle
%OSCARTWINAPP  OSCAR 7 Digital Twin — MSE 281. Programmatic uifigure GUI (plan Phase 6, §11).
%   app = OscarTwinApp();                      open the app
%   app = OscarTwinApp('Visible', 'off');      build it hidden (tests, screenshots); no animation
%
%   The GUI only CALLS the project functions (CLAUDE.md rule 5): parameters come from
%   oscar_params, inputs from make_input, every simulation from oscar_simulate (ode45),
%   FRFs/poles/identification from analysis/. No equations or ODEs live in this file.
%
%   Tabs: 1 Digital Twin (built here), 2 Time Response, 3 Frequency Response, 4 s-Plane,
%   5 System Identification, 6 Experimental Data. Tabs 2-6 are plug-ins in app/tab_*.m:
%       api = tab_<name>(app, parentTab)    builds the tab, returns a struct with
%       api.update()                        called after every Run / Reset / data change
%   A missing plug-in file shows a placeholder, so the app always opens.
%
%   Public state other tabs may read: p (params of the last run), in (input), res (result of
%   oscar_simulate), opts, subsystem, held (struct array of held runs: res, p, desc),
%   data (cell array of imported dataset structs), presetName.
%   Public methods: run(), stop(), reset(), holdCurrent(), clearHeld(), addData(ds),
%   setStatus(msg), refreshTabs(), buildParams() (params from the controls, no run).
%
%   Units in the controls are the ones printed next to each field (mm, kΩ, µF, ...);
%   conversion to SI happens in buildParams/buildInput via unit_conv.
%   Source: handout §8.4; IMPLEMENTATION_PLAN.md §11.

    properties
        UIFigure                    % main figure
        TabGroup
        Tab = struct()              % tab handles: twin, time, frf, splane, ident, data
        TabApi = struct()           % plug-in APIs (fields as Tab, except twin)
        UI = struct()               % Digital Twin controls and displays
        p = []                      % params used by the last run
        in = []                     % input used by the last run
        res = []                    % last oscar_simulate result
        opts = []                   % last oscar_simulate opts
        subsystem = 'cart'          % oscar_simulate subsystem of the last run
        presetName = 'oscar7_1200g_medium'
        held = struct('res', {}, 'p', {}, 'desc', {})   % runs kept for comparison (S6.4)
        data = {}                   % imported datasets (S6.8)
        animate = true              % false when built hidden
        lastError = []              % MException of the last failed run (for tests)
    end

    properties (Access = private)
        stopFlag = false
        drawH = []
        presetP = []                % oscar_params(preset) as loaded, to detect user edits
    end

    properties (Constant)
        Presets = {'oscar7_1200g_medium', 'oscar7_600g_small', 'oscar7_800g_small', 'oscar7_1200g_small', ...
            'ta_engaged_required', 'ta_caseC', 'ta_partA_c4', 'ta_partA_c20', ...
            'demo_underdamped', 'demo_critical', 'demo_overdamped', 'illustrative_appendixA'}
        Subsystems = {'Cart (OSCAR)', 'Full twin (cart + accelerometer + RC)', 'DC motor alone', ...
            'Accelerometer alone', 'RC filter alone'}
        SubsystemKeys = {'cart', 'full', 'motor', 'accel_only', 'rc_only'}
    end

    methods
        function app = OscarTwinApp(varargin)
            ip = inputParser;
            ip.addParameter('Visible', 'on');
            ip.parse(varargin{:});
            vis = char(ip.Results.Visible);
            app.animate = strcmpi(vis, 'on');
            startup_oscar();
            app.UIFigure = uifigure('Name', 'OSCAR 7 Digital Twin — MSE 281', 'Visible', 'off', ...
                'Position', [60 60 1360 820]);
            try theme(app.UIFigure, 'light'); catch, end     % same look as the report figures
            g = uigridlayout(app.UIFigure, [1 1], 'Padding', 0);
            app.TabGroup = uitabgroup(g);
            names = {'twin', 'Digital Twin'; 'time', 'Time Response'; 'frf', 'Frequency Response'; ...
                'splane', 's-Plane'; 'ident', 'System Identification'; 'data', 'Experimental Data'};
            for i = 1:size(names, 1)
                app.Tab.(names{i, 1}) = uitab(app.TabGroup, 'Title', names{i, 2});
            end
            app.buildTwinTab();
            plug = {'time', 'tab_time', 'S6.4'; 'frf', 'tab_frf', 'S6.5'; 'splane', 'tab_splane', 'S6.6'; ...
                'ident', 'tab_ident', 'S6.7'; 'data', 'tab_data', 'S6.8'};
            for i = 1:size(plug, 1)
                app.TabApi.(plug{i, 1}) = app.buildPlugin(plug{i, 2}, app.Tab.(plug{i, 1}), plug{i, 3});
            end
            app.loadPreset(app.presetName);
            app.refreshTabs();                  % tabs draw the default preset once at start (plug-ins were built before loadPreset)
            app.UIFigure.CloseRequestFcn = @(~, ~) app.delete();
            app.UIFigure.Visible = vis;
        end

        function delete(app)
            app.stopFlag = true;
            if ~isempty(app.UIFigure) && isvalid(app.UIFigure)
                delete(app.UIFigure);
            end
        end

        % ------------------------------------------------------------------ run
        function ok = run(app)
            %RUN  Read the controls, simulate with oscar_simulate, update displays and tabs.
            ok = false;
            app.lastError = [];
            app.stopFlag = false;
            try
                [pp, warnTxt] = app.buildParams();
                key = app.currentSubsystemKey();
                if strcmp(key, 'cart') || strcmp(key, 'full')
                    pp.engaged = app.UI.engaged.Value == "Engaged";
                end
                inp = app.buildInput(pp, key);
                o = struct('subsystem', key, 'dt', app.outputStep(key, inp));
                r = oscar_simulate(pp, inp, [0 app.UI.dur.Value], o);
            catch ME
                app.lastError = ME;
                app.setStatus(['Run failed: ' ME.message]);
                if app.animate, uialert(app.UIFigure, ME.message, 'Run failed'); end
                return
            end
            app.p = pp; app.in = inp; app.res = r; app.opts = o; app.subsystem = key;
            msg = sprintf('Ran %s: %s, %g s, ode45 %d steps', app.UI.subsystem.Value, inp.desc, ...
                app.UI.dur.Value, r.nsteps);
            if ~isempty(r.c_eq) && pp.fric.on && strcmp(pp.fric.model, 'eqviscous')
                msg = sprintf('%s; c_eq = %.4g N·s/m', msg, r.c_eq);
                app.UI.ceq.Text = sprintf('c_eq = %.4g N·s/m (from last run)', r.c_eq);
            end
            if ~isempty(warnTxt), msg = [msg '.  WARNING: ' warnTxt]; end
            app.setStatus(msg);
            app.updateBanner();
            app.plotTwinTrace();
            app.refreshTabs();
            app.playAnimation();
            ok = true;
        end

        function stop(app)
            app.stopFlag = true;
            app.setStatus('Stopped.');
        end

        function reset(app)
            app.stopFlag = true;
            app.res = []; app.in = []; app.held = app.held([]);
            app.loadPreset(app.UI.preset.Value);
            cla(app.UI.traceAx);
            app.drawH = draw_oscar(app.UI.animAx, [], 0, 0, app.UI.engaged.Value == "Engaged", 1);
            app.showReadouts([]);
            app.setStatus('Reset: parameters reloaded from the preset; results and held runs cleared.');
            app.refreshTabs();
        end

        function holdCurrent(app)
            if isempty(app.res), app.setStatus('Nothing to hold: run first.'); return; end
            app.held(end + 1) = struct('res', app.res, 'p', app.p, 'desc', app.in.desc);
            app.setStatus(sprintf('Held run %d (%s) for comparison.', numel(app.held), app.in.desc));
            app.refreshTabs();
        end

        function clearHeld(app)
            app.held = app.held([]);
            app.refreshTabs();
        end

        function addData(app, ds)
            app.data{end + 1} = ds;
            app.refreshTabs();
        end

        function setStatus(app, msg)
            if isfield(app.UI, 'status') && isvalid(app.UI.status)
                app.UI.status.Text = msg;
            end
        end

        function refreshTabs(app)
            f = fieldnames(app.TabApi);
            for i = 1:numel(f)
                api = app.TabApi.(f{i});
                if isstruct(api) && isfield(api, 'update') && isa(api.update, 'function_handle')
                    try
                        api.update();
                    catch ME
                        app.setStatus(sprintf('Tab "%s" update failed: %s', f{i}, ME.message));
                    end
                end
            end
        end

        function [pp, warnTxt] = buildParams(app)
            %BUILDPARAMS  oscar_params(preset, overrides) from the controls. Only fields the user
            %   changed are overridden, so every untouched value keeps its source string.
            U = app.UI;
            vals = { ...
                'm', U.m.Value; 'k0', U.k0.Value; 'c0', U.c0.Value; 'kc', U.kc.Value; 'cm', U.cm.Value; ...
                'acc.wa', U.wa.Value; 'acc.za', U.za.Value; ...
                'rc.R', unit_conv(U.R.Value, 'kohm', 'ohm'); 'rc.C', unit_conv(U.C.Value, 'uF', 'F'); ...
                'mot.tau', U.tau.Value; 'mot.K', U.K.Value; ...
                'fric.Fc', U.Fc.Value};
            args = {};
            for i = 1:size(vals, 1)
                ref = getpath(app.presetP, vals{i, 1});
                if abs(vals{i, 2} - ref) > 1e-9*max(1, abs(ref))
                    args(end + 1:end + 2) = {vals{i, 1}, vals{i, 2}}; %#ok<AGROW>
                end
            end
            if U.fricOn.Value ~= app.presetP.fric.on, args(end + 1:end + 2) = {'fric.on', U.fricOn.Value}; end
            if U.caseC.Value ~= app.presetP.caseC, args(end + 1:end + 2) = {'caseC', U.caseC.Value}; end
            pp = oscar_params(U.preset.Value, args{:});
            models = {'eqviscous', 'coulomb_stick', 'coulomb_tanh'};
            pp.fric.model = models{strcmp(U.fricModel.Items, U.fricModel.Value)};
            warnTxt = '';
            if pp.fric.on && startsWith(U.preset.Value, 'oscar7')
                warnTxt = ['friction ON with an OSCAR 7 preset: its c0 is the Lab 1 equivalent viscous value, ' ...
                    'which already contains friction (D9), so damping is double counted'];
            end
            if pp.caseC && ~app.UI.caseC.Enable
                pp.caseC = false;
            end
        end
    end

    % =====================================================================
    methods (Access = private)
        function buildTwinTab(app)
            t = app.Tab.twin;
            g = uigridlayout(t, [1 2], 'ColumnWidth', {390, '1x'}, 'Padding', 6);
            % ---------------- left: controls (scrollable) ----------------
            pan = uipanel(g, 'Title', 'Inputs, subsystem and parameters', 'Scrollable', 'on');
            rows = repmat({'fit'}, 1, 40);
            c = uigridlayout(pan, [numel(rows) 3], 'RowHeight', rows, 'ColumnWidth', {130, '1x', 70}, ...
                'RowSpacing', 4, 'Scrollable', 'on');
            r = 0;
            function lbl = head(txt)
                r = r + 1;
                lbl = uilabel(c, 'Text', txt, 'FontWeight', 'bold');
                lbl.Layout.Row = r; lbl.Layout.Column = [1 3];
            end
            function [f, u] = numrow(txt, val, lim, unitTxt, tip)
                r = r + 1;
                l = uilabel(c, 'Text', txt); l.Layout.Row = r; l.Layout.Column = 1;
                f = uieditfield(c, 'numeric', 'Value', val, 'Limits', lim, 'Tooltip', tip, ...
                    'ValueDisplayFormat', '%.6g');
                f.Layout.Row = r; f.Layout.Column = 2;
                u = uilabel(c, 'Text', unitTxt); u.Layout.Row = r; u.Layout.Column = 3;
            end
            function d = droprow(txt, items, val)
                r = r + 1;
                l = uilabel(c, 'Text', txt); l.Layout.Row = r; l.Layout.Column = 1;
                d = uidropdown(c, 'Items', items, 'Value', val);
                d.Layout.Row = r; d.Layout.Column = [2 3];
            end

            head('Subsystem and configuration');
            app.UI.subsystem = droprow('Subsystem', app.Subsystems, app.Subsystems{1});
            app.UI.preset = droprow('Preset', app.Presets, app.presetName);
            r = r + 1;
            l = uilabel(c, 'Text', 'Motor / cable'); l.Layout.Row = r; l.Layout.Column = 1;
            app.UI.engaged = uiswitch(c, 'slider', 'Items', {'Disengaged', 'Engaged'}, 'Value', 'Disengaged');
            app.UI.engaged.Layout.Row = r; app.UI.engaged.Layout.Column = [2 3];
            r = r + 1;
            app.UI.caseC = uicheckbox(c, 'Text', 'Case C extension (cable damping cm) [EXT]');
            app.UI.caseC.Layout.Row = r; app.UI.caseC.Layout.Column = [1 3];

            head('Input');
            app.UI.input = droprow('Input type', {'Free release'}, 'Free release');
            [app.UI.amp, app.UI.ampUnit] = numrow('Amplitude', 10, [-1e4 1e4], 'mm', 'step size or sine amplitude');
            app.UI.freq = numrow('Frequency', 1.42, [0.001 2000], 'Hz', 'sine frequency');
            app.UI.ts = numrow('Step time', 0.1, [0 1000], 's', 'step onset');
            app.UI.x0 = numrow('x0', 20, [-500 500], 'mm', 'initial cart displacement');
            app.UI.v0 = numrow('v0', 0, [-1e4 1e4], 'mm/s', 'initial cart velocity');
            app.UI.dur = numrow('Duration', 3, [0.01 600], 's', 'simulated time span');

            head('Cart parameters');
            app.UI.m = numrow('m', 1, [0.01 100], 'kg', 'moving mass (cart + load)');
            app.UI.k0 = numrow('k0', 100, [0 1e6], 'N/m', 'wall spring(s)');
            app.UI.c0 = numrow('c0', 1, [0 1e5], 'N·s/m', 'viscous damping to ground');
            app.UI.kc = numrow('kc', 0, [0 1e6], 'N/m', 'coupling stiffness (engaged)');
            app.UI.cm = numrow('cm', 0, [0 1e4], 'N·s/m', 'cable damping, Case C only [EXT]');

            head('Friction');
            r = r + 1;
            app.UI.fricOn = uicheckbox(c, 'Text', 'Friction ON'); app.UI.fricOn.Layout.Row = r; app.UI.fricOn.Layout.Column = 1;
            app.UI.fricModel = uidropdown(c, 'Items', {'Equivalent viscous (required)', ...
                'Coulomb with sticking [EXT]', 'Smooth Coulomb (tanh) [EXT]'});
            app.UI.fricModel.Layout.Row = r; app.UI.fricModel.Layout.Column = [2 3];
            app.UI.Fc = numrow('Fc', 0.05, [0 1000], 'N', 'Coulomb friction force level');
            r = r + 1;
            app.UI.ceq = uilabel(c, 'Text', 'c_eq = (shown after Run, equivalent viscous)', 'FontAngle', 'italic');
            app.UI.ceq.Layout.Row = r; app.UI.ceq.Layout.Column = [1 3];

            head('Accelerometer and RC filter (ILLUSTRATIVE values)');
            app.UI.wa = numrow('ωa', 800, [1 1e6], 'rad/s', 'accelerometer natural frequency');
            app.UI.za = numrow('ζa', 0.02, [1e-4 10], '-', 'accelerometer damping ratio');
            app.UI.R = numrow('R', 10, [1e-4 1e6], 'kΩ', 'RC resistance');
            app.UI.C = numrow('C', 1, [1e-6 1e5], 'µF', 'RC capacitance');
            r = r + 1;
            app.UI.fc = uilabel(c, 'Text', 'fc = ', 'FontAngle', 'italic');
            app.UI.fc.Layout.Row = r; app.UI.fc.Layout.Column = [1 3];

            head('DC motor (ASSUMED values, D8)');
            app.UI.tau = numrow('τ', 0.05, [1e-5 100], 's', 'motor time constant');
            app.UI.K = numrow('K', 50, [0 1e6], 'rad/s per unit', 'motor gain');

            head('Damping demos (OSCAR 7 m, k0)');
            r = r + 1;
            bg = uigridlayout(c, [1 3], 'Padding', 0, 'ColumnSpacing', 4);
            bg.Layout.Row = r; bg.Layout.Column = [1 3];
            uibutton(bg, 'Text', 'Underdamped', 'ButtonPushedFcn', @(~, ~) app.dampingDemo('demo_underdamped'));
            uibutton(bg, 'Text', 'Critical', 'ButtonPushedFcn', @(~, ~) app.dampingDemo('demo_critical'));
            uibutton(bg, 'Text', 'Overdamped', 'ButtonPushedFcn', @(~, ~) app.dampingDemo('demo_overdamped'));

            % ---------------- right: buttons, animation, readouts, trace ----------------
            rg = uigridlayout(g, [6 1], 'RowHeight', {34, 26, '2x', 60, '1.3x', 24}, 'Padding', 0);
            bb = uigridlayout(rg, [1 6], 'Padding', 0, 'ColumnSpacing', 6);
            app.UI.run = uibutton(bb, 'Text', 'Run (Integrate)', 'FontWeight', 'bold', ...
                'BackgroundColor', [0.30 0.65 0.30], 'FontColor', 'w', 'ButtonPushedFcn', @(~, ~) app.run());
            uibutton(bb, 'Text', 'Stop', 'ButtonPushedFcn', @(~, ~) app.stop());
            uibutton(bb, 'Text', 'Reset', 'ButtonPushedFcn', @(~, ~) app.reset());
            uibutton(bb, 'Text', 'Hold for compare', 'ButtonPushedFcn', @(~, ~) app.holdCurrent());
            uibutton(bb, 'Text', 'Import lab data', 'ButtonPushedFcn', @(~, ~) app.gotoTab('data'));
            uibutton(bb, 'Text', 'Overlay data', 'ButtonPushedFcn', @(~, ~) app.gotoTab('time'));
            app.UI.banner = uilabel(rg, 'Text', 'Source: ', 'FontWeight', 'bold', 'WordWrap', 'on', ...
                'BackgroundColor', [1 0.96 0.80]);
            app.UI.animAx = uiaxes(rg);
            app.UI.animAx.Toolbar.Visible = 'off';
            disableDefaultInteractivity(app.UI.animAx);
            % digital displays
            dg = uigridlayout(rg, [2 6], 'Padding', [0 0 0 0], 'RowHeight', {18, 30}, 'RowSpacing', 0);
            names = {'t', 't (s)'; 'x', 'x (mm)'; 'xd', 'ẋ (mm/s)'; 'xdd', 'true ẍ (m/s²)'; ...
                'ahat', 'â (m/s²)'; 'vf', 'vf (V)'};
            for i = 1:size(names, 1)
                lb = uilabel(dg, 'Text', names{i, 2}, 'HorizontalAlignment', 'center', 'FontSize', 11);
                lb.Layout.Row = 1; lb.Layout.Column = i;
                v = uilabel(dg, 'Text', '—', 'HorizontalAlignment', 'center', 'FontSize', 20, ...
                    'FontName', 'Menlo', 'FontWeight', 'bold');
                v.Layout.Row = 2; v.Layout.Column = i;
                app.UI.(['ro_' names{i, 1}]) = v;
            end
            app.UI.traceAx = uiaxes(rg);
            app.UI.status = uilabel(rg, 'Text', 'Ready. Choose a subsystem and input, then Run.', ...
                'FontAngle', 'italic', 'BackgroundColor', [0.94 0.94 0.94]);

            % callbacks that change what is shown
            app.UI.subsystem.ValueChangedFcn = @(~, ~) app.syncControls();
            app.UI.engaged.ValueChangedFcn = @(~, ~) app.syncControls();
            app.UI.input.ValueChangedFcn = @(~, ~) app.syncControls();
            app.UI.preset.ValueChangedFcn = @(~, ~) app.loadPreset(app.UI.preset.Value);
            app.UI.R.ValueChangedFcn = @(~, ~) app.updateFc();
            app.UI.C.ValueChangedFcn = @(~, ~) app.updateFc();
            app.UI.fricOn.ValueChangedFcn = @(~, ~) app.syncControls();
        end

        function api = buildPlugin(app, fname, parent, step)
            if exist(fname, 'file') == 2
                try
                    api = feval(fname, app, parent);
                    return
                catch ME
                    msg = sprintf('Tab failed to build (%s): %s', fname, ME.message);
                end
            else
                msg = sprintf('This tab is built in plan step %s (app/%s.m).', step, fname);
            end
            g = uigridlayout(parent, [1 1]);
            uilabel(g, 'Text', msg, 'HorizontalAlignment', 'center', 'FontAngle', 'italic');
            api = struct('update', []);
        end

        function loadPreset(app, name)
            pp = oscar_params(name);
            app.presetP = pp;
            app.presetName = name;
            U = app.UI;
            U.preset.Value = name;
            U.m.Value = pp.m; U.k0.Value = pp.k0; U.c0.Value = pp.c0; U.kc.Value = pp.kc; U.cm.Value = pp.cm;
            U.caseC.Value = pp.caseC;
            U.fricOn.Value = pp.fric.on; U.Fc.Value = pp.fric.Fc;
            models = {'eqviscous', 'coulomb_stick', 'coulomb_tanh'};
            U.fricModel.Value = U.fricModel.Items{strcmp(models, pp.fric.model)};
            U.wa.Value = pp.acc.wa; U.za.Value = pp.acc.za;
            U.R.Value = unit_conv(pp.rc.R, 'ohm', 'kohm'); U.C.Value = unit_conv(pp.rc.C, 'F', 'uF');
            U.tau.Value = pp.mot.tau; U.K.Value = pp.mot.K;
            if pp.engaged, U.engaged.Value = 'Engaged'; else, U.engaged.Value = 'Disengaged'; end
            app.syncControls();
            app.updateFc();
            app.updateBanner(pp);
            app.drawH = draw_oscar(U.animAx, app.drawH, 0, 0, pp.engaged, 1);
            app.setStatus(sprintf('Loaded preset %s (%s).', name, pp.label));
        end

        function syncControls(app)
            % Input list and enabled fields depend on the subsystem and the engaged switch.
            U = app.UI;
            key = app.currentSubsystemKey();
            eng = U.engaged.Value == "Engaged";
            isCart = any(strcmp(key, {'cart', 'full'}));
            switch key
                case {'cart', 'full'}
                    if eng
                        items = {'Free release', 'Step ym', 'Sine ym', 'Motor voltage step (crank)', 'Imported array (ym)'};
                    else
                        items = {'Free release', 'Step F', 'Sine F', 'Imported array (F)'};
                    end
                case 'motor',      items = {'Step u (motor command)', 'Sine u (motor command)'};
                case 'accel_only', items = {'Step xdd (true acceleration)', 'Sine xdd (true acceleration)'};
                case 'rc_only',    items = {'Step va (filter input)', 'Sine va (filter input)'};
            end
            old = U.input.Value;
            U.input.Items = items;
            if any(strcmp(items, old)), U.input.Value = old; else, U.input.Value = items{1}; end
            v = U.input.Value;
            units = struct('ym', 'mm', 'F', 'N', 'u', '-', 'xdd', 'm/s²', 'va', 'V');
            sig = app.inputSignal(v);
            if isfield(units, sig), U.ampUnit.Text = units.(sig); else, U.ampUnit.Text = ''; end
            isFree = startsWith(v, 'Free');
            isSine = startsWith(v, 'Sine');
            onoff = @(b) matlab.lang.OnOffSwitchState(b);
            U.amp.Enable = onoff(~isFree && ~startsWith(v, 'Imported'));
            U.freq.Enable = onoff(isSine);
            U.ts.Enable = onoff(startsWith(v, 'Step') || startsWith(v, 'Motor'));
            U.x0.Enable = onoff(isCart); U.v0.Enable = onoff(isCart);
            U.engaged.Enable = onoff(isCart);
            U.caseC.Enable = onoff(isCart && eng);
            U.kc.Enable = onoff(isCart && eng);
            U.cm.Enable = onoff(isCart && eng && U.caseC.Value);
            U.Fc.Enable = onoff(isCart && U.fricOn.Value); U.fricModel.Enable = onoff(isCart && U.fricOn.Value);
            U.fricOn.Enable = onoff(isCart);
            for f = {'m', 'k0', 'c0'}, U.(f{1}).Enable = onoff(isCart); end
            sens = any(strcmp(key, {'full', 'accel_only', 'rc_only'}));
            U.wa.Enable = onoff(any(strcmp(key, {'full', 'accel_only'}))); U.za.Enable = U.wa.Enable;
            U.R.Enable = onoff(sens && ~strcmp(key, 'accel_only')); U.C.Enable = U.R.Enable;
            U.tau.Enable = onoff(strcmp(key, 'motor') || startsWith(v, 'Motor')); U.K.Enable = U.tau.Enable;
            if ~isempty(app.drawH)
                app.drawH = draw_oscar(U.animAx, app.drawH, 0, 0, eng, 1);
            end
        end

        function key = currentSubsystemKey(app)
            key = app.SubsystemKeys{strcmp(app.Subsystems, app.UI.subsystem.Value)};
        end

        function sig = inputSignal(~, v)
            sig = '';
            toks = regexp(v, '(ym|F|u|xdd|va)\>', 'tokens', 'once');
            if startsWith(v, 'Motor'), sig = 'u'; elseif ~isempty(toks), sig = toks{1}; end
        end

        function inp = buildInput(app, pp, key)
            %BUILDINPUT  make_input from the input controls (SI via unit_conv).
            U = app.UI;
            v = U.input.Value;
            A = U.amp.Value; f = U.freq.Value; ts = U.ts.Value;
            x0 = unit_conv(U.x0.Value, 'mm', 'm'); v0 = unit_conv(U.v0.Value, 'mm/s', 'm/s');
            if ~any(strcmp(key, {'cart', 'full'})), x0 = 0; v0 = 0; end
            ic = {'x0', x0, 'v0', v0};
            Am = unit_conv(A, 'mm', 'm');
            switch v
                case 'Free release',                  inp = make_input('free', ic{:});
                case 'Step ym',                       inp = make_input('step_ym', 'Y0', Am, 't_s', ts, ic{:});
                case 'Sine ym',                       inp = make_input('sine_ym', 'A', Am, 'f', f, ic{:});
                case 'Step F',                        inp = make_input('step_F', 'F0', A, 't_s', ts, ic{:});
                case 'Sine F',                        inp = make_input('sine_F', 'Fa', A, 'f', f, ic{:});
                case 'Motor voltage step (crank)'     % motor -> crank -> prescribed ym (S3.5); ym is not loaded by the cart
                    inp = motor_to_ym(pp, make_input('step_u', 'u0', A, 't_s', ts), [0 U.dur.Value]);
                    inp.x0 = [x0; v0];
                case 'Step u (motor command)',        inp = make_input('step_u', 'u0', A, 't_s', ts);
                case 'Sine u (motor command)',        inp = make_input('sine_u', 'amp', A, 'f', f);
                case 'Step xdd (true acceleration)',  inp = make_input('step_xdd', 'amp', A, 't_s', ts);
                case 'Sine xdd (true acceleration)',  inp = make_input('sine_xdd', 'amp', A, 'f', f);
                case 'Step va (filter input)',        inp = make_input('step_va', 'amp', A, 't_s', ts);
                case 'Sine va (filter input)',        inp = make_input('sine_va', 'amp', A, 'f', f);
                otherwise
                    if startsWith(v, 'Imported')
                        inp = app.importedInput(v, ic);
                    else
                        error('OscarTwinApp:input', 'Unknown input type "%s".', v);
                    end
            end
        end

        function inp = importedInput(app, v, ic)
            % Imported array input: the most recent dataset whose input signal matches (S6.8 fills app.data).
            sig = app.inputSignal(v);
            for i = numel(app.data):-1:1
                ds = app.data{i};
                if isfield(ds, 'input_signal') && strcmp(ds.input_signal, sig)
                    inp = make_input('array', 't', ds.t_s, 'y', ds.input, 'signal', sig, ic{:});
                    return
                end
            end
            error('OscarTwinApp:noData', ['No imported dataset with input %s. Load one in the ' ...
                'Experimental Data tab first.'], sig);
        end

        function dt = outputStep(app, key, inp)
            % Output grid only (ode45 chooses its own steps): fine enough for the sensor ringing / sine.
            dt = 1e-3;
            if any(strcmp(key, {'full', 'accel_only', 'rc_only'})), dt = 2e-4; end
            if isfield(inp, 'f') && ~isnan(inp.f) && inp.f > 0, dt = min(dt, 1/(40*inp.f)); end
            dt = max(dt, app.UI.dur.Value/2e5);     % cap the number of output samples
        end

        function updateFc(app)
            try
                pp = oscar_params('ta_engaged_required', 'rc.R', unit_conv(app.UI.R.Value, 'kohm', 'ohm'), ...
                    'rc.C', unit_conv(app.UI.C.Value, 'uF', 'F'));
                pz = poles_zeros(pp, 'rc');
                app.UI.fc.Text = sprintf('fc = %.4g Hz (RC pole at %.4g rad/s)', ...
                    unit_conv(abs(pz.poles(1)), 'rad/s', 'Hz'), real(pz.poles(1)));
            catch
                app.UI.fc.Text = 'fc = —';
            end
        end

        function updateBanner(app, pp)
            if nargin < 2, pp = app.p; end
            if isempty(pp), return; end
            f = fieldnames(pp.src);
            flag = {};
            for i = 1:numel(f)
                s = pp.src.(f{i});
                if startsWith(s, 'ASSUMED') || startsWith(s, 'user override')
                    flag{end + 1} = sprintf('%s (%s)', strrep(f{i}, '_', '.'), strtok(s, ' ')); %#ok<AGROW>
                end
            end
            txt = sprintf('Source: %s — preset %s', pp.label, pp.name);
            if ~isempty(flag), txt = sprintf('%s.  Not measured: %s', txt, strjoin(flag, ', ')); end
            app.UI.banner.Text = txt;
        end

        function plotTwinTrace(app)
            ax = app.UI.traceAx; r = app.res;
            cla(ax); hold(ax, 'on'); grid(ax, 'on');
            [y, lab] = app.mainSignal(r);
            plot(ax, r.t, y, 'LineWidth', 1.4, 'Color', [0 0.45 0.74], 'DisplayName', sprintf('%s, %s (ode45)', lab, source_label('MODEL')));
            app.UI.cursor = xline(ax, r.t(1), 'k:', 'HandleVisibility', 'off');
            xlabel(ax, 't (s)'); ylabel(ax, lab);
            legend(ax, 'Location', 'northeast');
            title(ax, app.in.desc, 'FontSize', 9, 'Interpreter', 'none');
        end

        function [y, lab] = mainSignal(~, r)
            switch r.subsystem
                case {'cart', 'full'}, y = unit_conv(r.x, 'm', 'mm'); lab = 'cart x (mm)';
                case 'motor',          y = r.w; lab = 'motor speed ω (rad/s)';
                case 'accel_only',     y = r.ahat; lab = 'â (m/s²)';
                case 'rc_only',        y = r.vf; lab = 'vf (V)';
            end
        end

        function showReadouts(app, k)
            U = app.UI; r = app.res;
            names = {'t', 'x', 'xd', 'xdd', 'ahat', 'vf'};
            if isempty(k) || isempty(r)
                for i = 1:numel(names), U.(['ro_' names{i}]).Text = '—'; end
                return
            end
            val = struct('t', r.t(k), 'x', pick(r.x, k, @(v) unit_conv(v, 'm', 'mm')), ...
                'xd', pick(r.xd, k, @(v) unit_conv(v, 'm/s', 'mm/s')), 'xdd', pick(r.xdd, k, @(v) v), ...
                'ahat', pick(r.ahat, k, @(v) v), 'vf', pick(r.vf, k, @(v) v));
            for i = 1:numel(names)
                v = val.(names{i});
                if isnan(v), U.(['ro_' names{i}]).Text = '—';
                else, U.(['ro_' names{i}]).Text = sprintf('%.4g', v); end
            end
        end

        function playAnimation(app)
            r = app.res;
            eng = app.UI.engaged.Value == "Engaged" && any(strcmp(r.subsystem, {'cart', 'full'}));
            isCart = any(strcmp(r.subsystem, {'cart', 'full'}));
            if isCart
                xm = max(abs(r.x));
                scale = max(1, 10^floor(log10(max(0.04/max(xm, eps), 1))));   % aim for ~40 mm on screen
            else
                scale = 1;
            end
            ymv = zeros(size(r.t));
            if eng && ~isempty(r.ym), ymv = r.ym; end
            n = numel(r.t);
            if ~app.animate || ~isCart
                app.showReadouts(n);
                if isCart, app.drawH = draw_oscar(app.UI.animAx, app.drawH, r.x(end), ymv(end), eng, scale); end
                app.UI.cursor.Value = r.t(end);
                return
            end
            fps = 30;
            step = max(1, round((1/fps)/mean(diff(r.t))));
            t0 = tic;
            for k = 1:step:n
                if app.stopFlag || ~isvalid(app.UIFigure), break; end
                app.drawH = draw_oscar(app.UI.animAx, app.drawH, r.x(k), ymv(k), eng, scale);
                app.showReadouts(k);
                app.UI.cursor.Value = r.t(k);
                drawnow limitrate;
                lag = (r.t(k) - r.t(1)) - toc(t0);   % play in real time when the machine keeps up
                if lag > 0, pause(lag); end
            end
            if isvalid(app.UIFigure) && ~app.stopFlag
                app.showReadouts(n); app.UI.cursor.Value = r.t(end);
                app.drawH = draw_oscar(app.UI.animAx, app.drawH, r.x(end), ymv(end), eng, scale);
            end
        end

        function dampingDemo(app, preset)
            app.UI.subsystem.Value = app.Subsystems{1};
            app.loadPreset(preset);
            app.UI.engaged.Value = 'Disengaged';
            app.syncControls();
            app.UI.input.Value = 'Free release';
            app.UI.x0.Value = 20; app.UI.v0.Value = 0; app.UI.dur.Value = 2;
            app.run();
        end

        function gotoTab(app, name)
            app.TabGroup.SelectedTab = app.Tab.(name);
        end
    end
end

% ======================================================================= helpers
function v = getpath(s, path)
parts = strsplit(path, '.');
v = s;
for i = 1:numel(parts), v = v.(parts{i}); end
end

function v = pick(arr, k, f)
if isempty(arr), v = NaN; else, v = f(arr(k)); end
end
