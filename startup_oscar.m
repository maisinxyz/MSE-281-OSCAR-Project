function root = startup_oscar()
%STARTUP_OSCAR  Put the OSCAR 7 digital-twin folders on the MATLAB path.
%   root = startup_oscar() adds models/, analysis/, app/ and tests/ (relative
%   to this file) to the path and returns the project root folder.
%   Run it once per MATLAB session before using any project function.
%   Source: IMPLEMENTATION_PLAN.md S0.1.

root = fileparts(mfilename('fullpath'));
folders = {'models', 'analysis', 'app', 'tests'};
for i = 1:numel(folders)
    f = fullfile(root, folders{i});
    if isfolder(f)                 % app/ does not exist until Phase 6 (git keeps no empty folders)
        addpath(f);
    end
end
end
