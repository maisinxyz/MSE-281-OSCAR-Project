classdef OscarTwinApp < handle
%OSCARTWINAPP  OSCAR 7 Digital Twin — MSE 281. Programmatic uifigure GUI (plan Phase 6, §11).
%   app = OscarTwinApp();                      open the app (it runs a first example straight away)
%   app = OscarTwinApp('Visible', 'off');      build it hidden (tests, screenshots); no animation
%
%   The GUI only CALLS the project functions (CLAUDE.md rule 5): parameters come from
%   oscar_params, inputs from make_input, every simulation from oscar_simulate (ode45),
%   FRFs/poles/identification from analysis/. No equations or ODEs live in this file.
%
%   Tabs: 1 Simulate (built here), 2 Time Response, 3 Frequency Response, 4 s-Plane,
%   5 Identification, 6 Lab Data. Tabs 2-6 are plug-ins in app/tab_*.m:
%       api = tab_<name>(app, parentTab)    builds the tab, returns a struct with
%       api.update()                        called after every Run / Reset / data change
%   A missing or failing plug-in shows a placeholder, so the app always opens.
%
%   Simulate tab layout (familiar patterns, nothing to learn):
%     header        title, one-line hint, ▶ Run / ■ Stop / ↺ Reset / Keep run buttons
%     left column   collapsible cards (▾ / ▸): Examples, System, Input, Cart, Friction, Accelerometer,
%                   RC filter, DC motor. Cards and fields that do not apply to the chosen model/input
%                   are hidden, not just greyed out. Hover any field for a plain-words tooltip.
%     right column  the cart drawing with a video-style bar (↻ Replay, time scrubber, speed), value
%                   cards with readable units (fmt_qty: 12.3 mm, never 1.2e-02), and the trace plot.
%
%   Public state other tabs may read: p (params of the last run), in (input), res (result of
%   oscar_simulate), opts, subsystem, held (struct array of held runs: res, p, desc),
%   data (cell array of imported dataset structs), presetName.
%   Public methods: run(), stop(), reset(), holdCurrent(), clearHeld(), addData(ds),
%   setStatus(msg), refreshTabs(), buildParams() (params from the controls, no run), replay().
%
%   Units in the controls are the ones printed next to each field (mm, kΩ, µF, ...);
%   conversion to SI happens in buildParams/buildInput via unit_conv.
%   Source: handout §8.4; IMPLEMENTATION_PLAN.md §11.

    properties
        UIFigure                    % main figure
        TabGroup
        Tab = struct()              % tab handles: twin, time, frf, splane, ident, data
        TabApi = struct()           % plug-in APIs (fields as Tab, except twin)
        UI = struct()               % Simulate-tab controls and displays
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
        Sec = struct()              % collapsible sidebar cards (ui_section structs)
        Rows = struct()             % control name -> {card name, row index} for show/hide
        scene = struct('scale', 1, 'eng', false, 'ymv', [], 'key', 'cart')   % animation settings of the last run
        roRef = struct()            % per-run reference sizes for the value cards (fixes their units)
        lastKey = ''
    end

    properties (Constant)
        Presets = {'oscar7_1200g_medium', 'oscar7_600g_small', 'oscar7_800g_small', 'oscar7_1200g_small', ...
            'ta_engaged_required', 'ta_caseC', 'ta_partA_c4', 'ta_partA_c20', ...
            'demo_underdamped', 'demo_critical', 'demo_overdamped', 'illustrative_appendixA'}
        PresetNames = {'OSCAR 7 · 1200 g · medium springs', 'OSCAR 7 · 600 g · small springs', ...
            'OSCAR 7 · 800 g · small springs', 'OSCAR 7 · 1200 g · small springs', ...
            'TA cart · motor engaged (required model)', 'TA cart · Case C (cable damping)', ...
            'TA cart · Part A, c = 4 N·s/m', 'TA cart · Part A, c = 20 N·s/m', ...
            'Demo · underdamped', 'Demo · critically damped', 'Demo · overdamped', ...
            'Handout Appendix A (illustrative)'}
        Subsystems = {'Cart (OSCAR)', 'Full twin (cart + accelerometer + RC)', 'DC motor alone', ...
            'Accelerometer alone', 'RC filter alone'}
        SubsystemNames = {'Cart', 'Cart + accelerometer + RC filter', 'DC motor only', ...
            'Accelerometer only', 'RC filter only'}
        SubsystemKeys = {'cart', 'full', 'motor', 'accel_only', 'rc_only'}
        % input keys (used by tests and buildInput) and the words shown in the dropdown
        InputKeys = {'Free release', 'Step ym', 'Sine ym', 'Motor voltage step (crank)', 'Imported array (ym)', ...
            'Step F', 'Sine F', 'Imported array (F)', 'Step u (motor command)', 'Sine u (motor command)', ...
            'Step xdd (true acceleration)', 'Sine xdd (true acceleration)', 'Step va (filter input)', ...
            'Sine va (filter input)'}
        InputNames = {'Release from x₀ (free)', 'Step in motor position yₘ', 'Sine in motor position yₘ', ...
            'Motor voltage step → crank', 'Lab data: yₘ(t)', 'Step force F', 'Sine force F', ...
            'Lab data: F(t)', 'Step motor command u', 'Sine motor command u', 'Step acceleration ẍ', ...
            'Sine acceleration ẍ', 'Step filter input vₐ', 'Sine filter input vₐ'}
        % value cards: field, caption (HTML), SI base unit for fmt_qty
        Readouts = {'t', 'Time <i>t</i>', 's'; 'x', 'Position <i>x</i>', 'm'; 'xd', 'Velocity <i>ẋ</i>', 'm/s'; ...
            'xdd', 'Acceleration <i>ẍ</i>', 'm/s^2'; 'ahat', 'Sensor reading <i>â</i>', 'm/s^2'; ...
            'va', 'Filter input <i>v</i><sub>a</sub>', 'V'; 'vf', 'Filter output <i>v</i><sub>f</sub>', 'V'; ...
            'w', 'Motor speed <i>ω</i>', 'rad/s'; 'theta', 'Shaft angle <i>θ</i>', 'rad'}
    end

    methods
        function app = OscarTwinApp(varargin)
            ip = inputParser;
            ip.addParameter('Visible', 'on');
            ip.parse(varargin{:});
            vis = char(ip.Results.Visible);
            app.animate = strcmpi(vis, 'on');
            startup_oscar();
            S = ui_style();
            app.UIFigure = uifigure('Name', 'OSCAR 7 Digital Twin', 'Visible', 'off', ...
                'Position', [60 60 1360 840], 'Color', S.page);
            try theme(app.UIFigure, 'light'); catch, end     % same look as the report figures
            g = uigridlayout(app.UIFigure, [1 1], 'Padding', 0, 'BackgroundColor', S.page);
            app.TabGroup = uitabgroup(g);
            names = {'twin', 'Simulate'; 'time', 'Time Response'; 'frf', 'Frequency Response'; ...
                'splane', 's-Plane'; 'ident', 'Identification'; 'data', 'Lab Data'};
            for i = 1:size(names, 1)
                app.Tab.(names{i, 1}) = uitab(app.TabGroup, 'Title', names{i, 2}, 'BackgroundColor', S.page);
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
            if app.animate
                % works instantly: release OSCAR 7 from 20 mm once the window is on screen
                tmr = timer('StartDelay', 0.5, 'ExecutionMode', 'singleShot', ...
                    'TimerFcn', @(~, ~) app.firstRun(), 'StopFcn', @(t, ~) delete(t));
                start(tmr);
            end
        end

        function delete(app)
            app.stopFlag = true;
            if ~isempty(app.UIFigure) && isvalid(app.UIFigure)
                delete(app.UIFigure);
            end
        end

        % ------------------------------------------------------------------ run
        function ok = run(app)
            %RUN  Read the controls, simulate with oscar_simulate, animate, update displays and tabs.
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
            msg = sprintf('%s · %s · %g s · ode45 %d steps', app.SubsystemNames{strcmp(app.Subsystems, ...
                app.UI.subsystem.Value)}, prettyDesc(inp.desc), app.UI.dur.Value, r.nsteps);
            if ~isempty(r.c_eq) && pp.fric.on && strcmp(pp.fric.model, 'eqviscous')
                app.UI.ceq.Text = sprintf('c<sub>eq</sub> = %s (last run)', fmt_qty(r.c_eq, 'N*s/m'));
            end
            if ~isempty(warnTxt), msg = [msg '.  Warning: ' warnTxt]; end
            app.setStatus(msg);
            app.updateSourceTip();
            app.prepareScene();
            app.plotTwinTrace();
            app.playAnimation();                % animate first (instant feedback), then the other tabs
            app.refreshTabs();
            ok = true;
        end

        function replay(app)
            %REPLAY  Play the last run again (runs first if there is none).
            if isempty(app.res), app.run(); return; end
            app.stopFlag = false;
            app.playAnimation();
        end

        function stop(app)
            app.stopFlag = true;
            app.setStatus('Stopped.');
        end

        function reset(app)
            app.stopFlag = true;
            app.res = []; app.in = []; app.held = app.held([]);
            app.loadPreset(app.UI.preset.Value);
            app.showEmptyTrace();
            app.showReadouts([]);
            app.UI.scrub.Value = app.UI.scrub.Limits(1);
            app.setStatus('Reset: values reloaded from the cart setup; results and kept runs cleared.');
            app.refreshTabs();
        end

        function holdCurrent(app)
            if isempty(app.res), app.setStatus('Nothing to keep yet: press ▶ Run first.'); return; end
            app.held(end + 1) = struct('res', app.res, 'p', app.p, 'desc', app.in.desc);
            app.setStatus(sprintf('Kept run %d (%s). Compare it in the Time Response tab.', numel(app.held), prettyDesc(app.in.desc)));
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
            pp.fric.model = U.fricModel.Value;
            warnTxt = '';
            if pp.fric.on && startsWith(U.preset.Value, 'oscar7')
                warnTxt = ['friction ON with an OSCAR 7 setup: its c0 is the Lab 1 equivalent viscous value, ' ...
                    'which already contains friction (D9), so damping is double counted'];
            end
            if pp.caseC && ~(app.UI.engaged.Value == "Engaged")
                pp.caseC = false;
            end
        end
    end

    % =====================================================================
    methods (Access = private)
        function buildTwinTab(app)
            S = ui_style();
            t = app.Tab.twin;
            root = uigridlayout(t, [2 1], 'RowHeight', {50, '1x'}, 'Padding', [16 10 16 12], ...
                'RowSpacing', 10, 'BackgroundColor', S.page);

            % ---------------- header: title + hint, main actions on the right ----------------
            hd = uigridlayout(root, [1 5], 'ColumnWidth', {'1x', 110, 92, 92, 120}, 'Padding', 0, ...
                'ColumnSpacing', 8, 'BackgroundColor', S.page);
            tg = uigridlayout(hd, [2 1], 'RowHeight', {26, 20}, 'Padding', 0, 'RowSpacing', 0, 'BackgroundColor', S.page);
            uilabel(tg, 'Text', 'Simulate the cart', 'FontSize', 20, 'FontWeight', 'bold', 'FontColor', S.ink);
            ui_style('hint', tg, 'Try an example on the left, or change the settings and press ▶ Run.');
            app.UI.run = ui_style('primary', uibutton(hd, 'Text', '▶  Run', 'ButtonPushedFcn', @(~, ~) app.run(), ...
                'Tooltip', 'Simulate with ode45 using the settings on the left, then animate'));
            app.UI.stopBtn = ui_style('secondary', uibutton(hd, 'Text', '■  Stop', 'ButtonPushedFcn', @(~, ~) app.stop(), ...
                'Tooltip', 'Stop the animation'));
            app.UI.resetBtn = ui_style('secondary', uibutton(hd, 'Text', '↺  Reset', 'ButtonPushedFcn', @(~, ~) app.reset(), ...
                'Tooltip', 'Reload the values of the cart setup and clear all results'));
            app.UI.holdBtn = ui_style('secondary', uibutton(hd, 'Text', '＋  Keep run', 'ButtonPushedFcn', @(~, ~) app.holdCurrent(), ...
                'Tooltip', 'Keep this run so the next one can be compared with it (Time Response tab)'));

            body = uigridlayout(root, [1 2], 'ColumnWidth', {350, '1x'}, 'Padding', 0, 'ColumnSpacing', 14, ...
                'BackgroundColor', S.page);

            % ---------------- left: collapsible cards ----------------
            cards = {'ex', 'Examples', true; 'sys', 'System', true; 'inp', 'Input', true; ...
                'cart', 'Cart parameters', false; 'fric', 'Friction', false; 'acc', 'Accelerometer', true; ...
                'rc', 'RC filter', true; 'mot', 'DC motor', true};
            side = uigridlayout(body, [size(cards, 1) + 1 1], 'RowHeight', [repmat({0}, 1, size(cards, 1)), {'1x'}], ...
                'ColumnWidth', {'1x'}, 'Padding', [0 0 4 0], 'RowSpacing', 0, 'Scrollable', 'on', 'BackgroundColor', S.page);
            for i = 1:size(cards, 1)
                app.Sec.(cards{i, 1}) = ui_section(side, i, cards{i, 2}, cards{i, 3});
            end
            FIELD = {150, '1x', 52};            % label | value | unit

            function rg = addRow(card, name, h, cols)
                rg = app.Sec.(card).addRow(h, cols);
                app.Rows.(name) = {card, numel(rg.Parent.RowHeight)};
            end
            function [f, u, l] = numRow(card, name, html, val, lim, unitTxt, tip)
                rg = addRow(card, name, 36, FIELD);
                l = ui_style('label', rg, html, 'Tooltip', tip);
                f = uieditfield(rg, 'numeric', 'Value', val, 'Limits', lim, 'Tooltip', tip, ...
                    'ValueDisplayFormat', '%.5g', 'FontSize', S.fontM);
                u = uilabel(rg, 'Text', unitTxt, 'FontColor', S.muted, 'FontSize', S.fontS);
            end
            function d = dropRow(card, name, html, items, data, val, tip)
                rg = addRow(card, name, 36, {150, '1x'});
                ui_style('label', rg, html, 'Tooltip', tip);
                d = uidropdown(rg, 'Items', items, 'ItemsData', data, 'Value', val, 'Tooltip', tip, 'FontSize', S.fontM);
            end

            % Examples
            rg = addRow('ex', 'exButtons', 40, {'1x', '1x', '1x'});
            demos = {'Underdamped', 'demo_underdamped', 'Light damping: the cart overshoots and rings down'; ...
                'Critical', 'demo_critical', 'Critical damping: fastest return with no overshoot'; ...
                'Overdamped', 'demo_overdamped', 'Heavy damping: slow return, no overshoot'};
            for i = 1:3
                b = ui_style('secondary', uibutton(rg, 'Text', demos{i, 1}, 'Tooltip', demos{i, 3}));
                b.ButtonPushedFcn = @(~, ~) app.dampingDemo(demos{i, 2});
            end
            rg = addRow('ex', 'exHint', 24, {'1x'});
            ui_style('hint', rg, 'Each one releases the cart from x₀ = 20 mm and plays it back.');

            % System
            app.UI.subsystem = dropRow('sys', 'subsystem', 'Model', app.SubsystemNames, app.Subsystems, ...
                app.Subsystems{1}, 'Which part of the digital twin to simulate');
            app.UI.preset = dropRow('sys', 'preset', 'Cart setup', app.PresetNames, app.Presets, app.presetName, ...
                'Parameter set: our OSCAR 7 (Lab 1), the TA simulator cart (Lab 2) or a demo');
            rg = addRow('sys', 'engaged', 36, {150, '1x'});
            ui_style('label', rg, 'Motor link', 'Tooltip', 'Engaged: the motor drives the cart through the coupling spring k_c');
            app.UI.engaged = uiswitch(rg, 'slider', 'Items', {'Disengaged', 'Engaged'}, 'Value', 'Disengaged', ...
                'Tooltip', 'Engaged: the motor drives the cart through the coupling spring k_c', 'FontSize', S.fontS);

            % Input
            app.UI.input = dropRow('inp', 'input', 'Input', {app.InputNames{1}}, {app.InputKeys{1}}, app.InputKeys{1}, ...
                'What drives the system');
            [app.UI.amp, app.UI.ampUnit, app.UI.ampLabel] = numRow('inp', 'amp', 'Step size', 10, [-1e4 1e4], 'mm', ...
                'Size of the step, or amplitude of the sine');
            app.UI.freq = numRow('inp', 'freq', 'Frequency <i>f</i>', 1.42, [0.001 2000], 'Hz', 'Sine frequency');
            app.UI.ts = numRow('inp', 'ts', 'Step starts at', 0.1, [0 1000], 's', 'Time at which the step is applied');
            app.UI.x0 = numRow('inp', 'x0', 'Start position <i>x</i><sub>0</sub>', 20, [-500 500], 'mm', ...
                'Cart position at t = 0 (0 = spring at rest)');
            app.UI.v0 = numRow('inp', 'v0', 'Start velocity <i>v</i><sub>0</sub>', 0, [-1e4 1e4], 'mm/s', 'Cart velocity at t = 0');
            app.UI.dur = numRow('inp', 'dur', 'Duration', 2, [0.01 600], 's', 'How long to simulate');
            rg = addRow('inp', 'importHint', 40, {'1x', 120});
            ui_style('hint', rg, 'Uses the last dataset loaded in Lab Data.');
            ui_style('secondary', uibutton(rg, 'Text', 'Open Lab Data →', 'ButtonPushedFcn', @(~, ~) app.gotoTab('data')));

            % Cart parameters
            app.UI.m = numRow('cart', 'm', 'Mass <i>m</i>', 1, [0.01 100], 'kg', 'Moving mass (cart + load)');
            app.UI.k0 = numRow('cart', 'k0', 'Spring <i>k</i><sub>0</sub>', 100, [0 1e6], 'N/m', 'Stiffness of the wall springs');
            app.UI.c0 = numRow('cart', 'c0', 'Damping <i>c</i><sub>0</sub>', 1, [0 1e5], 'N·s/m', 'Viscous damping to ground');
            app.UI.kc = numRow('cart', 'kc', 'Coupling <i>k</i><sub>c</sub>', 0, [0 1e6], 'N/m', ...
                'Stiffness of the spring between the motor side and the cart');
            rg = addRow('cart', 'caseC', 32, {'1x'});
            app.UI.caseC = uicheckbox(rg, 'Text', 'Add cable damping cₘ (Case C extension)', 'FontSize', S.fontM, ...
                'Tooltip', 'Optional extension: damping in the cable between motor and cart');
            app.UI.cm = numRow('cart', 'cm', 'Cable damping <i>c</i><sub>m</sub>', 0, [0 1e4], 'N·s/m', 'Case C extension only');

            % Friction
            rg = addRow('fric', 'fricOn', 32, {'1x'});
            app.UI.fricOn = uicheckbox(rg, 'Text', 'Include friction', 'FontSize', S.fontM, ...
                'Tooltip', 'Add dry (Coulomb) friction between cart and rail');
            app.UI.fricModel = dropRow('fric', 'fricModel', 'Friction model', ...
                {'Equivalent viscous (required)', 'Coulomb with sticking (extension)', 'Smooth Coulomb, tanh (extension)'}, ...
                {'eqviscous', 'coulomb_stick', 'coulomb_tanh'}, 'eqviscous', 'How friction is modelled');
            app.UI.Fc = numRow('fric', 'Fc', 'Friction force <i>F</i><sub>c</sub>', 0.05, [0 1000], 'N', 'Coulomb friction force level');
            rg = addRow('fric', 'ceq', 28, {'1x'});
            app.UI.ceq = ui_style('label', rg, 'c<sub>eq</sub> = shown after a run', 'FontColor', S.muted, 'FontSize', S.fontS);

            % Accelerometer
            app.UI.wa = numRow('acc', 'wa', 'Natural freq. <i>ω</i><sub>a</sub>', 800, [1 1e6], 'rad/s', ...
                'Accelerometer natural frequency (illustrative value)');
            app.UI.za = numRow('acc', 'za', 'Damping <i>ζ</i><sub>a</sub>', 0.02, [1e-4 10], '', ...
                'Accelerometer damping ratio (illustrative value)');

            % RC filter
            app.UI.R = numRow('rc', 'R', 'Resistance <i>R</i>', 10, [1e-4 1e6], 'kΩ', 'RC filter resistance (illustrative value)');
            app.UI.C = numRow('rc', 'C', 'Capacitance <i>C</i>', 1, [1e-6 1e5], 'µF', 'RC filter capacitance (illustrative value)');
            rg = addRow('rc', 'fc', 28, {'1x'});
            app.UI.fc = ui_style('label', rg, 'Cut-off <i>f</i><sub>c</sub> = —', 'FontColor', S.muted, 'FontSize', S.fontS);

            % DC motor
            app.UI.tau = numRow('mot', 'tau', 'Time constant <i>τ</i>', 0.05, [1e-5 100], 's', 'Motor time constant (assumed value)');
            app.UI.K = numRow('mot', 'K', 'Gain <i>K</i>', 50, [0 1e6], 'rad/s', 'Motor speed per unit command (assumed value)');

            % ---------------- right: animation card, value cards, trace card, status ----------------
            main = uigridlayout(body, [4 1], 'RowHeight', {'1.1x', 74, '1x', 20}, 'Padding', 0, 'RowSpacing', 10, ...
                'BackgroundColor', S.page);
            app.UI.main = main;
            anim = ui_style('card', uipanel(main));
            app.UI.animCard = anim;
            ag = uigridlayout(anim, [2 1], 'RowHeight', {'1x', 44}, 'Padding', [10 6 10 6], 'RowSpacing', 2, ...
                'BackgroundColor', S.card);
            app.UI.animAx = uiaxes(ag);
            disableDefaultInteractivity(app.UI.animAx);
            pb = uigridlayout(ag, [1 3], 'ColumnWidth', {100, '1x', 110}, 'Padding', 0, 'ColumnSpacing', 12, ...
                'BackgroundColor', S.card);
            app.UI.replayBtn = ui_style('secondary', uibutton(pb, 'Text', '↻  Replay', 'ButtonPushedFcn', @(~, ~) app.replay(), ...
                'Tooltip', 'Play the last run again'));
            app.UI.scrub = uislider(pb, 'Limits', [0 2], 'Value', 0, 'Tooltip', 'Drag to move through the run', ...
                'FontSize', S.fontS, 'FontColor', S.muted);
            app.UI.scrub.ValueChangingFcn = @(~, e) app.scrubTo(e.Value);
            app.UI.scrub.ValueChangedFcn = @(s, ~) app.scrubTo(s.Value);
            app.UI.speed = uidropdown(pb, 'Items', {'1× speed', '½× speed', '¼× speed'}, 'ItemsData', {1, 0.5, 0.25}, ...
                'Value', 1, 'Tooltip', 'Playback speed (1× = real time)', 'FontSize', S.fontS);

            nR = size(app.Readouts, 1);
            app.UI.roGrid = uigridlayout(main, [1 nR], 'ColumnWidth', repmat({'1x'}, 1, nR), 'Padding', 0, ...
                'ColumnSpacing', 10, 'BackgroundColor', S.page);
            for i = 1:nR
                pnl = ui_style('card', uipanel(app.UI.roGrid));
                pnl.Layout.Column = i;
                cg = uigridlayout(pnl, [2 1], 'RowHeight', {18, '1x'}, 'Padding', [12 6 12 6], 'RowSpacing', 0, ...
                    'BackgroundColor', S.card);
                ui_style('label', cg, app.Readouts{i, 2}, 'FontSize', S.fontS, 'FontColor', S.muted);
                v = uilabel(cg, 'Text', '—', 'FontSize', 20, 'FontWeight', 'bold', 'FontColor', S.ink);
                app.UI.(['ro_' app.Readouts{i, 1}]) = v;
                app.UI.roCard.(app.Readouts{i, 1}) = pnl;
            end

            tc = ui_style('card', uipanel(main));
            tcg = uigridlayout(tc, [1 1], 'Padding', [8 6 12 6], 'BackgroundColor', S.card);
            app.UI.traceAx = uiaxes(tcg);
            ui_style('axes', app.UI.traceAx);
            app.UI.status = uilabel(main, 'Text', 'Ready.', 'FontColor', S.muted, 'FontSize', S.fontS);
            app.showEmptyTrace();

            % callbacks that change what is shown
            app.UI.subsystem.ValueChangedFcn = @(~, ~) app.syncControls();
            app.UI.engaged.ValueChangedFcn = @(~, ~) app.syncControls();
            app.UI.input.ValueChangedFcn = @(~, ~) app.syncControls();
            app.UI.preset.ValueChangedFcn = @(~, ~) app.loadPreset(app.UI.preset.Value);
            app.UI.R.ValueChangedFcn = @(~, ~) app.updateFc();
            app.UI.C.ValueChangedFcn = @(~, ~) app.updateFc();
            app.UI.fricOn.ValueChangedFcn = @(~, ~) app.syncControls();
            app.UI.caseC.ValueChangedFcn = @(~, ~) app.syncControls();
        end

        function api = buildPlugin(app, fname, parent, step)
            if exist(fname, 'file') == 2
                try
                    api = feval(fname, app, parent);
                    return
                catch ME
                    msg = sprintf('This tab could not be built (%s): %s', fname, ME.message);
                end
            else
                msg = sprintf('This tab is built in plan step %s (app/%s.m).', step, fname);
            end
            g = uigridlayout(parent, [1 1]);
            uilabel(g, 'Text', msg, 'HorizontalAlignment', 'center', 'FontAngle', 'italic', 'WordWrap', 'on');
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
            U.fricModel.Value = pp.fric.model;
            U.wa.Value = pp.acc.wa; U.za.Value = pp.acc.za;
            U.R.Value = unit_conv(pp.rc.R, 'ohm', 'kohm'); U.C.Value = unit_conv(pp.rc.C, 'F', 'uF');
            U.tau.Value = pp.mot.tau; U.K.Value = pp.mot.K;
            if pp.engaged, U.engaged.Value = 'Engaged'; else, U.engaged.Value = 'Disengaged'; end
            app.syncControls();
            app.updateFc();
            app.updateSourceTip(pp);
            app.drawIdle();
            app.setStatus(sprintf('Loaded %s.', app.PresetNames{strcmp(app.Presets, name)}));
        end

        function syncControls(app)
            % Which inputs, fields, cards and value boxes apply depends on the model, the motor link and the input.
            U = app.UI;
            key = app.currentSubsystemKey();
            eng = U.engaged.Value == "Engaged";
            isCart = any(strcmp(key, {'cart', 'full'}));
            switch key
                case {'cart', 'full'}
                    if eng
                        keys = {'Free release', 'Step ym', 'Sine ym', 'Motor voltage step (crank)', 'Imported array (ym)'};
                    else
                        keys = {'Free release', 'Step F', 'Sine F', 'Imported array (F)'};
                    end
                case 'motor',      keys = {'Step u (motor command)', 'Sine u (motor command)'};
                case 'accel_only', keys = {'Step xdd (true acceleration)', 'Sine xdd (true acceleration)'};
                case 'rc_only',    keys = {'Step va (filter input)', 'Sine va (filter input)'};
            end
            old = U.input.Value;
            labels = cellfun(@(k) app.InputNames{strcmp(app.InputKeys, k)}, keys, 'UniformOutput', false);
            U.input.ItemsData = [];                 % keep Items/ItemsData/Value consistent while swapping lists
            U.input.Items = labels;
            U.input.ItemsData = keys;
            if any(strcmp(keys, old)), U.input.Value = old; else, U.input.Value = keys{1}; end
            v = U.input.Value;
            units = struct('ym', 'mm', 'F', 'N', 'u', '', 'xdd', 'm/s²', 'va', 'V');
            sig = app.inputSignal(v);
            if isfield(units, sig), U.ampUnit.Text = units.(sig); else, U.ampUnit.Text = ''; end
            isFree = startsWith(v, 'Free');
            isSine = startsWith(v, 'Sine');
            isStep = startsWith(v, 'Step') || startsWith(v, 'Motor');
            isImport = startsWith(v, 'Imported');
            if isSine, U.ampLabel.Text = 'Amplitude'; else, U.ampLabel.Text = 'Step size'; end
            motorUsed = strcmp(key, 'motor') || startsWith(v, 'Motor');

            app.showCtl('engaged', isCart);
            app.showCtl('amp', ~isFree && ~isImport);
            app.showCtl('freq', isSine);
            app.showCtl('ts', isStep);
            app.showCtl('x0', isCart); app.showCtl('v0', isCart);
            app.showCtl('importHint', isImport);
            app.showCtl('kc', isCart && eng);
            app.showCtl('caseC', isCart && eng);
            app.showCtl('cm', isCart && eng && U.caseC.Value);
            app.showCtl('fricModel', U.fricOn.Value); app.showCtl('Fc', U.fricOn.Value);
            app.showCtl('ceq', U.fricOn.Value && strcmp(U.fricModel.Value, 'eqviscous'));
            app.Sec.cart.setShown(isCart);
            app.Sec.fric.setShown(isCart);
            app.Sec.acc.setShown(any(strcmp(key, {'full', 'accel_only'})));
            app.Sec.rc.setShown(any(strcmp(key, {'full', 'rc_only'})));
            app.Sec.mot.setShown(motorUsed);

            % the animation only exists for the cart and the motor
            showAnim = isCart || strcmp(key, 'motor');
            U.animCard.Visible = matlab.lang.OnOffSwitchState(showAnim);
            if showAnim, U.main.RowHeight{1} = '1.1x'; else, U.main.RowHeight{1} = 0; end
            app.layoutReadouts(key);
            if ~strcmp(key, app.lastKey)
                app.lastKey = key;
                app.openCardFor(key);
            end
            app.drawIdle();
        end

        function openCardFor(app, key)
            % Switching to a sensor or motor model opens its settings card, so its values are in view.
            switch key
                case 'accel_only', app.Sec.acc.setOpen(true);
                case 'rc_only',    app.Sec.rc.setOpen(true);
                case 'motor',      app.Sec.mot.setOpen(true);
            end
        end

        function drawIdle(app)
            % The drawing at rest for the current model: the cart (engaged or not), or the motor alone.
            key = app.currentSubsystemKey();
            isCart = any(strcmp(key, {'cart', 'full'}));
            eng = isCart && app.UI.engaged.Value == "Engaged";
            th = NaN;
            if strcmp(key, 'motor'), th = pi/2; end
            app.drawH = draw_oscar(app.UI.animAx, app.drawH, 0, 0, eng, 1, th);
        end

        function showCtl(app, name, tf)
            r = app.Rows.(name);
            app.Sec.(r{1}).showRow(r{2}, tf);
        end

        function names = readoutSet(~, key)
            switch key
                case 'cart',       names = {'t', 'x', 'xd', 'xdd'};
                case 'full',       names = {'t', 'x', 'xd', 'xdd', 'ahat', 'vf'};
                case 'motor',      names = {'t', 'w', 'theta'};
                case 'accel_only', names = {'t', 'xdd', 'ahat'};
                case 'rc_only',    names = {'t', 'va', 'vf'};
                otherwise,         names = {'t'};
            end
        end

        function layoutReadouts(app, key)
            % Show only the value cards that mean something for this model, packed left to right.
            names = app.readoutSet(key);
            every = app.Readouts(:, 1);
            % widen to every column first, so no card is ever placed beyond the grid; shrink after placing
            app.UI.roGrid.ColumnWidth = repmat({'1x'}, 1, numel(every));
            for i = 1:numel(every)
                pnl = app.UI.roCard.(every{i});
                j = find(strcmp(names, every{i}));
                if isempty(j)
                    pnl.Visible = 'off'; pnl.Layout.Column = 1;
                else
                    pnl.Visible = 'on'; pnl.Layout.Column = j;
                end
            end
            app.UI.roGrid.ColumnWidth = repmat({'1x'}, 1, numel(names));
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
            error('OscarTwinApp:noData', ['No lab dataset with input %s is loaded. Load one in the ' ...
                'Lab Data tab first.'], sig);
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
                app.UI.fc.Text = sprintf('Cut-off <i>f</i><sub>c</sub> = %s', ...
                    fmt_qty(unit_conv(abs(pz.poles(1)), 'rad/s', 'Hz'), 'Hz'));
            catch
                app.UI.fc.Text = 'Cut-off <i>f</i><sub>c</sub> = —';
            end
        end

        function updateSourceTip(app, pp)
            % Where the values come from, as a tooltip on the cart-setup menu (no banner on screen).
            if nargin < 2, pp = app.p; end
            if isempty(pp), return; end
            f = fieldnames(pp.src);
            flag = {};
            for i = 1:numel(f)
                s = pp.src.(f{i});
                if startsWith(s, 'ASSUMED') || startsWith(s, 'user override')
                    flag{end + 1} = sprintf('%s (%s)', paramWords(f{i}), lower(strtok(s, ' '))); %#ok<AGROW>
                end
            end
            txt = sprintf('Values from: %s', pp.label);
            if ~isempty(flag), txt = sprintf('%s. Not measured: %s', txt, strjoin(flag, ', ')); end
            app.UI.preset.Tooltip = txt;
        end

        function prepareScene(app)
            % Animation settings for the last run: which drawing, and how much to enlarge small motions
            % so they are visible (drawing only; the readouts and plots always show true values).
            r = app.res;
            sc.key = r.subsystem;
            sc.eng = isfield(app.p, 'engaged') && app.p.engaged && any(strcmp(r.subsystem, {'cart', 'full'}));
            sc.ymv = zeros(size(r.t));
            if sc.eng && isfield(r, 'ym') && numel(r.ym) == numel(r.t), sc.ymv = r.ym; end
            sc.scale = 1;
            if any(strcmp(r.subsystem, {'cart', 'full'}))
                mm = 1000*max([max(abs(r.x)); max(abs(sc.ymv)); 0]);
                steps = [1 2 5 10 20 50 100 200 500 1000 2000 5000 10000];
                if mm > 55
                    sc.scale = 55/mm;
                elseif mm > 0
                    sc.scale = max(steps(mm*steps <= 55));
                end
            end
            app.scene = sc;
            % fixed units for the value cards during this run (from the largest value of each signal)
            ref = struct();
            for i = 1:size(app.Readouts, 1)
                f = app.Readouts{i, 1};
                if isfield(r, f) && ~isempty(r.(f)), ref.(f) = max(abs(r.(f)(:))); else, ref.(f) = NaN; end
            end
            app.roRef = ref;
            app.layoutReadouts(r.subsystem);
            app.UI.scrub.Limits = [r.t(1), max(r.t(end), r.t(1) + 1e-6)];
            lim = app.UI.scrub.Limits;                       % about 6 round tick labels, so they never run together
            tk = unique(round(linspace(lim(1), lim(2), 6), 2));
            tk = tk(tk >= lim(1) & tk <= lim(2));
            app.UI.scrub.MajorTicks = tk;
            app.UI.scrub.MinorTicks = [];
            app.UI.scrub.Value = r.t(1);
        end

        function showEmptyTrace(app)
            S = ui_style();
            ax = app.UI.traceAx;
            cla(ax); legend(ax, 'off');
            xlabel(ax, ''); ylabel(ax, '');
            ax.XLim = [0 1]; ax.YLim = [0 1];
            text(ax, 0.5, 0.5, 'Press ▶ Run, or pick an example, to see the response here', ...
                'HorizontalAlignment', 'center', 'Color', S.muted, 'FontSize', 13);
        end

        function plotTwinTrace(app)
            S = ui_style();
            ax = app.UI.traceAx; r = app.res;
            cla(ax); hold(ax, 'on');
            ui_style('axes', ax);
            ax.XLimMode = 'auto'; ax.YLimMode = 'auto';
            [y, lab] = app.mainSignal(r);
            plot(ax, r.t, y, 'LineWidth', 1.8, 'Color', S.accent, 'DisplayName', sprintf('%s (ode45)', source_label('MODEL')));
            app.UI.cursor = xline(ax, r.t(1), ':', 'Color', S.muted, 'LineWidth', 1.2, 'HandleVisibility', 'off');
            xlabel(ax, 'time t (s)'); ylabel(ax, lab);
            legend(ax, 'Location', 'northeast', 'Box', 'off', 'FontSize', S.fontS);
            hold(ax, 'off');
        end

        function [y, lab] = mainSignal(~, r)
            % Main plotted signal of each model, in a readable unit (fmt_qty picks the prefix).
            switch r.subsystem
                case {'cart', 'full'}, base = 'm';     v = r.x;    nm = 'position x';
                case 'motor',          base = 'rad/s'; v = r.w;    nm = 'motor speed \omega';
                case 'accel_only',     base = 'm/s^2'; v = r.ahat; nm = 'sensor reading â';
                case 'rc_only',        base = 'V';     v = r.vf;   nm = 'filter output v_f';
            end
            [~, unit, f] = fmt_qty(0, base, max(abs(v)));
            y = v*f;
            lab = sprintf('%s (%s)', nm, unit);
        end

        function showReadouts(app, k)
            U = app.UI; r = app.res;
            if isempty(k) || isempty(r)
                for i = 1:size(app.Readouts, 1), U.(['ro_' app.Readouts{i, 1}]).Text = '—'; end
                return
            end
            names = app.readoutSet(r.subsystem);
            for i = 1:numel(names)
                f = names{i};
                base = app.Readouts{strcmp(app.Readouts(:, 1), f), 3};
                if ~isfield(r, f) || isempty(r.(f))
                    U.(['ro_' f]).Text = '—';
                elseif strcmp(f, 't')
                    U.ro_t.Text = sprintf('%.2f s', r.t(k));
                else
                    U.(['ro_' f]).Text = fmt_qty(r.(f)(k), base, app.roRef.(f));
                end
            end
        end

        function showFrame(app, k)
            % One animation frame: drawing, value cards, plot cursor and scrubber at sample k.
            r = app.res; sc = app.scene;
            if any(strcmp(sc.key, {'cart', 'full'}))
                app.drawH = draw_oscar(app.UI.animAx, app.drawH, r.x(k), sc.ymv(k), sc.eng, sc.scale);
            elseif strcmp(sc.key, 'motor') && isfield(r, 'theta') && ~isempty(r.theta)
                app.drawH = draw_oscar(app.UI.animAx, app.drawH, 0, 0, false, 1, r.theta(k));
            end
            app.showReadouts(k);
            if isfield(app.UI, 'cursor') && isvalid(app.UI.cursor), app.UI.cursor.Value = r.t(k); end
            app.UI.scrub.Value = min(max(r.t(k), app.UI.scrub.Limits(1)), app.UI.scrub.Limits(2));
        end

        function playAnimation(app)
            % Real-time playback: each frame shows the sample at the elapsed (wall-clock x speed) time, so
            % the motion has the true timing however fast the computer draws; every frame is drawn.
            r = app.res;
            n = numel(r.t);
            canAnim = any(strcmp(r.subsystem, {'cart', 'full', 'motor'}));
            if ~app.animate || ~canAnim || n < 2
                app.showFrame(n);
                return
            end
            speed = app.UI.speed.Value;
            T0 = r.t(1); dtg = (r.t(end) - r.t(1))/(n - 1);
            app.showFrame(1);
            drawnow;                            % first frame on screen before the clock starts
            t0 = tic;
            while ~app.stopFlag && isvalid(app.UIFigure)
                tt = speed*toc(t0);
                if tt >= r.t(end) - T0, break; end
                k = min(n, 1 + floor(tt/dtg));
                app.showFrame(k);
                drawnow;
            end
            if isvalid(app.UIFigure) && ~app.stopFlag
                app.showFrame(n);
            end
        end

        function scrubTo(app, tval)
            % Dragging the time bar pauses playback and shows that instant.
            if isempty(app.res), return; end
            app.stopFlag = true;
            r = app.res;
            [~, k] = min(abs(r.t - tval));
            app.showFrame(k);
        end

        function firstRun(app)
            % First example on opening, so the window is never empty (visible app only).
            try
                if isvalid(app.UIFigure) && isempty(app.res), app.run(); end
            catch
            end
        end

        function dampingDemo(app, preset)
            app.UI.subsystem.Value = app.Subsystems{1};
            app.loadPreset(preset);
            app.UI.engaged.Value = 'Disengaged';
            app.syncControls();
            app.UI.input.Value = 'Free release';
            app.syncControls();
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

