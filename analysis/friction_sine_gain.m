function S = friction_sine_gain(p, A, f, opts)
%FRICTION_SINE_GAIN  Gain and phase X/Ym of the engaged cart at one amplitude, from an ode45 sine run.
%   S = friction_sine_gain(p, A, f)
%   S = friction_sine_gain(p, A, f, opts)
%
%   Integrates the engaged cart (oscar_simulate, ode45) with ym = A sin(2 pi f t) and fits the last
%   opts.cycles cycles of ym and x with frf_from_timeseries (sine-cosine fit at the known f).
%   Friction is kept exactly as set in p. With friction ON the result is a DESCRIBING gain:
%       'coulomb_stick'  gain depends on A (nonlinear), phase too;
%       'eqviscous'      with FIXED p.fric.Xref and p.fric.wref it is a linear damper, so the
%                        gain does not depend on A. With Xref = NaN (automatic, Xref = |H|*A)
%                        c_eq ~ 1/A and the gain depends on A like a describing function.
%   This function only calls oscar_simulate and frf_from_timeseries; no equations here.
%
%   Inputs:  p     params struct (engaged)
%            A     ym amplitude [m];  f  frequency [Hz]
%            opts  optional: t_end [s] (default 30; the friction-free transient decays as exp(-c0 t/2m)), cycles (5, last ones fitted)
%   Outputs: S     struct: G [m/m] gain X/Ym, phi_deg [deg], A [m], f [Hz], c_eq [N*s/m] (eqviscous, else NaN),
%                  n_stick (stick events, 0 unless coulomb_stick), nsteps (ode45), t_discard [s],
%                  input_name 'ym [m]', output_name 'x [m]', label source_label('MODEL_ASSUMED')
%   Source: Lab 2 manual §9 (fit); handout §8.1; plan S3.9. Input ym, output x (never X/U or X/F).

if nargin < 4 || isempty(opts); opts = struct(); end
if ~isfield(opts, 't_end');  opts.t_end = 30;  end
if ~isfield(opts, 'cycles'); opts.cycles = 5;  end
res = oscar_simulate(p, make_input('sine_ym', 'A', A, 'f', f), [0 opts.t_end]);
k = res.t >= opts.t_end - opts.cycles/f;
[G, phi, fit] = frf_from_timeseries(res.t(k), res.ym(k), res.x(k), f); %#ok<ASGLU>
S = struct('G', G, 'phi_deg', phi, 'A', A, 'f', f, 'c_eq', NaN, 'n_stick', 0, ...
    'nsteps', res.nsteps, 't_discard', opts.t_end - opts.cycles/f, ...
    'input_name', 'ym [m]', 'output_name', 'x [m]', 'label', source_label('MODEL_ASSUMED'));
if isfield(res, 'c_eq') && ~isempty(res.c_eq); S.c_eq = res.c_eq(1); end
if ~isempty(res.stick); S.n_stick = res.stick.n_stick; end
end
