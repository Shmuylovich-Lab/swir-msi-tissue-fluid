function Run=run_04_analyze(projectRoot,runID)
%RUN_04_ANALYZE Recompute the declared cohort analyses from this run's tables.
% Nothing is read from an archived result batch. Outputs remain working until
% the separate lock step validates their expected denominators and provenance.
projectRoot=startup_swir(projectRoot);Run=swir.read_run(projectRoot,runID);
assert(~isfolder(Run.LockedRoot),'swir:Locked','Create a new run to change locked results.');
swir.analysis_validate_measurements(Run);
W=Run.WorkingRoot;
writtenFiles=strings(0,1);
N=swir.read_table(fullfile(W,'nominal_measurements.csv'));
V=swir.read_table(fullfile(W,'roi_sensitivity_measurements.csv'));
B=swir.read_table(fullfile(W,'prepost_measurements.csv'));
O=swir.read_table(fullfile(W,'mask_overlap.csv'));
MS=swir.read_table(fullfile(W,'measurement_status.csv'));
M=swir.read_table(fullfile(projectRoot,'metadata','subjects.csv'));
assert(all(ismember({'Subject','ITA','Group'},M.Properties.VariableNames)), ...
    'swir:Metadata','subjects.csv requires Subject,ITA,Group.');
assert(numel(unique(M.Subject))==height(M),'swir:Metadata','Duplicate subject metadata.');
assert(isnumeric(M.ITA),'swir:ITA','ITA must be numeric degrees.');
derived=repmat("",height(M),1);derived(isfinite(M.ITA)&M.ITA<10)="DPS";
derived(isfinite(M.ITA)&M.ITA>=10)="LPS";
assert(all(M.Group==derived),'swir:Group','Group must be DPS for ITA<10, LPS for ITA>=10; missing ITA has empty Group.');
checkRun(N,Run);checkRun(V,Run);checkRun(B,Run);
fprintf('Descriptive, paired ablation, HC3/ITA and pigmentation analyses...\n');
[D,A,I,G,ID,IF,GD]=swir.analysis_basics(Run,N,M);
write(D,'condition_summary.csv');write(A,'paired_ablation.csv');
write(I,'ita_regression.csv');write(G,'pigmentation_groups.csv');
write(ID,'ita_diagnostics.csv');write(IF,'ita_fit_curves.csv');write(GD,'paired_gain_diagnostics.csv');
fprintf('Known-site ROC and paired AUC comparisons...\n');
[RS,RC,RD]=swir.analysis_roc(Run,B,M);
write(RS,'roc_summary.csv');write(RC,'roc_curves.csv');write(RD,'roc_differences.csv');
fprintf('Four-reader agreement and frozen-ROI sensitivity...\n');
[IA,BA,BP,MO]=swir.analysis_agreement(Run,N,O);
write(IA,'reader_agreement.csv');write(BA,'reader_pairwise_summary.csv');
write(BP,'reader_pairwise_measurements.csv');write(MO,'mask_overlap_summary.csv');
[SS,SUB,RANGE]=swir.analysis_sensitivity(Run,V);
write(SS,'roi_sensitivity_summary.csv');write(SUB,'roi_subject_sensitivity.csv');write(RANGE,'roi_policy_ranges.csv');
nr=numel(swir.measure_readers(Run.Config));nc=numel(swir.measure_conditions());
rows={stage('nominal',D,nr*nc*5);stage('paired_ablation',A,nr*8*2); ...
    stage('ita_regression',I,nr*nc*2);stage('pigmentation_groups',G,nr*(nc+1)*2); ...
    stage('roc',RS,nr*nc*5*3);stage('reader_agreement',IA,nc*2)};
% A complete sensitivity computation may contain a numerically empty policy.
% Keep every such row and its status. Missing source/grid inputs are different
% from mathematically undefined covariance after a declared geometric policy.
human=ismember(MS.ReaderID,string(Run.Config.Readers));
expectedCases=numel(Run.Subjects)*numel(Run.Config.Readers);
humanRows=ismember(V.ReaderID,string(Run.Config.Readers));
allowedMeanStatus=ismember(V.MeanColorStatus,["measured","empty lesion or background after exclusions"]);
expectedSensitivityRows=sum(MS.AvailableVariants(human))*nc;
ready=height(MS(human,:))==expectedCases && all(MS.Status(human)=="available") && ...
    nnz(humanRows)==expectedSensitivityRows && all(allowedMeanStatus(humanRows));
z=statusPrototype('roi_sensitivity');z.ExpectedRows=expectedCases;z.ObservedRows=height(MS(human,:));
z.ObservedN=numel(unique(MS.Subject(human&MS.Status=="available")));
if ready
    z.Status="complete";z.CompleteCohort=string(Run.Scope)=="cohort"&&numel(Run.Subjects)==Run.Config.ExpectedN;
    z.Message="All human-reader policy grids measured. "+nnz(SS.Status=="unavailable")+ ...
        " policy/metric summaries are numerically unavailable; denominators are retained in roi_sensitivity_summary.csv.";
