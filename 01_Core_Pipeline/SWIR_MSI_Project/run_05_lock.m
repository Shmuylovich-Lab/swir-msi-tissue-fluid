function Run = run_05_lock(projectRoot,runID,varargin)
%RUN_05_LOCK Freeze checked tables and hashes into a NEW results directory.
% Full-cohort locks require all24 subjects, all4 readers, all9 conditions,
% pre/1min/5min acquisitions and completed required analyses/sensitivity grid.
% AllowPilot=true permits a clearly labeled pilot lock, never a cohort result.
projectRoot=startup_swir(projectRoot);Run=swir.read_run(projectRoot,runID);
ip=inputParser;addParameter(ip,'AllowPilot',false,@islogical);parse(ip,varargin{:});
if isfolder(Run.LockedRoot),error('swir:AlreadyLocked','Lock directory already exists. Never overwrite a lock.');end
if Run.Scope~="cohort"&&~ip.Results.AllowPilot,error('swir:PilotLock','Pilot results require explicit AllowPilot=true.');end
swir.analysis_validate_statistics(Run); % Includes measured-table and source-index integrity.
required=["nominal_measurements.csv","prepost_measurements.csv","roi_sensitivity_measurements.csv", ...
    "mask_overlap.csv","condition_summary.csv","paired_ablation.csv","ita_regression.csv", ...
    "pigmentation_groups.csv","roc_curves.csv","roc_summary.csv","roc_differences.csv", ...
    "reader_agreement.csv","roi_sensitivity_summary.csv","statistics_status.csv"];
for file=required
    assert(isfile(fullfile(Run.WorkingRoot,file)),'swir:MissingAnalysis','Missing analysis output %s.',file);
end
I=swir.read_table(fullfile(Run.ProcessedRoot,'images_index.csv'));
assert(height(I)==numel(Run.Subjects)*numel(Run.Timepoints)&&all(I.Status=="complete"), ...
    'swir:IncompleteImages','Processing manifest is incomplete.');
for k=1:height(I)
    assert(isfile(I.ResultFile(k))&&swir.hash_file(I.ResultFile(k))==I.ResultSHA256(k), ...
        'swir:ChangedImage','Processed source changed: %s',I.ResultFile(k));
end
R=swir.read_table(fullfile(Run.ProcessedRoot,'rois_index.csv'));
for subj=Run.Subjects'
    for reader=Run.Config.Readers'
        ix=find(R.Subject==subj&R.ReaderID==reader);
        assert(numel(ix)==1&&string(R.Status(ix))=="completed", ...
            'swir:IncompleteROIs','Missing/duplicate/failed ROI import %s/%s.',subj,reader);
        assert(isfile(R.ResultFile(ix))&&swir.hash_file(R.ResultFile(ix))==R.ResultSHA256(ix), ...
            'swir:ChangedROI','Imported ROI changed: %s',R.ResultFile(ix));
    end
end
S=swir.read_table(fullfile(Run.WorkingRoot,'statistics_status.csv'));
for stage=Run.Config.RequiredStatisticsStages(:)'
    ix=find(string(S.Stage)==stage);
    assert(numel(ix)==1,'swir:MissingAnalysis','Missing/duplicate status for %s.',stage);
    assert(string(S.Status(ix))=="complete",'swir:IncompleteAnalysis','Stage %s is %s. Inspect statistics_status.csv.',stage,string(S.Status(ix)));
    if Run.Scope=="cohort"
        complete=ismember(lower(string(S.CompleteCohort(ix))),["true","1"]);
        assert(complete,'swir:IncompleteCohort','%s is not a complete cohort analysis.',stage);
    end
end
% Explicit Cartesian keys prevent an equal row count from hiding duplicates.
N=swir.read_table(fullfile(Run.WorkingRoot,'nominal_measurements.csv'));
for subj=Run.Subjects'
    for reader=Run.Config.Readers'
        for condition=Run.Config.ConditionNames'
            ix=find(N.Subject==subj&N.ReaderID==reader&N.ConditionName==condition&N.Timepoint=="five_min");
            assert(numel(ix)==1,'swir:NominalGrid','Missing/duplicate nominal %s/%s/%s.',subj,reader,condition);
            assert(isfinite(N.DeltaE_CIE76(ix))&&isfinite(N.BhattacharyyaRGB(ix)), ...
                'swir:NominalMetric','Nominal metric unavailable for %s/%s/%s.',subj,reader,condition);
        end
    end
end
pairIndex=swir.read_table(fullfile(Run.WorkingRoot,'paired_support_audit.csv'));
if all(ismember({'ResultFile','ResultSHA256'},pairIndex.Properties.VariableNames))
    for k=1:height(pairIndex)
        if strlength(pairIndex.ResultFile(k))>0
            assert(isfile(pairIndex.ResultFile(k))&&swir.hash_file(pairIndex.ResultFile(k))==pairIndex.ResultSHA256(k), ...
                'swir:ChangedPairedMask','Paired-support artifact changed: %s',pairIndex.ResultFile(k));
        end
    end
end
% Assemble outside the final directory; write lock marker last, then rename.
staging=string(tempname(fullfile(projectRoot,'tables','locked')));mkdir(staging);
clean=onCleanup(@()cleanup_stage(staging));
D=[dir(fullfile(Run.WorkingRoot,'*.csv'));dir(fullfile(Run.WorkingRoot,'*.json'))];
for k=1:numel(D),copyfile(fullfile(D(k).folder,D(k).name),fullfile(staging,D(k).name));end
for file=["subjects.csv","readers.csv","study_config.json","acquisitions.csv","roi_sources.csv","roi_timepoint_policy.json","baseline_sources.csv","figures.csv","auxiliary_inputs.csv"]
    src=fullfile(projectRoot,'metadata',file);if isfile(src),copyfile(src,fullfile(staging,file));end
end
swir.write_json(fullfile(staging,'run_manifest.json'),Run);
D=dir(fullfile(staging,'*'));D=D(~[D.isdir]);paths=string(fullfile({D.folder},{D.name}));
files=swir.file_manifest(paths,staging);
% Numerical inputs and imported masks are themselves part of the lock.
D=dir(fullfile(Run.ProcessedRoot,'**','*.mat'));D=D(~strcmp({D.name},'run.mat'));
refs=string(fullfile({D.folder},{D.name}));
D=dir(fullfile(Run.ProcessedRoot,'**','*.csv'));refs=[refs(:);string(fullfile({D.folder},{D.name}))'];
references=swir.file_manifest(refs,projectRoot);
L=struct('RunID',Run.ID,'Scope',Run.Scope,'PipelineVersion',Run.PipelineVersion, ...
    'CodeHash',Run.CodeHash,'ConfigHash',Run.ConfigHash,'MetadataHash',Run.MetadataHash, ...
    'CreatedUTC',swir.utc_now(),'Files',table2struct(files),'References',table2struct(references), ...
    'Coverage',"human_cohort_core",'WholeManuscriptComplete',false, ...
    'AdditionalCoverageNote',"Model inference and auxiliary experiments have their own availability/status manifests.");
swir.write_json(fullfile(staging,'LOCK.json'),L);
[ok,msg]=movefile(staging,Run.LockedRoot);assert(ok,'swir:LockWrite','%s',msg);clear clean
Run.Stages.Lock="complete";Run.Status="locked";Run.LockedUTC=L.CreatedUTC;swir.save_run(Run);
swir.verify_lock(Run);fprintf('Locked %s (%s) at %s\n',Run.ID,Run.Scope,Run.LockedRoot);
end
function cleanup_stage(folder)
if isfolder(folder),rmdir(folder,'s');end
end
