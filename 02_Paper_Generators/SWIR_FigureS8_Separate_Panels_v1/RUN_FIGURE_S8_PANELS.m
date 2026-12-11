% RUN_FIGURE_S8_PANELS
% Extract this package beside SWIR_MSI_Project. Make this package MATLAB's
% Current Folder and run this script. No existing pipeline file is replaced.

s8PackageFolder=fileparts(mfilename('fullpath'));
addpath(s8PackageFolder,'-begin');
if ~exist('projectRoot','var')||~isscalar(string(projectRoot))|| ...
        ~isfolder(string(projectRoot))||~isfile(fullfile(string(projectRoot),'startup_swir.m'))
    s8Candidate=fullfile(fileparts(s8PackageFolder),'SWIR_MSI_Project');
    if isfolder(s8Candidate)&&isfile(fullfile(s8Candidate,'startup_swir.m'))
        projectRoot=string(s8Candidate);
    else
        s8Selected=uigetdir(fileparts(s8PackageFolder),'Select SWIR_MSI_Project');
        if isequal(s8Selected,0),error('s8:Cancelled','No project folder selected.');end
        projectRoot=string(s8Selected);
    end
end

% Explicit fresh cohort run: avoids reusing an old runID from the workspace.
s8RunID="pure_v1_20261206_040628_b716861c";
FigureS8=export_figure_s08_panels_v1(projectRoot,s8RunID,'Resolution',600);
disp(FigureS8.OutputFolder)
