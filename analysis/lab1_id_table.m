function T = lab1_id_table(L1, fk)
%LAB1_ID_TABLE  Lab 1 identification table, raw vs offset-corrected (S2.5).
%   T = lab1_id_table(L1, fk)     L1 = load_lab1_peaks(), fk = fit_k_mextra(L1)
%
%   One row per trial: trial, load_kg, springs, m_kg (= load + m_extra), n_peaks,
%   Td_s, wd_rad_s, delta_raw, zeta_raw, delta_corr, zeta_corr, wn_raw_rad_s, wn_corr_rad_s,
%   k_raw_N_m, k_corr_N_m, c_raw_N_s_m, c_corr_N_s_m, valid, flags, source.
%   "raw" = peaks measured from sensor zero (what the Lab 1 report used; zeta biased low).
%   "corr" = peaks measured from the rest level (offset removed).
%   k = m wn^2 and c = 2 m zeta wn use the total moving mass m = load + m_extra.
%   Every number comes from log_decrement; nothing is typed in.
%   Source label: REAL OSCAR 7 (Lab 1 peaks).

n = numel(L1.trials);
rows = cell(n, 1);
for i = 1:n
    tr = L1.trials(i);
    m = tr.load_kg + fk.m_extra;
    r = log_decrement(tr.t_s, tr.peaks_raw_mm, m);
    c = log_decrement(tr.t_s, tr.peaks_corr_mm, m, 'clipped', tr.clipped);
    flags = {};
    if tr.clipped
        flags{end+1} = sprintf('clipped first peak (%.2f mm ceiling)', L1.clip_level_mm); %#ok<AGROW>
    end
    if tr.rest_approx
        flags{end+1} = 'rest level approximate'; %#ok<AGROW>
    end
    if strcmp(tr.label, 'D2')
        flags{end+1} = sprintf(['Fig 9 values (D6), Appendix 4 row rejected; peak times approximate: ' ...
            'Td from times %.4f s vs caption mean %.5f s'], c.Td, tr.Td_caption_s); %#ok<AGROW>
    end
    if ~c.valid
        flags{end+1} = c.reason; %#ok<AGROW>
    end
    rows{i} = {tr.label, tr.load_kg, tr.springs, m, numel(tr.peaks_raw_mm), c.Td, c.wd, ...
        r.delta, r.zeta, c.delta, c.zeta, r.wn, c.wn, r.k, c.k, r.c, c.c, c.valid, ...
        strjoin(flags, '; '), L1.label};
end
rows = vertcat(rows{:});
T = cell2table(rows, 'VariableNames', {'trial', 'load_kg', 'springs', 'm_kg', 'n_peaks', ...
    'Td_s', 'wd_rad_s', 'delta_raw', 'zeta_raw', 'delta_corr', 'zeta_corr', 'wn_raw_rad_s', ...
    'wn_corr_rad_s', 'k_raw_N_m', 'k_corr_N_m', 'c_raw_N_s_m', 'c_corr_N_s_m', 'valid', ...
    'flags', 'source'});
end
