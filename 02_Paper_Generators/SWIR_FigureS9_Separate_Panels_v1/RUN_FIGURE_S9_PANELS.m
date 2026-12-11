% RUN_FIGURE_S9_PANELS
% Extract this package beside SWIR_MSI_Project, set this extracted folder as
% MATLAB's Current Folder, and run this script. No existing file is replaced.
s9PackageFolder=fileparts(mfilename('fullpath'));addpath(s9PackageFolder,'-begin');
if ~exist('projectRoot','var')||~isscalar(string(projectRoot))|| ...
        ~isfolder(string(projectRoot))||~isfile(fullfile(string(projectRoot),'startup_swir.m'))
    s9Candidate=fullfile(fileparts(s9PackageFolder),'SWIR_MSI_Project');
    if isfolder(s9Candidate)&&isfile(fullfile(s9Candidate,'startup_swir.m'))
        projectRoot=string(s9Candidate);
    else
        s9Selected=uigetdir(fileparts(s9PackageFolder),'Select SWIR_MSI_Project');
        if isequal(s9Selected,0),error('s9:Cancelled','No project folder selected.');end
        projectRoot=string(s9Selected);
    end
end
% An explicit fresh run ID avoids stale runID values left in the workspace.
s9RunID="pure_v1_20261206_040628_b716861c";
FigureS9=export_figure_s09_panels_v1(projectRoot,s9RunID,'Resolution',600);
disp(FigureS9.OutputFolder)
