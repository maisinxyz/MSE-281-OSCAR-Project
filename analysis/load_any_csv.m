function D = load_any_csv(file, map)
%LOAD_ANY_CSV  Generic CSV import for the GUI, with explicit column/unit mapping and provenance.
%   D = load_any_csv(file, map)
%   map fields:
%     time_col, signal_col      column names (or indices) for time and the measured output
%     time_units, signal_units  units of those columns as unit_conv spells them ('ms', 'mm', ...)
%     output_name               name of the output signal (e.g. 'x')
%     source                    REQUIRED source key for source_label ('REAL_OSCAR7', 'TA_SIM', 'MODEL', ...)
%     input_col, input_units, input_name   optional input column (e.g. 'ym' in 'mm')
%   Output D (SI): t_s, y, y_units, output_name, u, u_units, input_name (u = [] without an input),
%     label (source_label(map.source)), units_original, n, file.
%   Comment lines starting with '#' are skipped. Never guesses provenance: no source -> error.
%   Source: IMPLEMENTATION_PLAN.md S1.4.

if ~isfield(map, 'source') || isempty(map.source)
    error('load_any_csv:noSource', ...
        'map.source is required (REAL_OSCAR7, TA_SIM, MODEL, ...): imported data must be labelled.');
end
need = {'time_col', 'time_units', 'signal_col', 'signal_units'};
for i = 1:numel(need)
    if ~isfield(map, need{i})
        error('load_any_csv:missingMap', 'map.%s is required.', need{i});
    end
end
T = readtable(file, 'CommentStyle', '#', 'Delimiter', ',', 'VariableNamingRule', 'preserve');

D = struct();
D.file = char(file);
D.label = source_label(map.source);
D.t_s = unit_conv(column(T, map.time_col), map.time_units, 's');
[D.y, D.y_units] = unit_conv(column(T, map.signal_col), map.signal_units, 'SI');
D.output_name = get_or(map, 'output_name', 'y');
D.u = [];
D.u_units = '';
D.input_name = '';
units = struct('time', map.time_units, 'signal', map.signal_units, 'input', '');
if isfield(map, 'input_col') && ~isempty(map.input_col)
    [D.u, D.u_units] = unit_conv(column(T, map.input_col), map.input_units, 'SI');
    D.input_name = get_or(map, 'input_name', 'u');
    units.input = map.input_units;
end
D.units_original = units;
D.n = height(T);
end

function v = column(T, col)
if isnumeric(col)
    v = T{:, col};
else
    if ~any(strcmp(T.Properties.VariableNames, col))
        error('load_any_csv:noColumn', 'Column "%s" not found.', col);
    end
    v = T.(col);
end
v = double(v(:));
end

function v = get_or(s, f, default)
if isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = default;
end
end
