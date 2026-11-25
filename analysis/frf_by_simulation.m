function F = frf_by_simulation(p, ioType, f_list, opts)
%FRF_BY_SIMULATION  FRF from ode45 sine runs: the independent check of frf_theory (handout §12).
%   F = frf_by_simulation(p, ioType, f_list)
%   F = frf_by_simulation(p, ioType, f_list, opts)
%
%   For each frequency: build a sine input with make_input, integrate with oscar_simulate
%   (ode45), discard the transient, and fit the last opts.cycles cycles of input and output
%   with frf_from_timeseries. No transfer function is used to produce the result; the
%   theoretical denominator is used only to choose how long the transient lasts.
%
%   Inputs:
%     p       params struct (oscar_params). The configuration is set here from ioType
%             (p.engaged, p.caseC); friction settings are kept as given, so with friction ON
%             the result is the amplitude-dependent describing gain, not a linear FRF.
%     ioType  'Omega/U'    subsystem 'motor',      input sine_u,   output w      [rad/s per unit]
%             'Theta/U'    subsystem 'motor',      input sine_u,   output theta  [rad per unit]
%             'X/Ym'       subsystem 'cart',       input sine_ym,  output x      [m/m] (engaged, required)
%             'X/Ym_caseC' subsystem 'cart',       input sine_ym,  output x      [m/m] (engaged, Case C, EXT)
%             'X/F'        subsystem 'cart',       input sine_F,   output x      [m/N] (disengaged, Case A)
%             'Ahat/Xdd'   subsystem 'accel_only', input sine_xdd, output a_hat  [-]
%             'Vf/Va'      subsystem 'rc_only',    input sine_va,  output vf     [-]
%     f_list  excitation frequencies [Hz] (vector, > 0)
%     opts    optional struct: amp (input amplitude; defaults u 0.1, ym 0.01 m, F 1 N,
%             xdd 1 m/s^2, va 1 V), cycles (5), t_settle_min (5 s), n_tau (10)
%
%   Transient discarded: max(t_settle_min, n_tau * slowest time constant), the slowest time
%   constant being 1/min(-Re(pole)) over the nonzero poles of frf_theory(...).den.
%
%   Output F (column vectors): f [Hz], w [rad/s], H (complex), mag, phase_deg (unwrapped
%     across f_list, lag negative), units, input_name, output_name, ioType, nsteps (per f),
%     t_discard [s] (per f), fit (struct array from frf_from_timeseries),
%     label 'MODEL (ode45 sine runs)', src.
%   Source: plan S4.2; Lab 2 manual §9 (same sine-cosine method as the TA simulator).

if nargin < 4 || isempty(opts)
    opts = struct();
end
d = struct('amp', [], 'cycles', 5, 't_settle_min', 5, 'n_tau', 10);
fn = fieldnames(d);
for i = 1:numel(fn)
    if ~isfield(opts, fn{i}); opts.(fn{i}) = d.(fn{i}); end
end

ioType = char(ioType);
switch ioType
    case {'Omega/U', 'Theta/U'}
        sub = 'motor'; kind = 'sine_u'; amp0 = 0.1;
        out = 'w';
        if strcmp(ioType, 'Theta/U'); out = 'theta'; end
    case {'X/Ym', 'X/Ym_caseC'}
        sub = 'cart'; kind = 'sine_ym'; amp0 = 0.010; out = 'x';
        p.engaged = true;
        p.caseC = strcmp(ioType, 'X/Ym_caseC');
    case 'X/F'
        sub = 'cart'; kind = 'sine_F'; amp0 = 1; out = 'x';
        p.engaged = false;
        p.caseC = false;
    case 'Ahat/Xdd'
        sub = 'accel_only'; kind = 'sine_xdd'; amp0 = 1; out = 'ahat';
    case 'Vf/Va'
        sub = 'rc_only'; kind = 'sine_va'; amp0 = 1; out = 'vf';
    otherwise
        error('frf_by_simulation:unsupportedIoType', ['ioType "%s" is not supported by simulation. ' ...
            'Supported: Omega/U, Theta/U, X/Ym, X/Ym_caseC, X/F, Ahat/Xdd, Vf/Va.'], ioType);
end
amp = opts.amp;
if isempty(amp); amp = amp0; end

% transient length from the slowest nonzero pole of the theoretical denominator
T = frf_theory(p, 1, ioType);
r = roots(T.den);
r = r(abs(r) > 1e-12);
tauSlow = max(1 ./ (-real(r)));
tDiscard = max(opts.t_settle_min, opts.n_tau * tauSlow);

f_list = f_list(:);
n = numel(f_list);
H = zeros(n, 1); ph = zeros(n, 1); nsteps = zeros(n, 1); tdis = zeros(n, 1);
fits = struct([]);
for k = 1:n
    f = f_list(k);
    if ~(f > 0)
        error('frf_by_simulation:badFrequency', 'Frequencies must be > 0 Hz.');
    end
    tf = tDiscard + opts.cycles/f;
    simOpts = struct('subsystem', sub, 'dt', min(1e-3, 1/(100*f)));
    res = oscar_simulate(p, make_input(kind, 'amp', amp, 'f', f), [0 tf], simOpts);
    keep = res.t >= tf - opts.cycles/f - 1e-12;
    [G, phiDeg, fit] = frf_from_timeseries(res.t(keep), res.input(keep), res.(out)(keep), f);
    H(k) = G * exp(1i*deg2rad(phiDeg));
    ph(k) = phiDeg;
    nsteps(k) = res.nsteps;
    tdis(k) = tDiscard;
    if isempty(fits); fits = fit; else; fits(k) = fit; end
end

% unwrap across frequency (sorted order), then anchor to the theoretical phase at the
% first frequency so a whole-curve 360 deg offset can never appear
[fs, order] = sort(f_list);
phs = rad2deg(unwrap(deg2rad(ph(order))));
Tref = frf_theory(p, 2*pi*fs(1), ioType);
phs = phs - 360*round((phs(1) - Tref.phase_deg)/360);
ph(order) = phs;

F = struct('f', f_list, 'w', 2*pi*f_list, 'H', H, 'mag', abs(H), 'phase_deg', ph, ...
    'units', T.units, 'input_name', T.input_name, 'output_name', T.output_name, 'ioType', ioType, ...
    'nsteps', nsteps, 't_discard', tdis, 'fit', fits, 'amp', amp, ...
    'label', [source_label('MODEL') ' (ode45 sine runs)'], 'src', p.src);
end
