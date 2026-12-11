function Run = read_run(projectRoot,runID,mode)
%READ_RUN Validate mutable-run identity, or read a portable immutable lock.
% mode="locked" reads the hash-pinned frozen run manifest and relocates only
% output roots. It permits figure review after moving a complete project.
% Processing/measurement/statistics always use the default strict mode.
if nargin<3,mode="mutable";end
projectRoot=swir.project(projectRoot);runID=string(runID);
assert(isscalar(runID)&&~contains(runID,["/","\",".."])&&strlength(runID)>0,'swir:RunID','Invalid run ID.');
if string(mode)=="locked"
    lockRoot=fullfile(projectRoot,'tables','locked',runID);
    L=swir.read_json(fullfile(lockRoot,'LOCK.json'));
    assert(string(L.RunID)==runID,'swir:LockRun','Wrong lock identity.');
    files=L.Files;k=find(string({files.Path})=="run_manifest.json");
    assert(numel(k)==1,'swir:LockManifest','Lock lacks a unique frozen run manifest.');
    manifest=fullfile(lockRoot,'run_manifest.json');
    assert(swir.hash_file(manifest)==string(files(k).SHA256),'swir:LockChanged','Frozen run manifest changed.');
    Run=swir.read_json(manifest);
    fields=["ID","ProjectRoot","ProcessedRoot","WorkingRoot","LockedRoot","FigureRoot","LogRoot", ...
        "Scope","PipelineVersion","CodeHash","ConfigHash","MetadataHash","Status"];
    for field=fields,Run.(field)=string(Run.(field));end
    Run.Subjects=string(Run.Subjects(:));Run.Timepoints=string(Run.Timepoints(:));
    for field=["PrimaryReader","Readers","Subjects","Timepoints","NominalVariantID", ...
            "PipelineVersion","ConditionNames","RequiredStatisticsStages","ModelReaders"]
        if isfield(Run.Config,field),Run.Config.(field)=string(Run.Config.(field));end
    end
    Run.Config.Readers=Run.Config.Readers(:);Run.Config.Subjects=Run.Config.Subjects(:);
    Run.Config.Timepoints=Run.Config.Timepoints(:);Run.Config.ConditionNames=Run.Config.ConditionNames(:);
    Run.OriginalProjectRoot=Run.ProjectRoot;Run.ProjectRoot=projectRoot;
    Run.ProcessedRoot=fullfile(projectRoot,'processed',runID);
    Run.WorkingRoot=fullfile(projectRoot,'tables','working',runID);
    Run.LockedRoot=lockRoot;Run.FigureRoot=fullfile(projectRoot,'figures',runID);
    Run.LogRoot=fullfile(projectRoot,'logs',runID);
    Run.Stages.Lock="complete";Run.Status="locked";Run.ReadMode="locked";
    Run.ReviewCodeHash=swir.hash_tree(projectRoot,"code");
    return;
end
assert(string(mode)=="mutable",'swir:ReadMode','Use mutable or locked mode.');
f=fullfile(projectRoot,'processed',runID,'run.mat');
if ~isfile(f),error('swir:MissingRun','Missing %s.',f);end
S=load(f,'Run');Run=S.Run;
if string(Run.ProjectRoot)~=projectRoot
    error('swir:RunMoved','Run was created at %s. Keep source run paths intact; use locked tables for portable review.',Run.ProjectRoot);
end
checks=["code","metadata"];
for kind=checks
    actual=swir.hash_tree(projectRoot,kind);
    field=char(upper(extractBefore(kind,2))+extractAfter(kind,1)+"Hash");
    if actual~=string(Run.(field))
        error('swir:ChangedRunInputs','%s changed since run %s. Create a new run; do not mix versions.',kind,runID);
    end
end
if swir.hash_file(fullfile(projectRoot,'metadata','study_config.json'))~=string(Run.ConfigHash)
    error('swir:ChangedConfiguration','Configuration changed. Start a new run.');
end
end