function s = prettyDesc(s)
% Input description from make_input with symbols instead of variable names (ym -> yₘ, x0 -> x₀, ...). Display only.
s = regexprep(char(s), {'\<ym\>', '\<x0\>', '\<v0\>', '\<xdd\>', '\<va\>'}, {'yₘ', 'x₀', 'v₀', 'ẍ', 'vₐ'});
end

function w = paramWords(key)
% Plain-words name of a params source key (p.src field) for the tooltip; unknown keys are shown as given.
switch key
    case 'm',         w = 'mass m';
    case 'k0',        w = 'spring k₀';
    case 'c0',        w = 'damping c₀';
    case 'kc',        w = 'coupling stiffness';
    case 'cm',        w = 'cable damping';
    case 'fric_Fc',   w = 'friction force';
    case 'acc_wa',    w = 'accelerometer frequency';
    case 'acc_za',    w = 'accelerometer damping';
    case 'rc_R',      w = 'filter resistance';
    case 'rc_C',      w = 'filter capacitance';
    case 'sens_g',    w = 'sensor gain';
    case 'mot_tau',   w = 'motor time constant';
    case 'mot_K',     w = 'motor gain';
    case 'mot_A',     w = 'crank radius';
    otherwise,        w = strrep(key, '_', ' ');
end
end
