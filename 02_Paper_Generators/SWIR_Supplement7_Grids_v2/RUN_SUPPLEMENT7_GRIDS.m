% RUN_SUPPLEMENT7_GRIDS
% Keep this package beside SWIR_MSI_Project. Run this script from this folder.
% Produces the original tight 12-row x 4-column layout from the fresh lock.

supplement7ExportFolder=fileparts(mfilename('fullpath'));
addpath(supplement7ExportFolder);
if ~exist('projectRoot','var')||~isfolder(projectRoot)|| ...
        ~isfile(fullfile(projectRoot,'startup_swir.m'))
    supplement7SelectedRoot=uigetdir(pwd,'Select SWIR_MSI_Project');
    assert(~isequal(supplement7SelectedRoot,0),'swir:S7Cancelled','No project selected.');
    projectRoot=string(supplement7SelectedRoot);
end

supplement7RunID="pure_v1_20261206_040628_b716861c";
Supplement7=build_supplement_wheal_grids_v2(projectRoot,supplement7RunID);
disp(Supplement7.OutputFolder)
