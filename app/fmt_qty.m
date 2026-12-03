function [txt, unit, f] = fmt_qty(v, base, ref)
%FMT_QTY  Readable number + unit for the GUI displays: picks the unit prefix so the number is 1-999.
%   [txt, unit, f] = fmt_qty(v, base)        unit chosen from |v|
%   [txt, unit, f] = fmt_qty(v, base, ref)   unit chosen from |ref| (e.g. max|x| of a run), so the unit stays
%                                            fixed while a value animates; v is then shown in that unit
%   Inputs:  v     value in the SI base unit
%            base  SI base unit: 'm', 'm/s', 'm/s^2', 'V', 's', 'N', 'rad', 'rad/s', 'Hz', 'N/m', 'N*s/m',
%                  'ohm', 'F', 'kg' (any other unit is printed as given, no prefix)
%            ref   magnitude used to pick the unit (default |v|)
%   Outputs: txt   '12.3 mm' style text (no e-notation; '—' for NaN or empty)
%            unit  the chosen display unit ('mm')
%            f     display factor: shown number = v * f
%   Display formatting only (CLAUDE.md rule 6: model code stays SI; this only scales numbers for reading).
%   Example: fmt_qty(0.0123, 'm') -> '12.3 mm';  fmt_qty(2.5e-6, 'm') -> '2.50 µm';  fmt_qty(800, 'rad/s') -> '800 rad/s'

if isempty(v), v = NaN; end
if nargin < 3 || isempty(ref) || ~isfinite(ref) || ref == 0, ref = v; end
C = candidates(base);
f = 1; unit = base;
if ~isempty(C)
    s = abs(ref) * [C{:, 1}];
    if all(~isfinite(s)) || all(s == 0)
        k = find([C{:, 3}], 1);                       % default unit when the value is zero
    else
        ok = find(s >= 1 & s < 1000, 1);
        if isempty(ok)
            [~, ok] = min(abs(log10(max(s, realmin)) - 1.5));
        end
        k = ok;
    end
    f = C{k, 1}; unit = C{k, 2};
end
if isempty(v) || ~isfinite(v)
    txt = '—';
    return
end
w = v * f;
m = abs(ref) * f;
if ~isfinite(m) || m == 0, m = abs(w); end
if m >= 100, d = 1; elseif m >= 10, d = 2; else, d = 3; end   % about 4 significant figures at the reference size
if m >= 1000, d = 0; end
txt = sprintf('%.*f', d, w);
if all(txt == '0' | txt == '.' | txt == '-'), txt = sprintf('%.*f', d, 0); end   % no "-0.000"
txt = [txt ' ' unit];
end

function C = candidates(base)
% {factor, display unit, is default} — display number = SI value * factor
switch base
    case 'm',     C = {1, 'm', false; 1e3, 'mm', true; 1e6, 'µm', false; 1e9, 'nm', false};
    case 'm/s',   C = {1, 'm/s', false; 1e3, 'mm/s', true; 1e6, 'µm/s', false};
    case 'm/s^2', C = {1, 'm/s²', true; 1e3, 'mm/s²', false; 1e6, 'µm/s²', false};
    case 'V',     C = {1e-3, 'kV', false; 1, 'V', true; 1e3, 'mV', false; 1e6, 'µV', false};
    case 's',     C = {1, 's', true; 1e3, 'ms', false; 1e6, 'µs', false};
    case 'N',     C = {1e-3, 'kN', false; 1, 'N', true; 1e3, 'mN', false};
    case 'rad',   C = {1, 'rad', true; 1e3, 'mrad', false};
    case 'rad/s', C = {1, 'rad/s', true};
    case 'Hz',    C = {1e-3, 'kHz', false; 1, 'Hz', true; 1e3, 'mHz', false};
    case 'N/m',   C = {1e-3, 'kN/m', false; 1, 'N/m', true};
    case 'N*s/m', C = {1, 'N·s/m', true; 1e3, 'mN·s/m', false};
    case 'ohm',   C = {1e-6, 'MΩ', false; 1e-3, 'kΩ', false; 1, 'Ω', true};
    case 'F',     C = {1e3, 'mF', false; 1e6, 'µF', true; 1e9, 'nF', false};
    case 'kg',    C = {1, 'kg', true; 1e3, 'g', false};
    otherwise,    C = {};
end
end
