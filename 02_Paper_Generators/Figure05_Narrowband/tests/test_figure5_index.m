function tests = test_figure5_index
% In a fresh MATLAB session: add the released Figure05_Narrowband folder,
% then run runtests on this file. No study inputs or graphics are required.
tests = functiontests(localfunctions);
end

function testVerifiedIndexAndRepeatedSubject(testCase)
figureFile = which('export_figure5_locked_assets');
assert(~isempty(figureFile),'First add the released Figure05_Narrowband folder to the MATLAB path.');
repo = fileparts(fileparts(fileparts(figureFile)));
priorPath = path;
pathCleanup = onCleanup(@()path(priorPath)); %#ok<NASGU>
addpath(fullfile(repo,'01_Core_Pipeline','SWIR_MSI_Project','code'));

fixture = string(tempname);
mkdir(fixture);
fileCleanup = onCleanup(@()rmdir(fixture,'s')); %#ok<NASGU>
project = fullfile(fixture,'SWIR_MSI_Project');
runID = "synthetic";
lockDir = fullfile(project,'tables','locked',runID);
processed = fullfile(project,'processed',runID);
mkdir(lockDir);
mkdir(processed);
swir.write_json(fullfile(project,'metadata','study_config.json'),struct());
% One harmless root source supplies a stable, nonempty code hash for read_run.
fid = fopen(fullfile(project,'fixture.m'),'w');
fprintf(fid,'%% Test fixture\n');
fclose(fid);

run = struct('ID',runID,'ProjectRoot',project,'LockedRoot',lockDir,'ProcessedRoot',processed, ...
    'WorkingRoot',"unused",'FigureRoot',"unused",'LogRoot',"unused",'Scope',"pilot", ...
    'PipelineVersion',"fixture",'CodeHash',"fixture",'ConfigHash',"fixture", ...
    'MetadataHash',"fixture",'Status',"locked",'Subjects',"subj_09", ...
    'Timepoints',["pre";"one_min";"five_min"]);
run.Config = struct('Readers',"reader01",'Subjects',run.Subjects, ...
    'Timepoints',run.Timepoints,'ConditionNames',"fixture");
manifest = fullfile(lockDir,'run_manifest.json');
swir.write_json(manifest,run);

indexPath = fullfile(processed,'images_index.csv');
Subject = repmat("subj_09",3,1);
Timepoint = run.Timepoints;
ResultFile = fullfile(processed,Timepoint+".mat");
ResultSHA256 = repmat(string(repmat('a',1,64)),3,1);
T = table(Subject,Timepoint,ResultFile,ResultSHA256);
writetable(T,indexPath);
refPath = "processed/synthetic/images_index.csv";
L = struct('RunID',runID,'Files',struct('Path',"run_manifest.json",'SHA256',swir.hash_file(manifest)), ...
    'References',struct('Path',refPath,'SHA256',swir.hash_file(indexPath)));
swir.write_json(fullfile(lockDir,'LOCK.json'),L);

options = struct('SubjectNumbers',[9;9;9],'Timepoints',run.Timepoints);
destination = fullfile(fixture,'export');
call = @()export_figure5_locked_assets(project,runID,destination,options);
% The intact index and documented three-timepoint case reach the image check.
verifyError(testCase,call,'fig5:MissingFile');
duplicate = options;
duplicate.Timepoints = ["pre";"one_min";"pre"];
verifyError(testCase,@()export_figure5_locked_assets(project,runID,destination,duplicate), ...
    'fig5:DuplicateCase');
% Changing the reference in the index must abort before any image is opened.
T.ResultSHA256(1) = string(repmat('b',1,64));
writetable(T,indexPath);
verifyError(testCase,call,'swir:FigureLock');
verifyFalse(testCase,isfolder(destination));
end
