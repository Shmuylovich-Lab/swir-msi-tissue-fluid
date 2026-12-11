function Run = run_pipeline(projectRoot,varargin)
%RUN_PIPELINE Full human-cohort pipeline: process -> masks -> metrics -> stats
% -> lock -> separate figure builders. Requires indexed metadata beforehand.
% Run=run_pipeline(p) uses the24-subject declared cohort.
% A pilot can run processing/ROIs/analysis; locking needs AllowPilotLock=true.
projectRoot=startup_swir(projectRoot);C=swir.config(projectRoot);
ip=inputParser;addParameter(ip,'Subjects',C.Subjects);addParameter(ip,'Timepoints',C.Timepoints);
addParameter(ip,'MakeFigures',true,@islogical);addParameter(ip,'AllowPilotLock',false,@islogical);parse(ip,varargin{:});
P=run_00_preflight(projectRoot,'Subjects',ip.Results.Subjects,'Timepoints',ip.Results.Timepoints);
if ~P.ProcessReady,error('swir:Preflight','Input preflight incomplete. Inspect %s.',P.OutputFolder);end
Run=run_01_process(projectRoot,'Subjects',ip.Results.Subjects,'Timepoints',ip.Results.Timepoints);
if string(Run.Stages.Processing)~="complete",error('swir:Processing','Inspect run %s image index.',Run.ID);end
run_02_import_rois(projectRoot,Run.ID);
run_03_measure(projectRoot,Run.ID);
run_04_analyze(projectRoot,Run.ID);
Run=run_05_lock(projectRoot,Run.ID,'AllowPilot',ip.Results.AllowPilotLock);
if ip.Results.MakeFigures,run_06_figures(projectRoot,Run.ID);end
Run=swir.read_run(projectRoot,Run.ID);
end
