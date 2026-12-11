function Run = new_run(projectRoot,subjects,timepoints)
%NEW_RUN Create a unique run; never resume an archive or overwrite a lock.
projectRoot=swir.project(projectRoot);C=swir.config(projectRoot);
if nargin<2||isempty(subjects),subjects=C.Subjects;end
if nargin<3||isempty(timepoints),timepoints=C.Timepoints;end
subjects=string(subjects(:));timepoints=string(timepoints(:));
assert(all(ismember(subjects,C.Subjects)) && numel(unique(subjects))==numel(subjects),'swir:Subjects','Unknown/duplicate subjects.');
assert(all(ismember(timepoints,C.Timepoints))&&numel(unique(timepoints))==numel(timepoints),'swir:Timepoints','Unknown/duplicate timepoints.');
uuid=char(java.util.UUID.randomUUID());
stamp=string(datetime('now','TimeZone','UTC','Format','yyyyMMdd_HHmmss'));
Run=struct('ID',"pure_v1_"+stamp+"_"+string(uuid(1:8)),'ProjectRoot',projectRoot);
Run.ProcessedRoot=fullfile(projectRoot,'processed',Run.ID);
Run.WorkingRoot=fullfile(projectRoot,'tables','working',Run.ID);
Run.LockedRoot=fullfile(projectRoot,'tables','locked',Run.ID);
Run.FigureRoot=fullfile(projectRoot,'figures',Run.ID);
Run.LogRoot=fullfile(projectRoot,'logs',Run.ID);
Run.Subjects=subjects;Run.Timepoints=timepoints;Run.Config=C;
Run.Scope="pilot";
if isequal(sort(subjects),sort(C.Subjects))&&isequal(sort(timepoints),sort(C.Timepoints)),Run.Scope="cohort";end
Run.PipelineVersion=C.PipelineVersion;
[Run.CodeHash,codeFiles]=swir.hash_tree(projectRoot,"code");
[Run.MetadataHash,metadataFiles]=swir.hash_tree(projectRoot,"metadata");
Run.ConfigHash=swir.hash_file(fullfile(projectRoot,'metadata','study_config.json'));
Run.CreatedUTC=swir.utc_now();Run.Status="created";
Run.Stages=struct('Processing',"pending",'ROIs',"pending",'Measurements',"pending",'Statistics',"pending",'Lock',"pending");
for p=[Run.ProcessedRoot,Run.WorkingRoot,Run.LogRoot],mkdir(p);end
mkdir(fullfile(Run.ProcessedRoot,'provenance'));
writetable(codeFiles,fullfile(Run.ProcessedRoot,'provenance','code_files.csv'));
writetable(metadataFiles,fullfile(Run.ProcessedRoot,'provenance','metadata_files.csv'));
copyfile(fullfile(projectRoot,'metadata'),fullfile(Run.ProcessedRoot,'provenance','metadata'));
Run.Runtime=struct('MATLABVersion',version,'Release',version('-release'),'Computer',computer,'Toolboxes',{ver});
swir.save_run(Run);
end