else
    z.Message="A frozen sensitivity grid is missing or partial; nominal-only masks do not complete this stage.";
end
rows{end+1}=struct2table(z);
ST=vertcat(rows{:});write(ST,'statistics_status.csv');
policy=struct('RunID',Run.ID,'SamplingUnit',"participant; readers analyzed separately", ...
    'PrimaryReader',Run.Config.PrimaryReader,'BootstrapN',Run.Config.BootstrapN,'Seed',Run.Config.Seed, ...
    'DeltaE',"CIE76 norm of difference of ROI means of per-pixel Lab; rgb2lab uses displayed RGB", ...
    'BD',"coherent regularized joint RGB Gaussian BD and marginal BD from the same fits", ...
    'Descriptions',"mean DeltaE with t interval; median BD with subject-bootstrap interval", ...
    'Contrasts',"paired mean differences for both endpoints; t and subject-pair percentile-bootstrap intervals; signed-rank sensitivity", ...
    'Multiplicity',"Holm within each reader and endpoint across the eight declared contrasts, separately for paired-t and signed-rank", ...
    'ITA',"OLS slope per 10 ITA degrees; HC3 with t(n-2), participant bootstrap, and Spearman; no equivalence claim from nonsignificance", ...
    'Pigmentation',"DPS ITA<10, LPS ITA>=10; engine direction explicitly LPS minus DPS; Welch and independently stratified participant bootstrap", ...
    'ROC',"known anatomical site; pre negative, five-minute post positive; higher contrast positive without direction optimization", ...
    'ROCIntervals',"paired participant bootstrap retains both times; condition/component contrasts use identical draws", ...
    'ICC',"four fixed human readers; ICC(A,1); participant rows resampled with all reader columns", ...
    'ROISensitivity',"predefined geometric policies; subject bootstrap within each policy; across-policy ranges are not confidence intervals", ...
    'NativeExecution',"This manifest is written only when the user executes run_04_analyze in MATLAB.");
swir.write_json(fullfile(W,'statistical_policy.json'),policy);
writtenFiles=[writtenFiles;"statistical_policy.json"];
F=struct('Name',{},'SHA256',{});
for j=1:numel(writtenFiles),F(j)=struct('Name',writtenFiles(j),'SHA256',swir.hash_file(fullfile(W,writtenFiles(j))));end
manifest=struct('RunID',Run.ID,'CodeHash',Run.CodeHash,'ConfigHash',Run.ConfigHash, ...
    'MeasurementManifestSHA256',swir.hash_file(fullfile(W,'measurement_manifest.json')),'Files',F);
swir.write_json(fullfile(W,'statistics_manifest.json'),manifest);
required=ismember(ST.Stage,string(Run.Config.RequiredStatisticsStages));
Run.Stages.Statistics="incomplete";
if all(ST.Status(required)=="complete"),Run.Stages.Statistics="complete";end
Run.Status="statistics_"+Run.Stages.Statistics;
swir.save_run(Run);
fprintf('Core statistical analyses complete. Status: %s\n', Run.Stages.Statistics);
    function write(T,name)
        if ~ismember('RunID',T.Properties.VariableNames)
            T=addvars(T,repmat(string(Run.ID),height(T),1),'Before',1,'NewVariableNames','RunID');
        end
        writetable(T,fullfile(W,name));
        writtenFiles(end+1,1)=string(name);
    end
    function z=statusPrototype(name)
        z=struct('Stage',string(name),'Status',"incomplete",'Message',"", ...
            'ExpectedN',numel(Run.Subjects),'ObservedN',0,'CompleteCohort',false, ...
            'ExpectedRows',0,'ObservedRows',0);
    end
    function T=stage(name,X,expectedRows)
        z=statusPrototype(name);z.ExpectedRows=expectedRows;z.ObservedRows=height(X);
        complete=ismember(X.Status,["complete","complete_within_run"]);
        if all(complete)&&height(X)==expectedRows
            z.Status="complete";z.ObservedN=numel(Run.Subjects);
            z.CompleteCohort=string(Run.Scope)=="cohort"&&numel(Run.Subjects)==Run.Config.ExpectedN;
            z.Message="All declared rows and subject denominators are complete for this run.";
        else
            countName='N';if ismember('NSubjects',X.Properties.VariableNames),countName='NSubjects';end
            if ismember(countName,X.Properties.VariableNames),z.ObservedN=min(X.(countName));end
            z.Message=nnz(~complete)+"/"+height(X)+" summaries have insufficient/missing data; inspect their Status, Message and denominators.";
        end
        T=struct2table(z);
    end
end
function checkRun(T,Run)
assert(ismember('RunID',T.Properties.VariableNames)&&all(T.RunID==string(Run.ID)), ...
    'swir:MixedRun','Measurement table contains another run or lacks a RunID.');
assert(all(ismember(T.Subject,string(Run.Subjects))),'swir:Subject','Unexpected subject in measurement table.');
end
