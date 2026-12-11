% RUN_FIGURE4_PURE_EXPORT  Export Figure 4 assets from the corrected locked run.
% Extract this folder beside SWIR_MSI_Project. Open this file and click Run.
% The script finds the neighboring project or asks you to select it.

figure4CodeRoot = fileparts(mfilename('fullpath'));
addpath(figure4CodeRoot);
figure4Neighbor = fullfile(fileparts(figure4CodeRoot),'SWIR_MSI_Project');

if ~exist('projectRoot','var') || ~isscalar(string(projectRoot)) || ...
        ~isfolder(projectRoot) || ~isfile(fullfile(projectRoot,'startup_swir.m'))
    if isfile(fullfile(figure4Neighbor,'startup_swir.m'))
        projectRoot = string(figure4Neighbor);
    else
        figure4Choice = uigetdir(pwd,'Select the existing SWIR_MSI_Project folder');
        assert(~isequal(figure4Choice,0),'swir:Cancelled','No project folder selected.');
        projectRoot = string(figure4Choice);
    end
end

figure4RunID = "pure_v1_20261206_040628_b716861c";
Figure4Export = export_figure4_pure_v1(projectRoot,figure4RunID);
fprintf('\nFIGURE 4 COMPONENTS:\n%s\n',Figure4Export.OutputFolder);

