function p = oscar_params(name, varargin)
%OSCAR_PARAMS  Build the parameter struct p for a named preset.
%   p = oscar_params(name)
%   p = oscar_params(name, 'm', 1.5, 'fric.Fc', 0.3, ...)   overrides (dotted paths allowed)
%
%   Every numeric field carries its units and its source:
%     p.units.<key>, p.src.<key>   where <key> = field path joined by '_' (p.fric.Fc -> 'fric_Fc').
%   Source strings start with one of: TA SIMULATION / MODEL / ILLUSTRATIVE / ASSUMED /
%   REAL OSCAR 7 / user override.
%
%   Fields (all SI):
%     m [kg]        total moving mass of the cart (cart + load)
%     k0 [N/m]      spring(s) between wall and cart. For Case A (TA Part A) this is the TOTAL k = k1 + k2
%     c0 [N*s/m]    viscous damping to ground. For Case A this is the TA's c
%     kc [N/m]      coupling stiffness motor-side -> cart (handout kc; Lab 2 manual km). 0 when disengaged
%     cm [N*s/m]    coupling damping, used only when caseC = true (Lab 2 Case C extension)
%     caseC         logical, include cm*(dym - xd) in the coupling (EXT)
%     engaged       logical, motor/cable coupling engaged
%     fric.on       logical; fric.model 'eqviscous' | 'coulomb_stick' | 'coulomb_tanh'
%     fric.Fc [N]   Coulomb force level; fric.Xref [m] amplitude for eqviscous (NaN = automatic);
%     fric.wref [rad/s] frequency for eqviscous (NaN = automatic); fric.eps [m/s] tanh velocity scale
%     acc.wa [rad/s], acc.za [-]      virtual accelerometer natural frequency and damping
%     rc.R [ohm], rc.C [F]            RC low-pass filter
%     sens.g [V/(m/s^2)]              accelerometer output scaling to volts
%     sens.dist_amp [V], sens.dist_f [Hz]   optional disturbance tone (default off)
%     mot.tau [s], mot.K [rad/s per unit command], mot.A [m]   DC motor + crank radius
%     label         banner source label (source_label.m)
%     name          preset name
%
%   Presets (IMPLEMENTATION_PLAN.md S1.1):
%     ta_partA_c4, ta_partA_c20      TA Part A direct-force cart, m 1, k 80, c 4 / 20
%     ta_engaged_required            TA engaged cart, required model (cm = 0), k0 40, c0 0.8, kc 40
%     ta_caseC                       TA Case C, adds cm = 1.2 (EXT)
%     illustrative_appendixA         handout Appendix A numbers, ILLUSTRATIVE only
%     demo_underdamped / _critical / _overdamped   OSCAR 7 m, k0 with zeta = 0.2 / 1 / 2 (MODEL)
%     oscar7_1200g_medium (default)  OSCAR 7, 1.2 kg load, medium springs; c0 equivalent viscous
%                                    (friction folded in, use with friction OFF, D9); kc ASSUMED = k0
%     oscar7_600g_small / _800g_small / _1200g_small   small springs, c0 from each run's corrected zeta
%   OSCAR 7 values are COMPUTED by identify_oscar7 (Lab 1 data), never typed in. Their label is
%   MODEL: a simulation with parameters identified from REAL OSCAR 7 data is still a model.
%
%   Source: IMPLEMENTATION_PLAN.md §4.4, S1.1; PHYSICS_NOTES.md §9.

if nargin < 1
    name = 'ta_engaged_required';
end
name = char(name);
p = defaults();
p.name = name;

ta = 'TA SIMULATION (simulator setting, docs/reference/TA_lab2_simulator.html)';
illus = 'ILLUSTRATIVE (handout Appendix A; not an OSCAR value)';

