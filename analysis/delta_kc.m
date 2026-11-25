function R = delta_kc()
%DELTA_KC  S3.8: Delta k and Delta c for OSCAR 7 engaged vs disengaged: not reliably identifiable.
%   R = delta_kc()
%
%   Why it is not identifiable: the change in stiffness and damping caused by engaging the
%   motor/cable would need engaged data from OSCAR 7 itself. None exists. Lab 1 is our real
%   OSCAR 7 cart, disengaged, peak readings only. Lab 2 is the TA idealized simulation of a
%   different cart (k_total 80 N/m, vs OSCAR 7 k0 from Lab 1). So no number is reported.
%
%   Outputs (struct only, no table objects):
%     quantity      {'Delta k', 'Delta c'}
%     units         {'N/m', 'N*s/m'}
%     value_oscar7  [NaN NaN]        OSCAR 7 value: never invented (CLAUDE.md rule 7)
%     status        'not reliably identifiable'
%     reason        char: why (Lab 1 cart vs TA simulation cart, no engaged OSCAR 7 data);
%                   the 80 N/m and the OSCAR 7 k0 are read from oscar_params, not typed in
%     ta_setting_dk [N/m]    TA Case C kc = km = 40, from oscar_params('ta_caseC').kc
%     ta_setting_dc [N*s/m]  TA Case C cm = 1.2, from oscar_params('ta_caseC').cm
%     ta_label      source_label('TA_SIM') for the two TA settings
%     ta_note       char: the TA values are simulator settings, not identified results
%
%   Source: IMPLEMENTATION_PLAN.md S3.8; CLAUDE.md rules 6 and 7; Lab 2 manual Case C;
%   parameter values from oscar_params presets (ta_caseC, ta_partA_c4, oscar7_1200g_medium).

p7 = oscar_params('oscar7_1200g_medium');   % OSCAR 7 disengaged, k0 from Lab 1 (MODEL)
pB = oscar_params('ta_partA_c4');           % Lab 2 cart: k_total = k1 + k2
pC = oscar_params('ta_caseC');              % TA Case C simulator settings

R = struct();
R.quantity = {'Delta k', 'Delta c'};
R.units = {'N/m', 'N*s/m'};
R.value_oscar7 = [NaN NaN];
R.status = 'not reliably identifiable';
R.reason = sprintf([ ...
    'Lab 1 is our real OSCAR 7 cart, disengaged, peak readings only. ' ...
    'Lab 2 is a TA idealized simulation of a different cart (k_total %.0f N/m, vs OSCAR 7 k0 %.1f N/m from Lab 1). ' ...
    'No engaged OSCAR 7 data exists, so the change in stiffness and damping caused by engaging the motor/cable cannot be measured for OSCAR 7.'], ...
    pB.k0, p7.k0);
R.ta_setting_dk = pC.kc;
R.ta_setting_dc = pC.cm;
R.ta_label = source_label('TA_SIM');
R.ta_note = sprintf(['TA Case C settings (kc = km = %g N/m, cm = %g N*s/m) are simulator settings, ' ...
    'quoted for reference. They are not identified results.'], pC.kc, pC.cm);
end
