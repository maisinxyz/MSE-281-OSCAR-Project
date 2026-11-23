function in = make_input(kind, varargin)
%MAKE_INPUT  Build the input struct "in" consumed by oscar_simulate and the RHS functions.
%   in = make_input(kind, Name, Value, ...)
%
%   Kinds and options (all values SI):
%     'free'                    x0 [m] (default 0.030), v0 [m/s] (default 0)
%     'step_ym'  Y0 [m]         motor-side displacement step at t_s [s]
%     'step_F'   F0 [N]         direct force step at t_s (Case A)
%     'step_u'   u0 [-]         motor command step at t_s (motor subsystem)
%     'step_xdd' amp [m/s^2]    prescribed acceleration step (accelerometer alone)
%     'step_va'  amp [V]        prescribed voltage step (RC filter alone)
%     'sine_ym'  A [m],  f [Hz]     ym(t)  = A  sin(2*pi*f*t)
%     'sine_F'   Fa [N], f [Hz]     F(t)   = Fa sin(2*pi*f*t)
%     'sine_u', 'sine_xdd', 'sine_va'   amp, f   (same form)
%     'motor_crank'             u0, t_s: motor voltage step -> crank ym(t) (needs motor_to_ym, S3.5)
%     'array'    t [s], y, signal ('ym' | 'F' | 'u' | 'xdd' | 'va'), linear interpolation
%   'amp' is accepted as a generic alias for Y0 / F0 / u0 / A / Fa.
%   Any kind also accepts x0, v0 (initial cart displacement and velocity).
%
%   Output struct fields:
%     kind, signal        input kind and the signal's true name ('none' for free response)
%     signal_units        units of fun
%     fun(t), dfun(t)     the input signal and its time derivative (vectorized handles)
%     ym, dym, F, u, xdd, va   named aliases: the handle for this input's signal, [] for the rest
%     t_breaks            times of discontinuities (oscar_simulate restarts ode45 there)
%     break_jumps         signal jump at each break (used for the Case C velocity jump)
%     x0                  [x; xdot] initial cart state [m; m/s]
%     amp, f, t_s         settings (NaN when not applicable)
%     desc                human-readable description, e.g. 'ym step 10 mm at 1 s'
%
%   An ideal step has zero derivative away from t_s; the impulse at t_s is
%   represented by break_jumps, not by dfun.
%   Source: IMPLEMENTATION_PLAN.md S1.2, §4.4.

kind = char(kind);
opt = parse_options(varargin);

in = struct('kind', kind, 'signal', 'none', 'signal_units', '-', ...
    'fun', @(t) zeros(size(t)), 'dfun', @(t) zeros(size(t)), ...
    'ym', [], 'dym', [], 'F', [], 'u', [], 'xdd', [], 'va', [], ...
    't_breaks', zeros(1, 0), 'break_jumps', zeros(1, 0), ...
    'x0', [opt.x0; opt.v0], 'amp', NaN, 'f', NaN, 't_s', NaN, 'desc', '');