switch name
    case {'ta_partA_c4', 'ta_partA_c20'}
        c = 4;
        if strcmp(name, 'ta_partA_c20'); c = 20; end
        p = setf(p, 'm',  1,  'kg',    ta);
        p = setf(p, 'k0', 80, 'N/m',   [ta ', k1 + k2 = 40 + 40']);
        p = setf(p, 'c0', c,  'N*s/m', ta);
        p = setf(p, 'kc', 0,  'N/m',   'MODEL (Case A: no coupling, force applied directly)');
        p = setf(p, 'engaged', false, '-', 'MODEL (Case A direct force)');
        p.label = source_label('TA_SIM');

    case {'ta_engaged_required', 'ta_caseC'}
        p = setf(p, 'm',  1,   'kg',    ta);
        p = setf(p, 'k0', 40,  'N/m',   ta);
        p = setf(p, 'c0', 0.8, 'N*s/m', ta);
        p = setf(p, 'kc', 40,  'N/m',   [ta ' (km)']);
        p = setf(p, 'engaged', true, '-', 'MODEL (engaged configuration)');
        if strcmp(name, 'ta_caseC')
            p = setf(p, 'cm', 1.2, 'N*s/m', ta);
            p = setf(p, 'caseC', true, '-', 'MODEL (Lab 2 Case C extension, EXT)');
        end
        p.label = source_label('TA_SIM');

    case 'illustrative_appendixA'
        p = setf(p, 'm',  1,   'kg',    illus);
        p = setf(p, 'k0', 400, 'N/m',   illus);
        p = setf(p, 'c0', 8,   'N*s/m', illus);
        p = setf(p, 'kc', 800, 'N/m',   illus);
        p = setf(p, 'engaged', true, '-', illus);
        p.label = source_label('ILLUSTRATIVE');

    case {'demo_underdamped', 'demo_critical', 'demo_overdamped'}
        zetas = struct('demo_underdamped', 0.2, 'demo_critical', 1, 'demo_overdamped', 2);
        zeta = zetas.(name);
        [m, k0, srcM, srcK] = oscar7_mass_stiffness();
        p = setf(p, 'm',  m,  'kg',  srcM);
        p = setf(p, 'k0', k0, 'N/m', srcK);
        p = setf(p, 'c0', 2*zeta*sqrt(m*k0), 'N*s/m', ...
            sprintf('MODEL (chosen for zeta = %g: c0 = 2*zeta*sqrt(m*k0))', zeta));
        p = setf(p, 'kc', 0, 'N/m', 'MODEL (disengaged)');
        p = setf(p, 'engaged', false, '-', 'MODEL (disengaged)');
        p.label = source_label('MODEL');

    case 'oscar7_1200g_medium'
        id7 = identify_oscar7();
        p = setf(p, 'm',  id7.m_1200,    'kg',    [id7.source.m_1200 ' (' id7.source.m_extra ')']);
        p = setf(p, 'k0', id7.k0_medium, 'N/m',   id7.source.k0_medium);
        p = setf(p, 'c0', id7.c0_medium, 'N*s/m', id7.source.c0_medium);
        p = setf(p, 'kc', id7.k0_medium, 'N/m', ...
            'ASSUMED (kc not identifiable for OSCAR 7: no engaged OSCAR data; default = k0, adjustable)');
        p = setf(p, 'engaged', false, '-', 'MODEL (Lab 1 configuration: disengaged)');
        p.label = source_label('MODEL');

    case {'oscar7_600g_small', 'oscar7_800g_small', 'oscar7_1200g_small'}
        id7 = identify_oscar7();
        loads = struct('oscar7_600g_small', 0.6, 'oscar7_800g_small', 0.8, 'oscar7_1200g_small', 1.2);
        run = id7.small([id7.small.load_kg] == loads.(name));
        p = setf(p, 'm',  run.m,       'kg',  sprintf('%g kg load + m_extra (%s)', run.load_kg, id7.source.m_extra));
        p = setf(p, 'k0', id7.k_small, 'N/m', id7.source.k_small);
        clip = '';
        if run.clipped
            clip = '; first peak clipped at 41.08 mm, so zeta is biased low';
        end
        p = setf(p, 'c0', run.c0, 'N*s/m', sprintf(['REAL OSCAR 7 (Lab 1): equivalent viscous, ' ...
            '2 zeta sqrt(m k) with %s corrected zeta %.4f%s'], run.label, run.zeta_corr, clip));
        p = setf(p, 'kc', 0, 'N/m', 'MODEL (disengaged)');
        p = setf(p, 'engaged', false, '-', 'MODEL (Lab 1 configuration: disengaged)');
        p.label = source_label('MODEL');

    otherwise
        error('oscar_params:unknownPreset', ...
            'Unknown preset "%s". Known: %s.', name, strjoin(preset_names(), ', '));
end

% ---- user overrides -----------------------------------------------------
if mod(numel(varargin), 2) ~= 0
    error('oscar_params:badOverride', 'Overrides must be name/value pairs.');
