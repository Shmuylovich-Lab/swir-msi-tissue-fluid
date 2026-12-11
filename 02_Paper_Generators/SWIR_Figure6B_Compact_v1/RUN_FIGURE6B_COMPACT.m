% RUN_FIGURE6B_COMPACT  Redraw panel B from the completed, locked cohort run.
% Open this file in MATLAB and click Run. No analysis rerun is needed.
% The picker, if shown, expects the existing SWIR_MSI_Project folder.

compactCodeRoot = fileparts(mfilename('fullpath'));
addpath(compactCodeRoot);

if ~exist('projectRoot','var') || ~isscalar(string(projectRoot)) || ...
        ~isfolder(projectRoot) || ~isfile(fullfile(projectRoot,'startup_swir.m'))
    compactProjectChoice = uigetdir(pwd,'Select the existing SWIR_MSI_Project folder');
    assert(~isequal(compactProjectChoice,0),'swir:Cancelled','No project folder selected.');
    projectRoot = string(compactProjectChoice);
end

% Use the fresh full-cohort run that passed the v2.7 comparison.
compactRunID = "pure_v1_20261206_040628_b716861c";
CompactFigure6B = make_figure_06B_compact_v1(projectRoot,compactRunID);
disp(CompactFigure6B.OutputFolder);
