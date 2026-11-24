function id7 = identify_oscar7(action)
%IDENTIFY_OSCAR7  Run the Lab 1 identification once (cached) and return OSCAR 7's parameters (S2.9).
%   id7 = identify_oscar7()           cached result
%   id7 = identify_oscar7('refresh')  recompute (e.g. after editing oscar7_measured.m)
%
%   Chain: load_lab1_peaks -> fit_k_mextra (S2.4) -> log_decrement (S2.3).
%   Outputs (SI):
%     m_extra [kg]        cart + fixtures (everything that moves except the load)
%     k_small [N/m]       small-spring pair
%     k0_medium [N/m]     medium-spring pair = (1.2 + m_extra) * wn_B2^2
%     m_1200 [kg]         1.2 kg load + m_extra
%     zeta_medium, wn_medium   B2 offset-corrected zeta and wn
%     c0_medium [N*s/m]   EQUIVALENT VISCOUS damping (friction folded in) = 2 m zeta wn from B2.
%                         Use it with friction OFF (decision D9).
%     small(i)            per small-spring run: label, load_kg, m, zeta_corr, c0, clipped
%     k_band, m_extra_band, k0_band (and *_worst)   from fit_k_mextra
%     source.<field>      provenance string per value ("fit", or "measured" from oscar7_measured.m)
%     crosscheck          fitted values kept when a measured value replaces them
%     fk                  full fit_k_mextra output
%   [EXT] c0_viscous and Fc (mixed-damping split) are not computed yet (DESIGN_LOG S2.7).
%   Never types numbers in: everything is computed from data/lab1.

persistent cache
if nargin > 0 && strcmp(action, 'refresh')
    cache = [];
end
if ~isempty(cache)
    id7 = cache;
    return
end

L1 = load_lab1_peaks();
fk = fit_k_mextra(L1);
M = oscar7_measured();
src = 'REAL OSCAR 7 (Lab 1): ';

id7 = struct();
id7.fk = fk;
id7.crosscheck = struct();
id7.m_extra = fk.m_extra;
id7.source.m_extra = [src '1/wn^2 fit (fit_k_mextra)'];
id7.k_small = fk.k_small;
id7.source.k_small = [src '1/wn^2 fit (fit_k_mextra)'];
if isfinite(M.cart_mass_kg)                                   % F1
    id7.crosscheck.m_extra_fit = fk.m_extra;
    id7.m_extra = M.cart_mass_kg;
    id7.source.m_extra = ['measured: ' M.cart_mass_source];
end
if isfinite(M.k_small_N_m)                                    % F2
    id7.crosscheck.k_small_fit = fk.k_small;
    id7.k_small = M.k_small_N_m;
    id7.source.k_small = ['measured: ' M.k_small_source];
end

id7.m_1200 = 1.2 + id7.m_extra;
id7.source.m_1200 = '1.2 kg load + m_extra';
id7.zeta_medium = fk.zeta_medium;
id7.wn_medium = fk.wn_medium;
id7.source.zeta_medium = [src fk.medium_trial ' offset-corrected log decrement'];
id7.k0_medium = id7.m_1200 * fk.wn_medium^2;
id7.source.k0_medium = [src '(1.2 kg + m_extra) * wn_' fk.medium_trial '^2'];
if isfinite(M.k0_medium_N_m)                                  % F3
    id7.crosscheck.k0_medium_fit = id7.k0_medium;
    id7.k0_medium = M.k0_medium_N_m;
    id7.source.k0_medium = ['measured: ' M.k0_medium_source];
end
id7.c0_medium = 2 * id7.m_1200 * fk.zeta_medium * sqrt(id7.k0_medium / id7.m_1200);
id7.source.c0_medium = [src 'equivalent viscous, 2 m zeta wn with ' fk.medium_trial ...
    ' corrected zeta (friction folded in; use with friction OFF, D9)'];

% small-spring runs: c0 from each run's own corrected zeta
small = L1.trials(strcmp({L1.trials.springs}, 'small'));
id7.small = struct('label', {}, 'load_kg', {}, 'm', {}, 'zeta_corr', {}, 'c0', {}, 'clipped', {});
for i = 1:numel(small)
    m = small(i).load_kg + id7.m_extra;
    z = log_decrement(small(i).t_s, small(i).peaks_corr_mm, m, 'clipped', small(i).clipped).zeta;
    id7.small(i) = struct('label', small(i).label, 'load_kg', small(i).load_kg, 'm', m, ...
        'zeta_corr', z, 'c0', 2*z*sqrt(m*id7.k_small), 'clipped', small(i).clipped);
end

id7.k_band = fk.k_band;              id7.k_band_worst = fk.k_band_worst;
id7.m_extra_band = fk.m_extra_band;  id7.m_extra_band_worst = fk.m_extra_band_worst;
id7.k0_band = fk.k0_band;            id7.k0_band_worst = fk.k0_band_worst;
id7.label = L1.label;
cache = id7;
end
