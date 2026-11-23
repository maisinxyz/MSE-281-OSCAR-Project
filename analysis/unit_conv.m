function [y, toUnit] = unit_conv(x, fromUnit, toUnit)
%UNIT_CONV  The one place in the project where units are converted.
%   y = unit_conv(x, fromUnit, toUnit) converts the numeric array x.
%   Model code is SI throughout; loaders and plots call this function
%   (and nothing else) to move between SI and display/data units.
%
%   Supported units (grouped by dimension; conversion only within a group):
%     length        'm', 'mm', 'cm'
%     velocity      'm/s', 'mm/s'
%     acceleration  'm/s^2', 'mm/s^2'
%     angle         'rad', 'deg'
%     frequency     'rad/s', 'Hz', 'rpm'      (Hz and rpm here mean cycles, i.e. x 2*pi)
%     time          's', 'ms'
%     mass          'kg', 'g'
%     compliance    'm/N', 'mm/N'             (X/F gain)
%     ratio         'm/m', 'mm/mm', '-'        (X/Ym gain; dimensionless)
%     resistance    'ohm', 'kohm'
%     capacitance   'F', 'uF', 'nF'
%     force         'N'
%
%   Inputs:  x numeric; fromUnit, toUnit char/string (exact spelling above).
%            toUnit = 'SI' converts to the SI unit of fromUnit's dimension.
%   Output:  y = x expressed in toUnit; second output = the target unit name
%   Errors:  unknown unit, or units of different dimensions.

% Table: unit name, dimension, scale to the SI unit of that dimension.
persistent U
if isempty(U)
    tbl = { ...
        'm','length',1;        'mm','length',1e-3;     'cm','length',1e-2; ...
        'm/s','velocity',1;    'mm/s','velocity',1e-3; ...
        'm/s^2','accel',1;     'mm/s^2','accel',1e-3; ...
        'rad','angle',1;       'deg','angle',pi/180; ...
        'rad/s','freq',1;      'Hz','freq',2*pi;       'rpm','freq',2*pi/60; ...
        's','time',1;          'ms','time',1e-3; ...
        'kg','mass',1;         'g','mass',1e-3; ...
        'm/N','compliance',1;  'mm/N','compliance',1e-3; ...
        'm/m','ratio',1;       'mm/mm','ratio',1;      '-','ratio',1; ...
        'ohm','resistance',1;  'kohm','resistance',1e3; ...
        'F','capacitance',1;   'uF','capacitance',1e-6; 'nF','capacitance',1e-9; ...
        'N','force',1};
    U = containers.Map(tbl(:,1), num2cell(1:size(tbl,1)));
    U = struct('map', U, 'dim', {tbl(:,2)}, 'scale', [tbl{:,3}]);
end

fromUnit = char(fromUnit);
toUnit = char(toUnit);
if ~isKey(U.map, fromUnit)
    error('unit_conv:unknownUnit', 'Unknown unit "%s".', fromUnit);
end
if strcmp(toUnit, 'SI')        % first table entry of each dimension is its SI unit
    names = keys(U.map);
    idx = cell2mat(values(U.map));
    sameDim = strcmp(U.dim(idx), U.dim{U.map(fromUnit)});
    cand = names(sameDim);
    candIdx = idx(sameDim);
    toUnit = cand{candIdx == min(candIdx)};
end
if ~isKey(U.map, toUnit)
    error('unit_conv:unknownUnit', 'Unknown unit "%s".', toUnit);
end
ia = U.map(fromUnit);
ib = U.map(toUnit);
if ~strcmp(U.dim{ia}, U.dim{ib})
    error('unit_conv:dimensionMismatch', ...
        'Cannot convert %s (%s) to %s (%s).', fromUnit, U.dim{ia}, toUnit, U.dim{ib});
end
y = x * (U.scale(ia) / U.scale(ib));
end
