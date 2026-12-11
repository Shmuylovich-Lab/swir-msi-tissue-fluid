% Run this script from the extracted SWIR_Figure6_BioRender_Export_v2 folder.
% Keep the package BESIDE SWIR_MSI_Project, not inside its code/metadata.
% The processed images and cohort statistics are already in the locked run.

exportCodeFolder=fileparts(mfilename('fullpath'));
addpath(exportCodeFolder);

if ~exist('projectRoot','var') || ...
        ~isfile(fullfile(string(projectRoot),'startup_swir.m'))
    selectedProject=uigetdir(fileparts(exportCodeFolder),'Select SWIR_MSI_Project');
    if isequal(selectedProject,0),return;end
    projectRoot=string(selectedProject);
end

% Fresh complete cohort run that reproduced the approved corrected results.
% This is an explicit ID, so an old MATLAB workspace variable cannot select
% the earlier run by accident. The run must already have completed run_05_lock.
figure6RunID="pure_v1_20261206_040628_b716861c";

% Default is the original manuscript crop: x=51:380, y=21:460.
% Set true to adjust it interactively while viewing the blood/wheal/vein.
chooseFigure6Crop=true;

Figure6=export_figure6_biorender_v2(projectRoot,figure6RunID, ...
    'CropBox',[51 21 380 460], ...
    'ChooseCrop',chooseFigure6Crop);

disp(Figure6.OutputFolder)
disp(Figure6.ImageFolder)
