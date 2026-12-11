% RUN_FIGURE7_BIORENDER_EXPORT
% Extract this package beside SWIR_MSI_Project. Keep its five M-files together.
% This script exports Figure7 assets from the completed, locked fresh run.
% It does not rerun the processing or analysis stages.

figure7ExportFolder=fileparts(mfilename('fullpath'));
addpath(figure7ExportFolder);

if ~exist('projectRoot','var') || ~isfolder(projectRoot) || ...
        ~isfile(fullfile(projectRoot,'startup_swir.m'))
    figure7SelectedRoot=uigetdir(pwd,'Select SWIR_MSI_Project');
    assert(~isequal(figure7SelectedRoot,0),'swir:F7Cancelled','No project folder selected.');
    projectRoot=string(figure7SelectedRoot);
end

% Explicitly select the fresh, fully reproduced cohort run.
figure7RunID="pure_v1_20261206_040628_b716861c";

Figure7Export=export_figure7_biorender_v1(projectRoot,figure7RunID);
disp(Figure7Export.OutputFolder)
