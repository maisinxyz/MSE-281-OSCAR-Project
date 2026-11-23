function L2 = load_lab2_sim(file)
%LOAD_LAB2_SIM  Load one TA simulator raw export (TA SIMULATION, not hardware).
%   L2 = load_lab2_sim(file)
%   file: path to a data/lab2/partA_step/*.csv or data/lab2/partB_sweep/*_raw.csv file.
%
%   Output (all SI; the TA export is already SI, and unit_conv is the only
%   place any conversion would happen):
%     t_s            time                                   [s]
%     x_m, xd_m_s    cart displacement and velocity          [m], [m/s]
%     xdd_true_TA    the TA's TRUE cart acceleration column  [m/s^2] (not an accelerometer reading)
%     input by its true name:
%        F_N                 force on the cart [N]          (Part A, reference_kind 'force')
%        ym_m, dym_m_s       motor-side displacement [m] and velocity [m/s] (Part B, Case C)
%     input_name     'F_N' or 'ym_m';  input = the same vector
%     params         configuration (Part A: m_kg, k1_N_m, k2_N_m, k_total_N_m, c_N_s_m,
%                    step_force_N, step_onset_s; Part B: m_kg, km_N_m, k0_N_m, c0_N_s_m,
%                    cm_N_s_m, motor_amplitude_m, frequency_Hz)
%     mode, excitation, run, n, data_source, dry_friction_enabled (logical),
%     label = source_label('TA_SIM'), file, units_original
%   Source: data/README.md (lab2), IMPLEMENTATION_PLAN.md S1.4.

T = readtable(file, 'TextType', 'char', 'Delimiter', ',');

L2 = struct();
L2.file = char(file);
L2.data_source = T.data_source{1};
L2.label = source_label('TA_SIM');
L2.mode = T.mode{1};
L2.excitation = T.excitation{1};
L2.run = T.run(1);
L2.n = height(T);
L2.dry_friction_enabled = any(T.dry_friction_enabled ~= 0);
if ~strcmp(L2.data_source, 'idealized_simulation_not_OSCAR')
    warning('load_lab2_sim:source', 'Unexpected data_source "%s".', L2.data_source);
end

% Columns are SI in the export (reference_unit, column names); identity conversions documented here.
L2.t_s = unit_conv(T.time_s, 's', 's');
L2.x_m = unit_conv(T.displacement_m, 'm', 'm');
L2.xd_m_s = unit_conv(T.velocity_m_s, 'm/s', 'm/s');
L2.xdd_true_TA = unit_conv(T.acceleration_m_s2, 'm/s^2', 'm/s^2');

kind = T.reference_kind{1};
switch kind
    case 'force'
        L2.F_N = T.reference_value_SI;
        L2.input_name = 'F_N';
        L2.params = struct('m_kg', T.mass_kg(1), 'k1_N_m', T.k1_or_km_N_m(1), ...
            'k2_N_m', T.k2_or_k0_N_m(1), 'k_total_N_m', T.k1_or_km_N_m(1) + T.k2_or_k0_N_m(1), ...
            'c_N_s_m', T.c_or_c0_N_s_m(1), 'step_force_N', T.step_force_N(1), ...
            'step_onset_s', T.step_onset_s(1));
    case 'motor_displacement'
        L2.ym_m = unit_conv(T.motor_displacement_m, 'm', 'm');
        L2.dym_m_s = unit_conv(T.motor_velocity_m_s, 'm/s', 'm/s');
        L2.input_name = 'ym_m';
        L2.params = struct('m_kg', T.mass_kg(1), 'km_N_m', T.k1_or_km_N_m(1), ...
            'k0_N_m', T.k2_or_k0_N_m(1), 'c0_N_s_m', T.c_or_c0_N_s_m(1), ...
            'cm_N_s_m', T.cm_N_s_m(1), 'motor_amplitude_m', T.motor_amplitude_m(1), ...
            'frequency_Hz', T.frequency_Hz(1));
    otherwise
        error('load_lab2_sim:unknownInput', 'Unknown reference_kind "%s".', kind);
end
L2.input = L2.(L2.input_name);
L2.units_original = struct('time', 's', 'x', 'm', 'xd', 'm/s', 'xdd', 'm/s^2', ...
    'input', T.reference_unit{1});
end
