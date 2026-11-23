function s = source_label(key)
%SOURCE_LABEL  Standard source strings for every plot, table and dataset.
%   s = source_label(key) returns the exact label text for a source key.
%   s = source_label() returns a struct of all keys -> labels.
%
%   Keys and labels (IMPLEMENTATION_PLAN.md §4.6):
%     'REAL_OSCAR7'    'REAL OSCAR 7 (Lab 1 peaks)'      our hardware, peak readings
%     'TA_SIM'         'TA SIMULATION (not hardware)'    TA idealized simulator export
%     'MODEL'          'MODEL'                           our ode45 model
%     'MODEL_ASSUMED'  'MODEL (assumed parameters)'      model with ASSUMED values
%     'CROSS_CHECK'    'CROSS-CHECK (analytic)'          closed form / toolbox check
%     'ILLUSTRATIVE'   'ILLUSTRATIVE (Appendix A)'       handout Appendix A numbers
%
%   Inputs:  key  char/string, case-insensitive
%   Output:  s    char label (or struct of all labels when called with no input)
%   Unknown keys raise an error, so a typo can never produce an unlabelled plot.

labels = struct( ...
    'REAL_OSCAR7',   'REAL OSCAR 7 (Lab 1 peaks)', ...
    'TA_SIM',        'TA SIMULATION (not hardware)', ...
    'MODEL',         'MODEL', ...
    'MODEL_ASSUMED', 'MODEL (assumed parameters)', ...
    'CROSS_CHECK',   'CROSS-CHECK (analytic)', ...
    'ILLUSTRATIVE',  'ILLUSTRATIVE (Appendix A)');

if nargin == 0
    s = labels;
    return
end
key = upper(char(key));
if ~isfield(labels, key)
    error('source_label:unknownKey', ...
        'Unknown source key "%s". Valid keys: %s.', key, strjoin(fieldnames(labels), ', '));
end
s = labels.(key);
end
