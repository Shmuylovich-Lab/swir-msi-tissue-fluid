% Export the four human-reader S11 panels from the locked study run.
% Use export_figure_s11_complete_v2 in SWIR_SAM_Rerun_Integration_v1
% to render the final figure with the four model configurations.

exportCodeRoot=fileparts(mfilename('fullpath'));
addpath(exportCodeRoot,'-begin');
runID='pure_v1_20261206_040628_b716861c';
projectRoot=fullfile(fileparts(fileparts(exportCodeRoot)),'01_Core_Pipeline','SWIR_MSI_Project');
if ~isfile(fullfile(projectRoot,'tables','locked',runID,'LOCK.json'))
    projectRoot=fullfile(fileparts(exportCodeRoot),'SWIR_MSI_Project');
end
if ~isfile(fullfile(projectRoot,'tables','locked',runID,'LOCK.json'))
    projectRoot=uigetdir(pwd,'Select SWIR_MSI_Project');
    assert(~isequal(projectRoot,0),'No project folder selected.');
end
Report=export_figure_s11_panels_v1(projectRoot,runID, ...
    'Resolution',600,'ReserveSAMRows',true);
fprintf('\nS11 output folder:\n%s\n',char(Report.OutputFolder));
