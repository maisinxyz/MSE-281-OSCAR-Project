function fk = fit_k_mextra(L1, varargin)
%FIT_K_MEXTRA  Small-spring stiffness and the cart's own mass from 1/wn^2 vs load mass (Lab 1).
%   fk = fit_k_mextra(L1)                          L1 = load_lab1_peaks()
%   fk = fit_k_mextra(L1, 'medium_trial', 'B2', 'dT', 0.005)
%
%   Model: wn^2 = k / (m_load + m_extra)   =>   1/wn^2 = m_load/k + m_extra/k   (a straight line)
%   Least squares over the three small-spring runs (A3 0.6 kg, A1_C1 0.8 kg, A2 1.2 kg):
%     slope = 1/k,  intercept = m_extra/k   =>   k_small = 1/slope,  m_extra = intercept/slope.
%   wn per run = wd/sqrt(1 - zeta^2) with wd = 2*pi/(t2 - t1) and zeta from the
%   OFFSET-CORRECTED log decrement. With that choice a viscous model built from (m, k, c)
%   reproduces the measured period exactly. alt_raw_zeta repeats everything with the raw-peak
%   zeta (the Lab 1 report's choice) for comparison.
%   Then k0_medium = (1.2 kg + m_extra) * wn_medium^2 from the medium-spring run (default B2).
%
%   Uncertainty:
%     k_band, m_extra_band   Td of ONE run at a time moved by +/- dT (0.005 s), others nominal
%     k_band_worst, m_extra_band_worst   every combination of Td +/- dT on all three runs
%     two_point              the three two-point fits (pairs of runs)
%     k0_band                one-at-a-time Td perturbations (small runs and the medium run)
%     k0_band_worst          every combination, propagated through m_extra into k0
%   Outputs (SI): k_small [N/m], m_extra [kg], k_band, m_extra_band, two_point.{pairs,k,m_extra},
%     m_1200 [kg], wn_medium [rad/s], zeta_medium, k0_medium [N/m], k0_band, per_run table,
%     used_trials, medium_trial, alt_raw_zeta, alt_wd_only (wn = wd, zeta ignored),
%     assumptions, units, label.

opt = struct('medium_trial', 'B2', 'dT', 0.005, 'load_medium', 1.2);
for i = 1:2:numel(varargin)
    opt.(varargin{i}) = varargin{i+1};
end

small = L1.trials(strcmp({L1.trials.springs}, 'small'));
[~, order] = sort([small.load_kg]);
small = small(order);
nRun = numel(small);
mLoad = [small.load_kg]';
Td = zeros(nRun, 1); zc = Td; zr = Td;
for i = 1:nRun
    c = log_decrement(small(i).t_s, small(i).peaks_corr_mm, [], 'clipped', small(i).clipped);
    r = log_decrement(small(i).t_s, small(i).peaks_raw_mm, []);
    Td(i) = c.Td; zc(i) = c.zeta; zr(i) = r.zeta;
end
med = L1.trials(strcmp({L1.trials.label}, opt.medium_trial));
cm = log_decrement(med.t_s, med.peaks_corr_mm, []);
rm = log_decrement(med.t_s, med.peaks_raw_mm, []);

fk = struct();
fk.used_trials = {small.label};
fk.medium_trial = opt.medium_trial;
[fk.k_small, fk.m_extra] = line_fit(mLoad, wn_of(Td, zc));

% ---- Td +/- dT bands ---------------------------------------------------------
steps = [-1 0 1] * opt.dT;
% (a) one run at a time
kO = []; mO = []; k0O = [];
for i = 1:nRun
    for s = steps([1 3])
        T = Td; T(i) = T(i) + s;
        [kO(end+1), mO(end+1)] = line_fit(mLoad, wn_of(T, zc)); %#ok<AGROW>
        k0O(end+1) = (opt.load_medium + mO(end)) * cm.wn^2; %#ok<AGROW>
    end
end
for s = steps([1 3])
    k0O(end+1) = (opt.load_medium + fk.m_extra) * wn_of(cm.Td + s, cm.zeta)^2; %#ok<AGROW>
end
fk.k_band = [min(kO) max(kO)];
fk.m_extra_band = [min(mO) max(mO)];
fk.k0_band = [min(k0O) max(k0O)];
% (b) worst case: every combination
[a, b, c3] = ndgrid(steps, steps, steps);
combos = [a(:) b(:) c3(:)];
kB = zeros(size(combos, 1), 1); mB = kB; k0B = [];
for j = 1:size(combos, 1)
    [kB(j), mB(j)] = line_fit(mLoad, wn_of(Td + combos(j, :)', zc));
    for s = steps
        k0B(end+1) = (opt.load_medium + mB(j)) * wn_of(cm.Td + s, cm.zeta)^2; %#ok<AGROW>
    end
end
fk.k_band_worst = [min(kB) max(kB)];
fk.m_extra_band_worst = [min(mB) max(mB)];
fk.k0_band_worst = [min(k0B) max(k0B)];

% ---- two-point fits -------------------------------------------------------
pairs = nchoosek(1:nRun, 2);
fk.two_point.pairs = cell(size(pairs, 1), 1);
for j = 1:size(pairs, 1)
    ix = pairs(j, :);
    [fk.two_point.k(j), fk.two_point.m_extra(j)] = line_fit(mLoad(ix), wn_of(Td(ix), zc(ix)));
    fk.two_point.pairs{j} = sprintf('%s + %s', small(ix(1)).label, small(ix(2)).label);
end

% ---- medium springs --------------------------------------------------------
fk.m_1200 = opt.load_medium + fk.m_extra;
fk.zeta_medium = cm.zeta;
fk.wn_medium = cm.wn;
fk.k0_medium = fk.m_1200 * fk.wn_medium^2;

% ---- per-run table and raw-zeta alternative --------------------------------
fk.per_run = table({small.label}', mLoad, Td, 2*pi./Td, zr, zc, wn_of(Td, zr), wn_of(Td, zc), ...
    'VariableNames', {'trial', 'load_kg', 'Td_s', 'wd_rad_s', 'zeta_raw', 'zeta_corr', ...
    'wn_raw_rad_s', 'wn_corr_rad_s'});
[kr, mr] = line_fit(mLoad, wn_of(Td, zr));
fk.alt_raw_zeta = struct('k_small', kr, 'm_extra', mr, ...
    'k0_medium', (opt.load_medium + mr) * rm.wn^2, 'note', ...
    'wn from raw-peak zeta (Lab 1 report choice; zeta biased low). Shown for comparison only.');
z0 = zeros(nRun, 1);
[kw, mw] = line_fit(mLoad, wn_of(Td, z0));
mw2 = zeros(1, size(pairs, 1));
for j = 1:size(pairs, 1)
    [~, mw2(j)] = line_fit(mLoad(pairs(j, :)), wn_of(Td(pairs(j, :)), z0(pairs(j, :))));
end
fk.alt_wd_only = struct('k_small', kw, 'm_extra', mw, 'two_point_m_extra', mw2, 'note', ...
    'wn = wd (damping ignored). Reproduces the plan''s rough two-point values; comparison only.');

fk.assumptions = { ...
    'All small-spring runs used the same springs (stiffness never measured).', ...
    'Springs are massless (spring mass not included in the moving mass).', ...
    'Load masses are exact; m_extra is everything else that moves (cart, fixtures).', ...
    'First peaks of all three small-spring runs are clipped at 41.08 mm, so t1 and the corrected zeta are uncertain.', ...
    'Peak times are read to about 0.005 s (band uses Td +/- 0.005 s).', ...
    'wn uses the offset-corrected zeta; with dry friction zeta is amplitude-dependent, which shifts wn by under 1 %.'};
fk.units = struct('k_small', 'N/m', 'm_extra', 'kg', 'k0_medium', 'N/m', 'm_1200', 'kg', 'wn_medium', 'rad/s');
fk.label = source_label('REAL_OSCAR7');
end

% =========================================================================
function wn = wn_of(Td, zeta)
wn = (2*pi ./ Td) ./ sqrt(1 - zeta.^2);
end

function [k, mExtra] = line_fit(mLoad, wn)
% least squares 1/wn^2 = (1/k) m_load + m_extra/k
A = [mLoad(:) ones(numel(mLoad), 1)];
coef = A \ (1 ./ wn(:).^2);
k = 1 / coef(1);
mExtra = coef(2) / coef(1);
end