end
for i = 1:2:numel(varargin)
    path = char(varargin{i});
    parts = strsplit(path, '.');
    if ~isfield_path(p, parts) || any(strcmp(parts{1}, {'src', 'units', 'label', 'name'}))
        error('oscar_params:unknownField', 'Unknown parameter "%s".', path);
    end
    key = strjoin(parts, '_');
    p = setf(p, path, varargin{i+1}, p.units.(key), 'user override');
end
end

% =========================================================================
function names = preset_names()
names = {'ta_partA_c4', 'ta_partA_c20', 'ta_engaged_required', 'ta_caseC', ...
    'illustrative_appendixA', 'demo_underdamped', 'demo_critical', 'demo_overdamped', ...
    'oscar7_1200g_medium', 'oscar7_600g_small', 'oscar7_800g_small', 'oscar7_1200g_small'};
end

function p = defaults()
% Fields shared by every preset. Preset code overrides the cart values.
p = struct();
p.src = struct();
p.units = struct();
p.label = '';
p.name = '';
nd = 'MODEL (not used by this preset)';
p = setf(p, 'm', 1, 'kg', nd);
p = setf(p, 'k0', 0, 'N/m', nd);
p = setf(p, 'c0', 0, 'N*s/m', nd);
p = setf(p, 'kc', 0, 'N/m', nd);
p = setf(p, 'cm', 0, 'N*s/m', 'MODEL (required model has no cable damping)');
p = setf(p, 'caseC', false, '-', 'MODEL (required model; Case C is EXT)');
p = setf(p, 'engaged', false, '-', nd);

fr = 'MODEL (friction default)';
p = setf(p, 'fric.on', false, '-', 'MODEL (friction OFF by default)');
p = setf(p, 'fric.model', 'eqviscous', '-', 'MODEL (eqviscous = required model; coulomb_stick, coulomb_tanh = EXT)');
p = setf(p, 'fric.Fc', 0, 'N', fr);
p = setf(p, 'fric.Xref', NaN, 'm', 'MODEL (NaN = automatic, set in oscar_simulate)');
p = setf(p, 'fric.wref', NaN, 'rad/s', 'MODEL (NaN = automatic, set in oscar_simulate)');
p = setf(p, 'fric.eps', 1e-3, 'm/s', 'MODEL (tanh smoothing scale, handout smooth Coulomb)');

sens = 'ILLUSTRATIVE (simulated sensor value, not MPU-6050 settings)';
p = setf(p, 'acc.wa', 800, 'rad/s', sens);
p = setf(p, 'acc.za', 0.02, '-', sens);
p = setf(p, 'rc.R', 1e4, 'ohm', 'ILLUSTRATIVE (virtual RC block, handout Appendix A)');
p = setf(p, 'rc.C', 1e-6, 'F', 'ILLUSTRATIVE (virtual RC block, handout Appendix A)');
p = setf(p, 'sens.g', 1, 'V/(m/s^2)', 'ASSUMED (documented scaling a_hat -> volts)');
p = setf(p, 'sens.dist_amp', 0, 'V', 'ILLUSTRATIVE (disturbance tone, default off)');
p = setf(p, 'sens.dist_f', 50, 'Hz', 'ILLUSTRATIVE (disturbance tone frequency)');

mot = 'ASSUMED (D8; motor tau, K unknown for OSCAR)';
p = setf(p, 'mot.tau', 0.05, 's', mot);
p = setf(p, 'mot.K', 50, 'rad/s per unit command', mot);
p = setf(p, 'mot.A', 0.010, 'm', 'ASSUMED (crank radius, as TA simulator A = 10 mm)');
end

function [m, k0, srcM, srcK] = oscar7_mass_stiffness()
% OSCAR 7, 1200 g load, medium springs, from identify_oscar7 (Lab 1 data).
id7 = identify_oscar7();
m = id7.m_1200;
k0 = id7.k0_medium;
srcM = [id7.source.m_1200 ' (' id7.source.m_extra ')'];
srcK = id7.source.k0_medium;
end

function p = setf(p, path, value, units, src)
% Set p.<path> = value and record units/src under the '_'-joined key.
parts = strsplit(path, '.');
key = strjoin(parts, '_');
if isscalar(parts)
    p.(parts{1}) = value;
else
    if ~isfield(p, parts{1}); p.(parts{1}) = struct(); end
    p.(parts{1}).(parts{2}) = value;
end
p.units.(key) = units;
p.src.(key) = src;
end

function tf = isfield_path(s, parts)
tf = true;
for i = 1:numel(parts)
    if ~isstruct(s) || ~isfield(s, parts{i})
        tf = false;
        return
    end
    s = s.(parts{i});
end
end