parts = strsplit(kind, '_');
form = parts{1};
switch kind
    case 'free'
        if isnan(opt.x0); in.x0(1) = 0.030; end
        if isnan(opt.v0); in.x0(2) = 0; end
        in.desc = sprintf('free response from x0 = %g mm, v0 = %g mm/s', ...
            unit_conv(in.x0(1), 'm', 'mm'), unit_conv(in.x0(2), 'm/s', 'mm/s'));

    case {'step_ym', 'step_F', 'step_u', 'step_xdd', 'step_va'}
        sig = parts{2};
        amp = pick_amp(opt, sig);
        ts = opt.t_s;
        in.signal = sig;
        in.fun = @(t) amp * (t >= ts);
        in.dfun = @(t) zeros(size(t));
        in.t_breaks = ts;
        in.break_jumps = amp;
        in.amp = amp;
        in.t_s = ts;
        in.desc = sprintf('%s step %s at %g s', sig, fmt_amp(sig, amp), ts);

    case {'sine_ym', 'sine_F', 'sine_u', 'sine_xdd', 'sine_va'}
        sig = parts{2};
        amp = pick_amp(opt, sig);
        if isnan(opt.f)
            error('make_input:missingOption', 'Sine input needs f [Hz].');
        end
        w = 2*pi*opt.f;
        in.signal = sig;
        in.fun = @(t) amp * sin(w*t);
        in.dfun = @(t) amp * w * cos(w*t);
        in.amp = amp;
        in.f = opt.f;
        in.desc = sprintf('%s sine %s at %g Hz', sig, fmt_amp(sig, amp), opt.f);

    case 'motor_crank'
        if exist('motor_to_ym', 'file') ~= 2
            error('make_input:needsMotorToYm', ...
                '''motor_crank'' needs motor_to_ym.m, which is built in S3.5.');
        end
        error('make_input:needsMotorToYm', ...
            'Call motor_to_ym(p, u_in, tspan) directly to build a crank input (S3.5).');

    case 'array'
        if isempty(opt.t) || isempty(opt.y)
            error('make_input:missingOption', 'Array input needs t and y.');
        end
        sig = char(opt.signal);
        t = opt.t(:);
        y = opt.y(:);
        if numel(t) ~= numel(y) || any(diff(t) <= 0)
            error('make_input:badArray', 't and y must be the same length and t strictly increasing.');
        end
        G = griddedInterpolant(t, y, 'linear', 'nearest');
        dG = griddedInterpolant(t, gradient(y, t), 'linear', 'nearest');
        in.signal = sig;
        in.fun = @(tt) G(tt);
        in.dfun = @(tt) dG(tt);
        in.desc = sprintf('%s array input (%d samples, %g-%g s)', sig, numel(t), t(1), t(end));

    otherwise
        error('make_input:unknownKind', ['Unknown input kind "%s". Known: free, step_ym, step_F, ' ...
            'step_u, step_xdd, step_va, sine_ym, sine_F, sine_u, sine_xdd, sine_va, motor_crank, array.'], kind);
end
if strcmp(form, 'step') || strcmp(form, 'sine') || strcmp(kind, 'array')
    in.signal_units = units_of(in.signal);
end
% initial state defaults (non-free kinds start at rest unless told otherwise)
in.x0(isnan(in.x0)) = 0;

% named aliases
if ~strcmp(in.signal, 'none')
    in.(in.signal) = in.fun;
    if strcmp(in.signal, 'ym')
        in.dym = in.dfun;
    end
end
end

% =========================================================================
function opt = parse_options(args)
opt = struct('x0', NaN, 'v0', NaN, 'Y0', NaN, 'F0', NaN, 'u0', NaN, 'A', NaN, 'Fa', NaN, ...
    'amp', NaN, 'f', NaN, 't_s', 0, 't', [], 'y', [], 'signal', 'ym');
if mod(numel(args), 2) ~= 0
    error('make_input:badOption', 'Options must be name/value pairs.');
end
for i = 1:2:numel(args)
    name = char(args{i});
    if ~isfield(opt, name)
        error('make_input:unknownOption', 'Unknown option "%s".', name);
    end
    opt.(name) = args{i+1};
end
end

function amp = pick_amp(opt, sig)
% Accept the plan's specific names, or the generic 'amp'.
specific = struct('ym', {{'Y0', 'A'}}, 'F', {{'F0', 'Fa'}}, 'u', {{'u0'}}, 'xdd', {{}}, 'va', {{}});
amp = opt.amp;
names = specific.(sig);
for i = 1:numel(names)
    if ~isnan(opt.(names{i}))
        amp = opt.(names{i});
    end
end
if isnan(amp)
    error('make_input:missingOption', 'Input "%s" needs an amplitude.', sig);
end
end

function u = units_of(sig)
switch sig
    case 'ym';  u = 'm';
    case 'F';   u = 'N';
    case 'u';   u = 'unit command';
    case 'xdd'; u = 'm/s^2';
    case 'va';  u = 'V';
    otherwise;  u = '-';
end
end

function s = fmt_amp(sig, amp)
switch sig
    case 'ym';  s = sprintf('%g mm', unit_conv(amp, 'm', 'mm'));
    case 'F';   s = sprintf('%g N', amp);
    case 'u';   s = sprintf('%g (command)', amp);
    case 'xdd'; s = sprintf('%g m/s^2', amp);
    case 'va';  s = sprintf('%g V', amp);
end
end
