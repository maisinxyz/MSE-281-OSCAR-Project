function df = lab1_dry_friction(L1, varargin)
%LAB1_DRY_FRICTION  Dry-friction evidence: corrected zeta vs amplitude, 1200 g medium runs (S2.7).
%   df = lab1_dry_friction(L1)            L1 = load_lab1_peaks()
%   df = lab1_dry_friction(L1, 'springs', 'medium', 'load_kg', 1.2)
%
%   Every consecutive corrected peak pair of every matching run gives one point:
%   amplitude = first peak of the pair [mm], zeta_corr = log decrement of the pair.
%   Points are sorted by decreasing amplitude.
%   Outputs: pair_label, amp_mm, zeta_corr, trend, explanation (cellstr), label.
%
%   Physics: viscous damping removes a constant FRACTION of the amplitude per cycle
%   (zeta independent of amplitude). Coulomb friction Fc removes a constant AMOUNT,
%   4 Fc / k0 per cycle, so the fraction lost (and the apparent zeta) grows as the
%   amplitude falls. Equivalent viscous damping at amplitude X and frequency w:
%   c_eq = 4 Fc / (pi w X) (equal energy dissipated per cycle).
%   Source label: REAL OSCAR 7 (Lab 1 peaks).

opt = struct('springs', 'medium', 'load_kg', 1.2);
for i = 1:2:numel(varargin)
    opt.(varargin{i}) = varargin{i+1};
end
sel = L1.trials(strcmp({L1.trials.springs}, opt.springs) & [L1.trials.load_kg] == opt.load_kg);
lab = {}; amp = []; zeta = [];
for i = 1:numel(sel)
    tr = sel(i);
    nP = numel(tr.peaks_corr_mm);
    for j = 1:nP - 1
        id = log_decrement(tr.t_s(j:j+1), tr.peaks_corr_mm(j:j+1), []);
        if ~id.valid; continue; end
        if nP > 2
            lab{end+1} = sprintf('%s (%d-%d)', tr.label, j, j+1); %#ok<AGROW>
        else
            lab{end+1} = tr.label; %#ok<AGROW>
        end
        amp(end+1) = tr.peaks_corr_mm(j); %#ok<AGROW>
        zeta(end+1) = id.zeta; %#ok<AGROW>
    end
end
[amp, order] = sort(amp(:), 'descend');
df.pair_label = lab(order)';
df.amp_mm = amp;
df.zeta_corr = zeta(order)';
if all(diff(df.zeta_corr) > 0)
    df.trend = 'zeta_corr increases as amplitude decreases';
elseif all(diff(df.zeta_corr) < 0)
    df.trend = 'zeta_corr decreases as amplitude decreases';
else
    df.trend = 'no monotonic trend';
end
df.explanation = { ...
    'Viscous damping removes a constant fraction of amplitude per cycle, so its zeta does not depend on amplitude.', ...
    'Coulomb (dry) friction removes a constant amount, 4*Fc/k0, per cycle, so smaller oscillations lose a larger fraction.', ...
    'A log decrement on such data gives an apparent zeta that rises as amplitude falls: one amplitude-independent zeta does not exist.', ...
    'Equivalent viscous damping at amplitude X and frequency w: c_eq = 4*Fc/(pi*w*X), from equal energy lost per cycle.'};
df.units = struct('amp_mm', 'mm', 'zeta_corr', '-');
df.label = L1.label;
end
