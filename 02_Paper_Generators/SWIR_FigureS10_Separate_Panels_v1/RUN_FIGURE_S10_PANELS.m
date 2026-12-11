% RUN_FIGURE_S10_PANELS
% Extract this package beside SWIR_MSI_Project, set this extracted folder as
% MATLAB's Current Folder, and run this script. No existing file is replaced.
s10PackageFolder=fileparts(mfilename('fullpath'));addpath(s10PackageFolder,'-begin');
if ~exist('projectRoot','var')||~isscalar(string(projectRoot))|| ...
        ~isfolder(string(projectRoot))||~isfile(fullfile(string(projectRoot),'startup_swir.m'))
    s10Candidate=fullfile(fileparts(s10PackageFolder),'SWIR_MSI_Project');
    if isfolder(s10Candidate)&&isfile(fullfile(s10Candidate,'startup_swir.m'))
        projectRoot=string(s10Candidate);
    else
        s10Selected=uigetdir(fileparts(s10PackageFolder),'Select SWIR_MSI_Project');
        if isequal(s10Selected,0),error('s10:Cancelled','No project folder selected.');end
        projectRoot=string(s10Selected);
    end
end
% Explicit current run: do not reuse an old runID left in the workspace.
s10RunID="pure_v1_20261206_040628_b716861c";
FigureS10=export_figure_s10_panels_v1(projectRoot,s10RunID,'Resolution',600);
disp(FigureS10.OutputFolder)
