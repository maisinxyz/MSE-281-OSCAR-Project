function tests = test_params
%TEST_PARAMS  S1.1 verify: oscar_params presets, provenance, overrides, errors.
%   Every numeric leaf field of p must have a non-empty p.src.<key> and
%   p.units.<key>, where <key> is the field path joined with '_'
%   (e.g. p.fric.Fc -> key 'fric_Fc'). This test walks the struct itself,
%   so it does not trust oscar_params' own bookkeeping.
tests = functiontests(localfunctions);
end

function setupOnce(~)
addpath(fileparts(fileparts(mfilename('fullpath'))));  % project root
startup_oscar();
end

% Presets available in Phase 1 (OSCAR 7 presets switch on in S2.9).
function names = phase1Presets()
names = {'ta_partA_c4', 'ta_partA_c20', 'ta_engaged_required', 'ta_caseC', ...
    'illustrative_appendixA', 'demo_underdamped', 'demo_critical', 'demo_overdamped'};
end

function testEveryNumericFieldHasSrcAndUnits(tc)
for name = phase1Presets()
    p = oscar_params(name{1});
    keys = numericKeys(p, '');
    tc.verifyNotEmpty(keys, name{1});
    for i = 1:numel(keys)
        k = keys{i};
        tc.verifyTrue(isfield(p.src, k) && ~isempty(p.src.(k)), ...
            sprintf('%s: p.src.%s missing or empty', name{1}, k));
        tc.verifyTrue(isfield(p.units, k) && ~isempty(p.units.(k)), ...
            sprintf('%s: p.units.%s missing or empty', name{1}, k));
    end
    tc.verifyNotEmpty(p.label, name{1});
end
end

function testTaPresetValues(tc)
p = oscar_params('ta_partA_c4');
tc.verifyEqual([p.m p.k0 p.c0 p.kc], [1 80 4 0]);
tc.verifyFalse(p.engaged);
tc.verifyEqual(p.label, source_label('TA_SIM'));
p = oscar_params('ta_partA_c20');
tc.verifyEqual(p.c0, 20);
p = oscar_params('ta_engaged_required');
tc.verifyEqual([p.m p.k0 p.c0 p.kc p.cm], [1 40 0.8 40 0]);
tc.verifyTrue(p.engaged);
tc.verifyFalse(p.caseC);
p = oscar_params('ta_caseC');
tc.verifyEqual([p.k0 p.c0 p.kc p.cm], [40 0.8 40 1.2]);
tc.verifyTrue(p.caseC);
end

function testIllustrativeIsLabelled(tc)
p = oscar_params('illustrative_appendixA');
tc.verifyEqual([p.m p.k0 p.c0 p.kc p.cm], [1 400 8 800 0]);
tc.verifyEqual(p.label, source_label('ILLUSTRATIVE'));
tc.verifySubstring(p.src.k0, 'ILLUSTRATIVE');
end

function testDemoDampingRatios(tc)
zetas = [0.2 1 2];
names = {'demo_underdamped', 'demo_critical', 'demo_overdamped'};
for i = 1:3
    p = oscar_params(names{i});
    zeta = p.c0 / (2*sqrt(p.m*p.k0));
    tc.verifyEqual(zeta, zetas(i), 'AbsTol', 1e-12, names{i});
    tc.verifyFalse(p.engaged);
end
end

function testCommonDefaults(tc)
p = oscar_params('ta_engaged_required');
tc.verifyEqual([p.acc.wa p.acc.za], [800 0.02]);
tc.verifyEqual([p.rc.R p.rc.C], [1e4 1e-6]);
tc.verifyEqual(p.sens.g, 1);
tc.verifyEqual([p.mot.tau p.mot.K p.mot.A], [0.05 50 0.010]);
tc.verifyFalse(p.fric.on);
tc.verifySubstring(p.src.mot_tau, 'ASSUMED');
end

function testOverrides(tc)
p = oscar_params('ta_engaged_required', 'm', 1.5, 'fric.Fc', 0.3, 'fric.on', true);
tc.verifyEqual(p.m, 1.5);
tc.verifyEqual(p.fric.Fc, 0.3);
tc.verifyTrue(p.fric.on);
tc.verifySubstring(p.src.m, 'override');
tc.verifySubstring(p.src.fric_Fc, 'override');
% untouched field keeps its source
tc.verifyFalse(contains(p.src.k0, 'override'));
end

function testUnknownPresetErrors(tc)
tc.verifyError(@() oscar_params('no_such_preset'), 'oscar_params:unknownPreset');
end

function testUnknownOverrideErrors(tc)
tc.verifyError(@() oscar_params('ta_caseC', 'mass', 2), 'oscar_params:unknownField');
end

function testOscar7PresetsNotYetAvailable(tc)
% Until S2.9 (identify_oscar7), the OSCAR 7 presets must refuse clearly.
if exist('identify_oscar7', 'file') == 2
    return
end
tc.verifyError(@() oscar_params('oscar7_1200g_medium'), 'oscar_params:needsPhase2');
end

% ---------- helper: numeric/logical leaf keys of a params struct ----------
function keys = numericKeys(s, prefix)
keys = {};
skip = {'src', 'units'};
f = fieldnames(s);
for i = 1:numel(f)
    if isempty(prefix) && any(strcmp(f{i}, skip))
        continue
    end
    v = s.(f{i});
    key = f{i};
    if ~isempty(prefix)
        key = [prefix '_' f{i}];
    end
    if isstruct(v)
        keys = [keys, numericKeys(v, key)]; %#ok<AGROW>
    elseif isnumeric(v) || islogical(v)
        keys{end+1} = key; %#ok<AGROW>
    end
end
end
