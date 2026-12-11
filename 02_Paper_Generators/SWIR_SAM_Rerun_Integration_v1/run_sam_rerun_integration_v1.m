function Report = run_sam_rerun_integration_v1(projectRoot,runID,maskInput,varargin)
%RUN_SAM_RERUN_INTEGRATION_V1 Score the new four-condition SAM/MedSAM masks.
%
% Report = run_sam_rerun_integration_v1(projectRoot,runID,maskInput)
%
% INPUTS
%   projectRoot : consolidated SWIR_MSI_Project folder.
%   runID       : a complete, locked 24-participant pure-subtraction run.
%   maskInput   : v2_Run.zip, its extracted v2_Run folder, or its parent.
%
% WHAT IS MEASURED
%   Each supplied mask pair is applied to the SAME saved five-minute final
%   encoded/stretched SWIR image and color-corrected registered photograph.
%   The model's unencoded/encoded INPUT label identifies how its mask was
%   generated; it does not switch the image used to calculate the final gain.
%   No segmentation, image rendering, normalization, or mask editing occurs.
%
% STATISTICS
%   A: mean within-participant SWIR-minus-photography DeltaE, with the core
%      participant-bootstrap 95% interval and frozen run seed/resample count.
%   B: final SWIR DeltaE slope per 10 degrees ITA, with the core HC3 t interval.
%   C: Dice against current Reader 1 nominal masks, summarized by median/IQR.
%   D: each participant's gain, plus the four-human minimum and maximum.
%   S2B: pre/five-minute DeltaE AUCs, paired AUC gain bootstrap intervals,
%        and darker-minus-lighter final SWIR DeltaE with a Welch interval.
%   Models are not added to the four-human ICC or the eight planned ablations.
%
% VALIDATION AND OUTPUT
%   The supplied 96 files must match the audited rerun_mask_inventory.csv.
%   Masks must be binary, disjoint, nonempty, and already on the image grid.
%   Forty-eight Reader 1 scores and their gain/slope summaries are reproduced
%   against the locked tables before the model results are accepted.
%   A new unique directory contains scores, summary tables, input masks,
%   provenance and a report ZIP. Locked tables and run state are never written.
%
% OPTIONS
%   OutputRoot   : parent for the unique output directory (default below).
%   InventoryFile: path to the matching audited rerun_mask_inventory.csv.
%                  Defaults to that filename alongside this function.
%   ProtocolNotes: optional factual notes supplied by the experimenter.
%
% The MAT files do not embed model checkpoints, prompts or inference-image
% fingerprints. Those inference details remain explicitly unverified here.

projectRoot=string(projectRoot);runID=string(runID);maskInput=string(maskInput);
assert(isscalar(projectRoot)&&isscalar(runID)&&isscalar(maskInput), ...
    'samrerun:Input','Project, run ID and mask input must be scalar paths/IDs.');
base=string(fileparts(mfilename('fullpath')));
ip=inputParser;
addParameter(ip,'OutputRoot',"",@(v)isscalar(string(v)));
addParameter(ip,'InventoryFile',fullfile(base,'rerun_mask_inventory.csv'),@(v)isscalar(string(v)));
addParameter(ip,'ProtocolNotes',"",@(v)isscalar(string(v)));
parse(ip,varargin{:});opt=ip.Results;
assert(isfolder(projectRoot)&&isfile(fullfile(projectRoot,'startup_swir.m')), ...
    'samrerun:Project','Select the consolidated SWIR_MSI_Project folder.');
addpath(char(projectRoot));projectRoot=startup_swir(projectRoot);
for name=["r06_measure","r06s_measure","p15_math","swir.measure_row", ...
        "swir.measure_overlap","swir.figure_context","swir.figure_verify_source", ...
        "swir.measure_grid","swir.analysis_auc_bootstrap"]
    assert(~isempty(which(char(name))),'samrerun:Dependency','Missing required helper: %s.',char(name));
end
required=["nominal_measurements.csv","paired_ablation.csv","ita_regression.csv","subjects.csv", ...
    "prepost_measurements.csv","paired_support_audit.csv","baseline_alignment_audit.csv", ...
    "roc_summary.csv","roc_differences.csv"];
X=swir.figure_context(projectRoot,runID,'Figure_S11',required);
Run=X.Run;subjects=string(Run.Subjects(:));
expected=string(compose('subj_%02d',(7:30)'));
assert(numel(subjects)==24&&isequal(sort(subjects),expected),'samrerun:Cohort', ...
    'The locked run must contain exactly subj_07 through subj_30.');
assert(string(Run.Config.PrimaryReader)=="reader01",'samrerun:Reference','Reader 1 must be the primary reference.');
assert(isequal(sort(string(Run.Config.Readers(:))),string(compose('reader%02d',(1:4)'))), ...
    'samrerun:Readers','Expected the four current human readers.');
O=struct('Seed',double(Run.Config.Seed),'nBoot',double(Run.Config.BootstrapN));
assert(isfinite(O.Seed)&&isfinite(O.nBoot)&&O.nBoot>=1&&O.nBoot==fix(O.nBoot), ...
    'samrerun:Statistics','Invalid frozen seed or bootstrap count.');
methods=["sam_v2_one_click_box_raw";"sam_v2_one_click_box_encoded"; ...
    "medsam_one_click_box_raw";"medsam_one_click_box_encoded"];
labels=["SAM 2.1 (unencoded)";"SAM 2.1 (encoded)"; ...
    "MedSAM (unencoded)";"MedSAM (encoded)"];
final="Encoded_SWIR_historicalStretch";photo="iPhone_RGB";conditions=[final photo];
assert(isfile(opt.InventoryFile),'samrerun:Inventory', ...
    'Supply the audited rerun_mask_inventory.csv using InventoryFile.');
I=swir.read_table(string(opt.InventoryFile));
validateInventory(I,methods,expected);
N=X.Tables.nominal_measurements;
M=X.Tables.subjects;
need(M,["Subject","ITA"],'subjects.csv');
[yes,at]=ismember(subjects,string(M.Subject));
assert(all(yes)&&height(M)==24&&numel(unique(string(M.Subject)))==24, ...
    'samrerun:Subjects','Locked participant metadata must contain each subject once.');
M=M(at,:);ita=number(M.ITA);
assert(all(isfinite(ita)),'samrerun:ITA','Every participant requires a finite locked ITA.');
[humanLow,humanHigh,humanSWIR,humanPhoto]=humanScores(N,subjects,conditions);
root=string(opt.OutputRoot);
if strlength(root)==0,root=fullfile(projectRoot,'tables','sam_reruns');end
root=canonical(root);
locked=canonical(Run.LockedRoot);
assert(~(root==locked||startsWith(root,locked+filesep)), ...
    'samrerun:Output','OutputRoot must be outside the locked results directory.');
if ~isfolder(root),mkdir(root);end
uid=string(char(java.util.UUID.randomUUID));
tag=string(datetime('now','TimeZone','UTC','Format','yyyyMMdd_HHmmss'));
out=fullfile(root,runID+"_sam_v1_"+tag+"_"+uid);
assert(~isfolder(out),'samrerun:Output','Output folder unexpectedly exists.');
mkdir(out);audit=fullfile(out,'audit');mkdir(audit);
frozen=fullfile(out,'input_masks');mkdir(frozen);
copyChecked(string(opt.InventoryFile),fullfile(audit,'rerun_mask_inventory.csv'));
copyChecked(string(mfilename('fullpath'))+".m",fullfile(audit,'run_sam_rerun_integration_v1.m'));
started=utcnow();modelRows={};pairedRows={};overlapRows={};parityRows={};pairedParityRows={};
maskRows={};imageRows={};roiRows={};supportRows={};
inputRoot="";archiveHash="";unpack="";
try
    [inputRoot,archiveHash,unpack]=resolveInput(maskInput);
    cleanup=onCleanup(@()removeTemporary(unpack)); %#ok<NASGU>
    checkMaskFiles(inputRoot,I);
    Code=codeInventory(projectRoot);
    writetable(Code,fullfile(audit,'analysis_code_sources.csv'));
    usedTables=table(X.SourceFiles(:),X.SourceHashes(:), ...
        'VariableNames',{'Path','SHA256'});
    writetable(usedTables,fullfile(audit,'locked_table_sources.csv'));
    fprintf('SAM rerun: 96 pinned mask files; %d bootstrap resamples; seed %g.\n',O.nBoot,O.Seed);
    for s=1:numel(subjects)
        subject=subjects(s);
        fprintf('SAM scoring | %s (%d/24)\n',char(subject),s);
        [P,caches,im]=loadImages(X,subject,'five_min',conditions);
        imageRows{end+1,1}=im; %#ok<AGROW>
        [Pre,preCaches,im]=loadImages(X,subject,'pre',conditions);
        imageRows{end+1,1}=im; %#ok<AGROW>
        [L1,B1,Q1,src]=swir.figure_roi(X,subject,'reader01');
        assert(isequal(size(L1),size(B1),size(P.Support))&&~any(L1(:)&B1(:)) ...
            &&nnz(L1)>0&&nnz(B1)>0,'samrerun:Reference','Invalid Reader 1 grid/masks for %s.',char(subject));
        roiRows{end+1,1}=src; %#ok<AGROW>
        k=find(string({Q1.Variants.ID})==string(Q1.NominalVariantID));V1=Q1.Variants(k);
        [Pair,pa]=pairedSupport(X,subject,Pre,P,Q1);
        supportRows{end+1,1}=pa; %#ok<AGROW>
        for c=1:2
            z=swir.measure_row(Run,subject,'reader01',conditions(c),'five_min', ...
                P,Q1,V1,caches{c},P.Support,'single_acquisition_support',"");
            lockedRow=uniqueScore(N,subject,'reader01',conditions(c));
            pr=parity(z,lockedRow,subject,conditions(c));
            parityRows{end+1,1}=pr; %#ok<AGROW>
            assert(pr.PASS,'samrerun:HumanParity', ...
                'Reader 1 parity failed for %s / %s: %s',char(subject),char(conditions(c)),char(pr.Message));
            pairImages={Pre,P};pairCaches={preCaches{c},caches{c}};times=["pre","five_min"];
            for t=1:2
                z=swir.measure_row(Run,subject,'reader01',conditions(c),times(t), ...
                    pairImages{t},Q1,V1,pairCaches{t},Pair.PreSupport,Pair.SupportPolicy,"");
                z.ReviewID=Pair.ReviewID;z.ReviewHash=Pair.ReviewHash;
                lockedRow=uniqueScore(X.Tables.prepost_measurements,subject,'reader01',conditions(c),times(t));
                pp=parity(z,lockedRow,subject,conditions(c));pp.Timepoint=times(t);
                pairedParityRows{end+1,1}=pp; %#ok<AGROW>
                assert(pp.PASS,'samrerun:PairedHumanParity', ...
                    'Reader 1 paired parity failed for %s / %s / %s: %s', ...
                    char(subject),char(conditions(c)),char(times(t)),char(pp.Message));
            end
        end
        for m=1:numel(methods)
            ii=find(string(I.Subject)==subject&string(I.Method)==methods(m));
            q=I(ii,:);relative=string(q.RelativePath);
            source=fullfile(inputRoot,relative);dest=fullfile(frozen,relative);
            assert(swir.hash_file(source)==string(q.FileSHA256),'samrerun:MaskHash', ...
                'The supplied file differs from the audited rerun: %s.',char(source));
            copyChecked(source,dest);
            assert(swir.hash_file(dest)==string(q.FileSHA256),'samrerun:MaskCopy','Frozen mask copy hash mismatch.');
            [L,B]=readMasks(dest,size(P.Support));
            assert(nnz(L&P.Support)>0&&nnz(B&P.Support)>0,'samrerun:EmptySupportedMask', ...
                '%s / %s has an empty ROI after the frozen image support is applied.',char(subject),char(methods(m)));
            maskHash=swir.hash_array(cat(3,L,B));
            assert(maskHash==string(q.MaskPairSHA256),'samrerun:MaskIdentity','Mask array fingerprint mismatch.');
            V=struct('ID',"model_supplied_nominal",'LesionMask',L,'BackgroundMask',B, ...
                'LesionPolicyID',"model_supplied",'BackgroundPolicyID',"model_supplied");
            Q=struct('Subject',subject,'ReaderID',methods(m),'SourceKind',"model", ...
                'SnapshotID',"",'RevisionID',maskHash,'NominalVariantID',V.ID, ...
                'SourceHash',string(q.FileSHA256),'SensitivityStatus',"not_requested",'Variants',V);
            ov=swir.measure_overlap(Run,subject,["reader01";methods(m)],{Q1;Q});
            assert(height(ov)==1&&string(ov.Status)=="measured",'samrerun:Overlap', ...
                'Could not measure Dice for %s / %s.',char(subject),char(methods(m)));
            overlapRows{end+1,1}=ov; %#ok<AGROW>
            for c=1:2
                z=swir.measure_row(Run,subject,methods(m),conditions(c),'five_min', ...
                    P,Q,V,caches{c},P.Support,'single_acquisition_support',"");
                assert(truth(z.MeanColorComputable)&&isfinite(z.DeltaE_CIE76), ...
                    'samrerun:Measurement','Invalid DeltaE for %s / %s / %s: %s', ...
                    char(subject),char(methods(m)),char(conditions(c)),char(z.Message));
                modelRows{end+1,1}=z; %#ok<AGROW>
                pairImages={Pre,P};pairCaches={preCaches{c},caches{c}};times=["pre","five_min"];
                assert(nnz(L&Pair.PreSupport)>0&&nnz(B&Pair.PreSupport)>0,'samrerun:EmptyPairedMask', ...
                    'Reviewed common coverage empties a model ROI for %s / %s.',char(subject),char(methods(m)));
                for t=1:2
                    z=swir.measure_row(Run,subject,methods(m),conditions(c),times(t), ...
                        pairImages{t},Q,V,pairCaches{t},Pair.PreSupport,Pair.SupportPolicy,"");
                    z.ReviewID=Pair.ReviewID;z.ReviewHash=Pair.ReviewHash;
                    assert(truth(z.MeanColorComputable)&&isfinite(z.DeltaE_CIE76), ...
                        'samrerun:PairedMeasurement','Invalid paired model DeltaE: %s / %s / %s / %s.', ...
                        char(subject),char(methods(m)),char(conditions(c)),char(times(t)));
                    pairedRows{end+1,1}=z; %#ok<AGROW>
                end
            end
            mr=struct('Subject',subject,'Method',methods(m),'RelativePath',relative, ...
                'OriginalPath',string(source),'FrozenPath',string(dest), ...
                'FileSHA256',string(q.FileSHA256),'Rows',size(L,1),'Columns',size(L,2), ...
                'LesionMaskSHA256',swir.hash_array(L),'BackgroundMaskSHA256',swir.hash_array(B), ...
                'MaskPairSHA256',maskHash,'LesionPixels',nnz(L),'BackgroundPixels',nnz(B), ...
                'SupportedLesionPixels',nnz(L&P.Support),'SupportedBackgroundPixels',nnz(B&P.Support), ...
                'ExcludedLesionPixels',nnz(L&~P.Support),'ExcludedBackgroundPixels',nnz(B&~P.Support), ...
                'PairedLesionPixels',nnz(L&Pair.PreSupport),'PairedBackgroundPixels',nnz(B&Pair.PreSupport), ...
                'InputCondition',inputLabel(methods(m)),'InputStretch',"not embedded in supplied mask MAT", ...
                'CheckpointAndPrompts',"not embedded in supplied mask MAT",'SourceRunID',runID);
            maskRows{end+1,1}=mr; %#ok<AGROW>
        end
        % Checkpoints live only in the new extension directory. They make an
        % interrupted analysis diagnosable without altering the frozen run.
        writeProgress(out,audit,modelRows,overlapRows,parityRows,maskRows,imageRows,roiRows);
        writePairedProgress(out,audit,pairedRows,pairedParityRows,supportRows);
    end
    Scores=struct2table(vertcat(modelRows{:}));Overlap=vertcat(overlapRows{:});
    Parity=struct2table(vertcat(parityRows{:}));
    assert(height(Scores)==192&&height(Overlap)==96&&height(Parity)==48&&all(Parity.PASS), ...
        'samrerun:Complete','Incomplete cohort or failed Reader 1 parity.');
    [Q,D,A,B,C,descriptive]=summaries(Scores,Overlap,subjects,ita,humanLow,humanHigh,methods,labels,conditions,Run,O);
    Paired=struct2table(vertcat(pairedRows{:}));
    assert(height(Paired)==384&&numel(pairedParityRows)==96,'samrerun:PairedComplete', ...
        'Expected 384 model pre/post scores and 96 Reader 1 paired-score checks.');
    [TableS2B,ROCSummary,ROCCurves,ROCDifferences,GroupStatistics]=rocAndGroup( ...
        Scores,Paired,subjects,ita,methods,labels,conditions,Run,O);
    StatsParity=statisticsParity(X,humanSWIR(:,1),humanPhoto(:,1),ita,O);
    StatsParity=[StatsParity;rocStatisticsParity(X,subjects,conditions,O)];
    writetable(StatsParity,fullfile(audit,'reader01_statistics_parity.csv'));
    assert(all(StatsParity.PASS),'samrerun:StatisticsParity', ...
        'Core statistics do not reproduce Reader 1 locked gain/slope summaries. See audit/reader01_statistics_parity.csv.');
    summaryFile=fullfile(out,'model_summary.csv');participantFile=fullfile(out,'model_participant_gain.csv');
    writetable(Q,summaryFile);writetable(D,participantFile);
    writetable(A,fullfile(out,'model_paired_statistics.csv'));
    writetable(B,fullfile(out,'model_ita_statistics.csv'));
    writetable(C,fullfile(out,'model_mask_overlap_summary.csv'));
    writetable(descriptive,fullfile(out,'model_descriptive_statistics.csv'));
    writetable(TableS2B,fullfile(out,'model_table_s2b.csv'));
    writetable(ROCSummary,fullfile(out,'model_roc_summary.csv'));
    writetable(ROCCurves,fullfile(out,'model_roc_curves.csv'));
    writetable(ROCDifferences,fullfile(out,'model_roc_differences.csv'));
    writetable(GroupStatistics,fullfile(out,'model_pigmentation_groups.csv'));
    writeHumanSources(out,subjects,ita,humanSWIR,humanPhoto,Run);
    LockFile=fullfile(Run.LockedRoot,'LOCK.json');
    Provenance=struct('SchemaVersion',"sam_rerun_integration_v1",'Status',"complete", ...
        'PASS',true,'StartedUTC',started,'CompletedUTC',utcnow(),'SourceRunID',runID, ...
        'LockFile',string(LockFile),'LockSHA256',swir.hash_file(LockFile), ...
        'FrozenCodeHash',string(Run.CodeHash),'ActiveCodeHash',string(Run.ReviewCodeHash), ...
        'ConfigHash',string(Run.ConfigHash),'MetadataHash',string(Run.MetadataHash), ...
        'MATLABVersion',string(version),'MATLABRelease',string(version('-release')), ...
        'MaskInput',maskInput,'MaskArchiveSHA256',archiveHash, ...
        'ExpectedMaskInventorySHA256',swir.hash_file(string(opt.InventoryFile)), ...
        'Subjects',subjects,'Methods',methods,'NParticipants',24,'NMaskPairs',96, ...
        'NModelScores',192,'NReader1ImageParityChecks',height(Parity), ...
        'NModelPairedScores',384,'NReader1PairedImageParityChecks',96, ...
        'OptionalNominalBDUnavailable',nnz(~truth(Scores.BDComputable)), ...
        'OptionalPairedBDUnavailable',nnz(~truth(Paired.BDComputable)), ...
        'NReader1StatisticParityChecks',height(StatsParity), ...
        'ScoringConditions',conditions,'Timepoint',"five_min", ...
        'ScoringPolicy',"Each model mask pair scores final encoded/stretched SWIR and the registered color-corrected photograph on frozen single-acquisition support", ...
        'DicePolicy',"Full supplied nominal masks against current Reader 1 before image-support exclusion; median and MATLAB prctile [25 75]", ...
        'GainInterval',"Participant-bootstrap percentile 95% interval using core p15_math paired", ...
        'SlopeInterval',"HC3 t 95% interval, df=22, per 10 degrees ITA using core p15_math slope", ...
        'ROCPolicy',"Model-specific full nominal geometry at both time points, intersected with the LOCK-VERIFIED Reader 1 v27 common coverage; higher score is positive, never flipped", ...
        'ROCInterval',"Participant-pair percentile bootstrap; identical participant draws for SWIR and photograph AUC gain", ...
        'PigmentationContrast',"Darker ITA<10 minus lighter ITA>=10 mean final SWIR DeltaE, Welch 95% CI, nominal five-minute support", ...
        'BootstrapSeed',O.Seed,'BootstrapN',O.nBoot, ...
        'ModelMultiplicityPolicy',"Descriptive robustness analysis; unadjusted diagnostic p values only; no changes to the eight planned human ablations or four-human ICC", ...
        'InferenceProvenance',"User-supplied rerun masks. The MAT files contain masks only; inference-image fingerprints, stretch settings, checkpoints and prompts are not embedded and were not independently verified by this scorer.", ...
        'ProtocolConfirmed',false, ...
        'ProtocolNotes',string(opt.ProtocolNotes), ...
        'LockedResultsModified',false,'OutputFolder',out);
    swir.write_json(fullfile(out,'provenance.json'),Provenance);
    writeReadme(out,Run,O);
    writeOutputHashes(out);
    zipPath=out+".zip";zip(char(zipPath),{char(extractAfter(out,root+filesep))},char(root));
    Report=struct('PASS',true,'RunID',runID,'OutputFolder',out,'Summary',Q, ...
        'ParticipantGain',D,'SummaryFile',summaryFile,'ParticipantGainFile',participantFile, ...
        'TableS2B',TableS2B,'TableS2BFile',fullfile(out,'model_table_s2b.csv'), ...
        'MeasurementFile',fullfile(out,'model_nominal_measurements.csv'), ...
        'OverlapFile',fullfile(out,'model_mask_overlap.csv'),'AuditFolder',audit, ...
        'ProtocolConfirmed',false,'ReportZip',zipPath);
    fprintf('\nSAM rerun scoring complete: 96 mask pairs, 192 scores, 48 Reader 1 parity checks.\n');
    fprintf('Paired analysis: 384 pre/post model scores and 96 Reader 1 paired-score checks.\n');
    fprintf('Summary: %s\nReport ZIP: %s\n',char(summaryFile),char(zipPath));
catch ME
    writeProgress(out,audit,modelRows,overlapRows,parityRows,maskRows,imageRows,roiRows);
    writePairedProgress(out,audit,pairedRows,pairedParityRows,supportRows);
    F=struct('SchemaVersion',"sam_rerun_integration_v1",'Status',"failed",'PASS',false, ...
        'SourceRunID',runID,'StartedUTC',started,'FailedUTC',utcnow(), ...
        'Identifier',string(ME.identifier),'Message',string(ME.message),'OutputFolder',out);
    swir.write_json(fullfile(out,'FAILED.json'),F);
    warning('samrerun:Audit','Failure details and any completed rows were saved in %s.',char(out));
    rethrow(ME);
end
end

function validateInventory(I,methods,subjects)
need(I,["Method","Subject","RelativePath","FileSHA256","Rows","Columns", ...
    "LesionPixels","BackgroundPixels","MaskPairSHA256"],'mask inventory');
assert(height(I)==96,'samrerun:Inventory','Expected 96 mask inventory rows.');
for m=1:4
    q=I(string(I.Method)==methods(m),:);
    assert(height(q)==24&&isequal(sort(string(q.Subject)),subjects), ...
        'samrerun:Inventory','Expected one mask file per subject for %s.',char(methods(m)));
end
rel=string(I.RelativePath);
assert(numel(unique(rel))==96&&all(~startsWith(rel,["/","\"])) ...
    &&all(~contains(rel,".."))&&all(~contains(rel,":")), ...
    'samrerun:Inventory','Invalid or duplicate relative mask paths.');
assert(all(strlength(string(I.FileSHA256))==64),'samrerun:Inventory','Expected SHA256 file identities.');
end

function [root,hash,temporary]=resolveInput(input)
hash="";temporary="";
if isfile(input)
    [~,~,ext]=fileparts(input);
    assert(strcmpi(ext,'.zip'),'samrerun:MaskInput','Mask input must be a ZIP or extracted folder.');
    hash=swir.hash_file(input);temporary=string(tempname);mkdir(temporary);
    % Validate member paths before extraction. Ignore macOS sidecars later.
    jf=java.util.zip.ZipFile(char(input));closeZip=onCleanup(@()jf.close());
    entries=jf.entries();
    while entries.hasMoreElements()
        entry=entries.nextElement();name=replace(string(entry.getName()),'\','/');
        assert(~startsWith(name,'/')&&~contains(name,':') ...
            &&~any(split(name,'/')==".."),'samrerun:ZIP','Unsafe ZIP member path.');
    end
    clear closeZip
    unzip(char(input),char(temporary));root=temporary;
else
    assert(isfolder(input),'samrerun:MaskInput','Mask input does not exist: %s.',char(input));root=input;
end
if isfolder(fullfile(root,'v2_Run')),root=fullfile(root,'v2_Run');end
root=canonical(root);
for folder=["sam_v2_one_click_box_run_v2","medsam_one_click_box_run_v2"]
    assert(isfolder(fullfile(root,folder)),'samrerun:MaskInput', ...
        'Expected %s inside %s.',char(folder),char(root));
end
end

function checkMaskFiles(root,I)
actual=strings(0,1);
for folder=["sam_v2_one_click_box_run_v2","medsam_one_click_box_run_v2"]
    f=dir(fullfile(root,folder,'*.mat'));names=string({f.name})';names=names(~startsWith(names,'._'));
    actual=[actual;folder+"/"+names]; %#ok<AGROW>
end
assert(isequal(sort(actual),sort(replace(string(I.RelativePath),'\','/'))), ...
    'samrerun:MaskFiles','Mask input must contain exactly the 96 audited subject/configuration MAT files.');
end

function [P,caches,row]=loadImages(X,subject,timepoint,conditions)
timepoint=string(timepoint);p=fullfile(X.Run.ProcessedRoot,'images',subject,timepoint+'.mat');
hash=swir.figure_verify_source(X,p);a=load(p,'P');
assert(isfield(a,'P')&&isstruct(a.P)&&isscalar(a.P),'samrerun:Image','Missing scalar P record.');P=a.P;
assert(string(P.Subject)==subject&&string(P.Timepoint)==timepoint,'samrerun:Image','Wrong acquisition identity.');
assert(islogical(P.Support)&&ismatrix(P.Support)&&any(P.Support(:)), ...
    'samrerun:Support','Expected nonempty logical frozen image support.');
caches=cell(1,2);fingerprints=strings(1,2);
for c=1:2
    k=find(string({P.Images.Name})==conditions(c));
    assert(isscalar(k),'samrerun:Condition','Expected one %s image.',char(conditions(c)));
    rgb=P.Images(k).RGB;
    assert(isa(rgb,'double')&&isreal(rgb)&&ndims(rgb)==3&&size(rgb,3)==3 ...
        &&isequal([size(rgb,1) size(rgb,2)],size(P.Support)), ...
        'samrerun:ImageGrid','Expected canonical double RGB on the frozen support grid.');
    fingerprints(c)=swir.hash_array(rgb);
    assert(fingerprints(c)==string(P.Images(k).Fingerprint),'samrerun:ImageHash','RGB fingerprint mismatch.');
    caches{c}=r06_measure(rgb);
end
row=struct('Subject',subject,'SourceRunID',string(X.Run.ID),'Timepoint',timepoint, ...
    'Path',string(p),'SHA256',hash,'AcquisitionID',string(P.AcquisitionID), ...
    'SourceHash',string(P.SourceHash),'Rows',size(P.Support,1),'Columns',size(P.Support,2), ...
    'SupportSHA256',swir.hash_array(P.Support),'SWIRCondition',conditions(1), ...
    'SWIRImageFingerprint',fingerprints(1),'PhotoCondition',conditions(2), ...
    'PhotoImageFingerprint',fingerprints(2));
end

function [L,B]=readMasks(file,grid)
a=load(file,'roi_mask','background_mask');
assert(isfield(a,'roi_mask')&&isfield(a,'background_mask'),'samrerun:MaskFields', ...
    'Expected roi_mask and background_mask in %s.',char(file));
L=binaryMask(a.roi_mask,'roi_mask',file);B=binaryMask(a.background_mask,'background_mask',file);
assert(isequal(size(L),size(B),grid),'samrerun:MaskGrid', ...
    'Mask grid differs from canonical images: %s. No automatic resizing or transposing is permitted.',char(file));
assert(nnz(L)>0&&nnz(B)>0,'samrerun:EmptyMask','Empty lesion/background mask in %s.',char(file));
assert(~any(L(:)&B(:)),'samrerun:MaskOverlap','Lesion and background masks overlap in %s.',char(file));
end

function [Pair,row]=pairedSupport(X,subject,pre,post,Q1)
% The fresh lock already contains the approved Reader 1 pre/post coverage.
% Reuse this frozen image-space support, not current mutable review files.
% The model's own lesion/background geometry is applied separately later.
file=fullfile(X.Run.ProcessedRoot,'paired_masks','reader01',subject+'.mat');
sha=swir.figure_verify_source(X,file);a=load(file,'Pair');
assert(isfield(a,'Pair')&&isstruct(a.Pair)&&isscalar(a.Pair), ...
    'samrerun:PairedRecord','Missing scalar paired-mask record for %s.',char(subject));
Pair=a.Pair;
fields={'RunID','Subject','ReaderID','PreSupport','PostSupport','PreVariant','PostVariant', ...
    'PreSourceHash','PostSourceHash','SupportPolicy','ReviewID','ReviewHash','CoverageReferenceReader'};
assert(all(isfield(Pair,fields)),'samrerun:PairedSchema','Incomplete v27 paired-mask record.');
assert(string(Pair.RunID)==string(X.Run.ID)&&string(Pair.Subject)==subject ...
    &&string(Pair.ReaderID)=="reader01"&&string(Pair.CoverageReferenceReader)=="reader01" ...
    &&string(Pair.SupportPolicy)=="reader01_common_coverage_v27", ...
    'samrerun:PairedPolicy','Expected this run/subject and the approved Reader 1 v27 common-coverage policy.');
assert(string(Pair.PreSourceHash)==string(pre.SourceHash) ...
    &&string(Pair.PostSourceHash)==string(post.SourceHash), ...
    'samrerun:PairedSources','Paired-mask source identities differ from the current canonical acquisitions.');
[grid,message,gridID]=swir.measure_grid(pre,post);
assert(strlength(message)==0,'samrerun:PairedGrid','%s',char(message));
assert(islogical(Pair.PreSupport)&&islogical(Pair.PostSupport) ...
    &&isequal(size(Pair.PreSupport),size(grid))&&isequal(Pair.PreSupport,Pair.PostSupport) ...
    &&any(Pair.PreSupport(:))&&~any(Pair.PreSupport(:)&~grid(:)), ...
    'samrerun:PairedSupport','The saved reviewed support must be identical at both times and contained in common image support.');
v=Q1.Variants(string({Q1.Variants.ID})==string(Q1.NominalVariantID));
assert(isscalar(v),'samrerun:Reference','Expected one Reader 1 nominal variant.');
for name=["PreVariant","PostVariant"]
    q=Pair.(name);
    assert(isequal(q.LesionMask,v.LesionMask)&&isequal(q.BackgroundMask,v.BackgroundMask), ...
        'samrerun:PairedGeometry','The saved v27 Reader 1 geometry differs from the latest nominal reference.');
end
T=X.Tables.paired_support_audit;
need(T,["Subject","ReaderID","Status","ResultSHA256","ReviewID","ReviewHash","SupportPolicy"], ...
    'paired_support_audit.csv');
t=T(string(T.Subject)==subject&string(T.ReaderID)=="reader01",:);
assert(height(t)==1&&string(t.Status)=="available"&&string(t.ResultSHA256)==sha ...
    &&string(t.ReviewID)==string(Pair.ReviewID)&&string(t.ReviewHash)==string(Pair.ReviewHash) ...
    &&string(t.SupportPolicy)==string(Pair.SupportPolicy), ...
    'samrerun:PairedAudit','The frozen paired-support audit does not verify this Reader 1 artifact.');
B=X.Tables.baseline_alignment_audit;b=B(string(B.Subject)==subject,:);
assert(height(b)==1&&string(b.Status)=="available" ...
    &&string(b.ReviewID)==string(Pair.ReviewID)&&string(b.ReviewHash)==string(Pair.ReviewHash), ...
    'samrerun:ReviewAudit','The frozen baseline audit does not verify the saved accepted review.');
row=struct('Subject',subject,'Path',string(file),'SHA256',sha, ...
    'SupportSHA256',swir.hash_array(Pair.PreSupport),'AnalysisGridID',string(gridID), ...
    'CoverageReferenceReader',"reader01",'SupportPolicy',string(Pair.SupportPolicy), ...
    'ReviewID',string(Pair.ReviewID),'ReviewHash',string(Pair.ReviewHash), ...
    'CommonImagePixels',nnz(grid),'ReviewedSupportPixels',nnz(Pair.PreSupport), ...
    'ExcludedCommonPixels',nnz(grid&~Pair.PreSupport), ...
    'ModelGeometryPolicy',"Each model retains its own full nominal masks; only this reviewed support is shared", ...
    'SourceRunID',string(X.Run.ID));
end

function y=binaryMask(x,name,file)
assert((isnumeric(x)||islogical(x))&&isreal(x)&&ismatrix(x)&&~issparse(x) ...
    &&all(isfinite(x(:)))&&all(x(:)==0|x(:)==1),'samrerun:BinaryMask', ...
    '%s must be a dense binary two-dimensional array in %s.',name,char(file));
y=logical(x);
end

function q=uniqueScore(N,subject,reader,condition,timepoint)
if nargin<5,timepoint="five_min";end
q=N(string(N.Subject)==subject&string(N.ReaderID)==reader ...
    &string(N.Timepoint)==timepoint&string(N.ConditionName)==condition,:);
assert(height(q)==1,'samrerun:LockedScore','Missing or duplicate locked score for %s / %s / %s.', ...
    char(subject),char(reader),char(condition));
assert(truth(q.MeanColorComputable)&&isfinite(number(q.DeltaE_CIE76)), ...
    'samrerun:LockedScore','The locked comparison score is not computable.');
end

function r=parity(z,q,subject,condition)
fields=["DeltaE_CIE76","BhattacharyyaRGB","BD_R","BD_G","BD_B", ...
    "LesionMeanL","LesionMeanA","LesionMeanB","BackgroundMeanL","BackgroundMeanA","BackgroundMeanB"];
need(q,[fields "MaskFingerprint" "ImageFingerprint" "SupportHash"],'locked nominal score');
ok=truth(z.MeanColorComputable);worst=0;message=strings(0,1);
for f=fields
    x=double(z.(f));y=number(q.(f));same=isfinite(x)&&isfinite(y)&&abs(x-y)<=1e-10+1e-10*abs(y);
    ok=ok&&same;if ~same,message(end+1)=f;end %#ok<AGROW>
    if isfinite(x)&&isfinite(y),worst=max(worst,abs(x-y));else,worst=Inf;end
end
for f=["MaskFingerprint","ImageFingerprint","SupportHash"]
    same=string(z.(f))==string(q.(f));ok=ok&&same;
    if ~same,message(end+1)=f;end %#ok<AGROW>
end
r=struct('Subject',subject,'ConditionName',condition,'LockedDeltaE',number(q.DeltaE_CIE76), ...
    'RecomputedDeltaE',double(z.DeltaE_CIE76),'MaxAbsoluteMetricDifference',worst, ...
    'PASS',ok,'Message',strjoin(message,", "));
end

function [lo,hi,S,P]=humanScores(N,subjects,conditions)
need(N,["Subject","ReaderID","SourceKind","Timepoint","ConditionName","MeanColorComputable", ...
    "DeltaE_CIE76","MaskFingerprint","SupportHash"],'nominal_measurements.csv');
S=nan(24,4);P=S;
for r=1:4
    reader=string(sprintf('reader%02d',r));
    for s=1:24
        a=uniqueScore(N,subjects(s),reader,conditions(1));b=uniqueScore(N,subjects(s),reader,conditions(2));
        assert(string(a.SourceKind)=="human"&&string(b.SourceKind)=="human" ...
            &&string(a.MaskFingerprint)==string(b.MaskFingerprint) ...
            &&string(a.SupportHash)==string(b.SupportHash), ...
            'samrerun:HumanMasks','Locked human gain must use the same masks and support in both conditions.');
        S(s,r)=number(a.DeltaE_CIE76);P(s,r)=number(b.DeltaE_CIE76);
    end
end
lo=min(S-P,[],2);hi=max(S-P,[],2);
end

function [Q,D,A,B,C,E]=summaries(T,H,subjects,ita,humanLow,humanHigh,methods,labels,conditions,Run,O)
qrows={};drows={};arows={};brows={};crows={};erows={};
order=table(subjects,ita,'VariableNames',{'Subject','ITA'});order=sortrows(order,{'ITA','Subject'});
[~,rank]=ismember(subjects,order.Subject);group=repmat("Lighter",24,1);group(ita<10)="Darker";
for m=1:4
    sw=nan(24,1);ph=sw;ld=sw;bd=sw;
    for s=1:24
        a=uniqueScore(T,subjects(s),methods(m),conditions(1));b=uniqueScore(T,subjects(s),methods(m),conditions(2));
        assert(string(a.MaskFingerprint)==string(b.MaskFingerprint) ...
            &&string(a.SupportHash)==string(b.SupportHash),'samrerun:ModelPair', ...
            'The model SWIR/photo scores must use identical masks and support.');
        sw(s)=number(a.DeltaE_CIE76);ph(s)=number(b.DeltaE_CIE76);
        h=H(string(H.Subject)==subjects(s)&string(H.ReaderA)=="reader01"&string(H.ReaderB)==methods(m),:);
        assert(height(h)==1,'samrerun:ModelDice','Missing or repeated model Dice row.');
        ld(s)=number(h.LesionDice);bd(s)=number(h.BackgroundDice);
    end
    assert(all(isfinite([sw;ph;ld;bd])),'samrerun:Finite','All 24 participant values are required per configuration.');
    gain=sw-ph;a=p15_math('paired',sw,ph,O);b=p15_math('slope',ita,sw,O);
    lq=prctile(ld,[25 50 75]);bq=prctile(bd,[25 50 75]);
    q=struct('Method',methods(m),'Label',labels(m),'Kind',"Model",'N',24, ...
        'Gain',a.MeanDifference,'GainLo',a.BootstrapMeanCIL,'GainHi',a.BootstrapMeanCIU, ...
        'Slope',b.SlopePer10ITA,'SlopeLo',b.HC3CIL,'SlopeHi',b.HC3CIU, ...
        'DiceWheal',lq(2),'DiceWhealLo',lq(1),'DiceWhealHi',lq(3), ...
        'DiceBackground',bq(2),'DiceBackgroundLo',bq(1),'DiceBackgroundHi',bq(3), ...
        'GainCIMethod',"participant-bootstrap 95% CI", ...
        'DiceIntervalMethod',"median and interquartile range",'SourceRunID',string(Run.ID));
    qrows{end+1,1}=q; %#ok<AGROW>
    d=table(rank,subjects,ita,group,repmat(methods(m),24,1),repmat(labels(m),24,1), ...
        sw,ph,gain,humanLow,humanHigh,repmat(string(Run.ID),24,1), ...
        'VariableNames',{'ParticipantOrder','Subject','ITA','Group','Method','Label','SWIRDeltaE', ...
        'PhotoDeltaE','Gain','HumanMin','HumanMax','SourceRunID'});
    drows{end+1,1}=sortrows(d,'ParticipantOrder'); %#ok<AGROW>
    aa=struct2table(a);aa.Method=repmat(methods(m),height(aa),1);aa.SourceRunID=string(Run.ID);
    aa.ConditionA=conditions(1);aa.ConditionB=conditions(2);aa.Metric="DeltaE_CIE76";
    arows{end+1,1}=aa; %#ok<AGROW>
    bb=struct2table(b);bb.Method=methods(m);bb.SourceRunID=string(Run.ID);bb.ConditionName=conditions(1);bb.Metric="DeltaE_CIE76";
    brows{end+1,1}=bb; %#ok<AGROW>
    cc=struct('Method',methods(m),'ReferenceReader',"reader01",'N',24, ...
        'MedianLesionDice',lq(2),'LesionDiceQ1',lq(1),'LesionDiceQ3',lq(3), ...
        'MedianBackgroundDice',bq(2),'BackgroundDiceQ1',bq(1),'BackgroundDiceQ3',bq(3), ...
        'LesionDiceMin',min(ld),'LesionDiceMax',max(ld), ...
        'BackgroundDiceMin',min(bd),'BackgroundDiceMax',max(bd),'SourceRunID',string(Run.ID));
    crows{end+1,1}=cc; %#ok<AGROW>
    vectors={sw,ph,gain};names=[conditions "SWIR_minus_photography"];
    for j=1:3
        e=struct2table(p15_math('describe',vectors{j},O));e.Method=methods(m);e.Quantity=names(j);e.SourceRunID=string(Run.ID);
        erows{end+1,1}=e; %#ok<AGROW>
    end
end
Q=struct2table(vertcat(qrows{:}));D=vertcat(drows{:});A=vertcat(arows{:});B=vertcat(brows{:});
C=struct2table(vertcat(crows{:}));E=vertcat(erows{:});
end

function S=statisticsParity(X,sw,ph,ita,O)
a=p15_math('paired',sw,ph,O);b=p15_math('slope',ita,sw,O);
A=X.Tables.paired_ablation;
A=A(string(A.ReaderID)=="reader01"&string(A.Metric)=="DeltaE_CIE76" ...
    &string(A.ConditionA)=="Encoded_SWIR_historicalStretch"&string(A.ConditionB)=="iPhone_RGB",:);
B=X.Tables.ita_regression;
B=B(string(B.ReaderID)=="reader01"&string(B.Metric)=="DeltaE_CIE76" ...
    &string(B.ConditionName)=="Encoded_SWIR_historicalStretch",:);
assert(height(A)==1&&height(B)==1&&number(A.N)==24&&number(B.N)==24, ...
    'samrerun:StatsReference','Missing or duplicate complete Reader 1 summary.');
rows={};
for f=["MeanDifference","MeanCIL","MeanCIU","BootstrapMeanCIL","BootstrapMeanCIU"]
    rows{end+1,1}=checkStatistic("paired",f,double(a.(f)),number(A.(f))); %#ok<AGROW>
end
for f=["SlopePer10ITA","HC3CIL","HC3CIU"]
    rows{end+1,1}=checkStatistic("slope",f,double(b.(f)),number(B.(f))); %#ok<AGROW>
end
S=struct2table(vertcat(rows{:}));
end

function [S,R,C,D,G]=rocAndGroup(N,T,subjects,ita,methods,labels,conditions,Run,O)
dark=ita<10;light=ita>=10;
assert(nnz(dark)==12&&nnz(light)==12,'samrerun:Groups','Expected 12 darker and 12 lighter participants.');
srows={};rrows={};crows={};drows={};grows={};
for m=1:numel(methods)
    [pre,post]=pairedVectors(T,subjects,methods(m),conditions);
    [as,bs]=swir.analysis_auc_bootstrap(pre(:,1),post(:,1),O);
    [ap,bp]=swir.analysis_auc_bootstrap(pre(:,2),post(:,2),O);
    sc=prctile(bs,[2.5 97.5]);pc=prctile(bp,[2.5 97.5]);gc=prctile(bs-bp,[2.5 97.5]);
    y=nan(24,1);
    for j=1:24,q=uniqueScore(N,subjects(j),methods(m),conditions(1));y(j)=number(q.DeltaE_CIE76);end
    w=p15_math('welch',y(dark),y(light),O);
    ss=struct('Method',methods(m),'Label',labels(m),'N',24, ...
        'SWIRAUC',as,'SWIRAUCLo',sc(1),'SWIRAUCHi',sc(2), ...
        'PhotoAUC',ap,'PhotoAUCLo',pc(1),'PhotoAUCHi',pc(2), ...
        'AUCGain',as-ap,'AUCGainLo',gc(1),'AUCGainHi',gc(2), ...
        'GroupDifference',w.MeanDifference_AminusB,'GroupDifferenceLo',w.CIL,'GroupDifferenceHi',w.CIU, ...
        'NDarker',nnz(dark),'NLighter',nnz(light));
    srows{end+1,1}=ss; %#ok<AGROW>
    for c=1:2
        if c==1,auc=as;ci=sc;else,auc=ap;ci=pc;end
        rr=struct('Method',methods(m),'ConditionName',conditions(c),'Metric',"DeltaE_CIE76", ...
            'Group',"All",'N',24,'AUC',auc,'AUCCIL',ci(1),'AUCCIU',ci(2), ...
            'BootstrapAUCIntervalDegenerate',ci(1)==ci(2), ...
            'ScoreDirection',"higher is post; never flipped", ...
            'CIMethod',"participant-pair percentile bootstrap", ...
            'MeasurementSet',"matched_pre_five_min_support",'SourceRunID',string(Run.ID));
        rrows{end+1,1}=rr; %#ok<AGROW>
        threshold=[Inf;flipud(unique([pre(:,c);post(:,c)]));-Inf];
        tpr=mean(post(:,c)'>=threshold,2);fpr=mean(pre(:,c)'>=threshold,2);n=numel(threshold);
        cc=table(repmat(methods(m),n,1),repmat(conditions(c),n,1),threshold,fpr,tpr,(1:n)', ...
            repmat(string(Run.ID),n,1), ...
            'VariableNames',{'Method','ConditionName','Threshold','FPR','Sensitivity','PointOrder','SourceRunID'});
        crows{end+1,1}=cc; %#ok<AGROW>
    end
    dd=struct('Method',methods(m),'ConditionA',conditions(1),'ConditionB',conditions(2), ...
        'N',24,'AUCA',as,'AUCB',ap,'AUCDifference',as-ap,'CIL',gc(1),'CIU',gc(2), ...
        'CIMethod',"same participant draws for both modalities; participant-pair percentile bootstrap", ...
        'BootstrapIntervalDegenerate',gc(1)==gc(2),'SourceRunID',string(Run.ID));
    drows{end+1,1}=dd; %#ok<AGROW>
    gg=struct2table(w);gg.Method=methods(m);gg.ConditionName=conditions(1);gg.Metric="DeltaE_CIE76";
    gg.GroupA="Darker (ITA<10)";gg.GroupB="Lighter (ITA>=10)";
    gg.IntervalForManuscript="Welch 95% CI";gg.SourceRunID=string(Run.ID);grows{end+1,1}=gg; %#ok<AGROW>
end
S=struct2table(vertcat(srows{:}));R=struct2table(vertcat(rrows{:}));C=vertcat(crows{:});
D=struct2table(vertcat(drows{:}));G=vertcat(grows{:});
end

function [pre,post]=pairedVectors(T,subjects,method,conditions)
pre=nan(24,2);post=pre;
for s=1:24
    for c=1:2
        a=uniqueScore(T,subjects(s),method,conditions(c),'pre');
        b=uniqueScore(T,subjects(s),method,conditions(c),'five_min');
        assert(string(a.MaskFingerprint)==string(b.MaskFingerprint) ...
            &&string(a.SupportHash)==string(b.SupportHash) ...
            &&string(a.SupportPolicy)=="reader01_common_coverage_v27" ...
            &&string(b.SupportPolicy)=="reader01_common_coverage_v27", ...
            'samrerun:PairedScores','Pre/post ROC must retain identical model geometry and reviewed support.');
        pre(s,c)=number(a.DeltaE_CIE76);post(s,c)=number(b.DeltaE_CIE76);
    end
end
assert(all(isfinite([pre(:);post(:)])),'samrerun:PairedFinite','All 24 complete pre/post pairs are required.');
end

function S=rocStatisticsParity(X,subjects,conditions,O)
[pre,post]=pairedVectors(X.Tables.prepost_measurements,subjects,'reader01',conditions);
rows={};auc=nan(2,1);boot=cell(2,1);
for c=1:2
    [auc(c),boot{c}]=swir.analysis_auc_bootstrap(pre(:,c),post(:,c),O);ci=prctile(boot{c},[2.5 97.5]);
    T=X.Tables.roc_summary;
    t=T(string(T.ReaderID)=="reader01"&string(T.ConditionName)==conditions(c) ...
        &string(T.Metric)=="DeltaE_CIE76"&string(T.Group)=="All",:);
    assert(height(t)==1&&number(t.NSubjects)==24,'samrerun:ROCReference','Missing complete locked Reader 1 ROC.');
    actual=[auc(c) ci];names=["AUC","AUCCIL","AUCCIU"];
    for j=1:3
        rows{end+1,1}=checkStatistic("ROC_"+conditions(c),names(j),actual(j),number(t.(names(j)))); %#ok<AGROW>
    end
end
ci=prctile(boot{1}-boot{2},[2.5 97.5]);T=X.Tables.roc_differences;
t=T(string(T.ReaderID)=="reader01"&string(T.Group)=="All" ...
    &string(T.ConditionA)==conditions(1)&string(T.ConditionB)==conditions(2) ...
    &string(T.MetricA)=="DeltaE_CIE76"&string(T.MetricB)=="DeltaE_CIE76",:);
assert(height(t)==1&&number(t.NSubjects)==24,'samrerun:ROCReference','Missing complete locked paired AUC contrast.');
actual=[auc(1)-auc(2) ci];names=["AUCDifference","CIL","CIU"];
for j=1:3
    rows{end+1,1}=checkStatistic("ROC_SWIR_minus_photo",names(j),actual(j),number(t.(names(j)))); %#ok<AGROW>
end
S=struct2table(vertcat(rows{:}));
end

function z=checkStatistic(analysis,name,actual,expected)
z=struct('Analysis',analysis,'Statistic',name,'Recomputed',actual,'Locked',expected, ...
    'AbsoluteDifference',abs(actual-expected),'PASS',isfinite(actual)&&isfinite(expected) ...
    &&abs(actual-expected)<=1e-10+1e-10*abs(expected));
end

function writeHumanSources(out,subjects,ita,S,P,Run)
rows={};
for r=1:4
    rows{r,1}=table(subjects,ita,repmat(string(sprintf('reader%02d',r)),24,1), ...
        S(:,r),P(:,r),S(:,r)-P(:,r),repmat(string(Run.ID),24,1), ...
        'VariableNames',{'Subject','ITA','ReaderID','SWIRDeltaE','PhotoDeltaE','Gain','SourceRunID'});
end
writetable(vertcat(rows{:}),fullfile(out,'human_gain_reference.csv'));
end

function writeProgress(out,audit,measurements,overlap,parityRows,masks,images,rois)
if ~isempty(measurements),writetable(struct2table(vertcat(measurements{:})),fullfile(out,'model_nominal_measurements.csv'));end
if ~isempty(overlap),writetable(vertcat(overlap{:}),fullfile(out,'model_mask_overlap.csv'));end
if ~isempty(parityRows),writetable(struct2table(vertcat(parityRows{:})),fullfile(audit,'reader01_image_parity.csv'));end
if ~isempty(masks),writetable(struct2table(vertcat(masks{:})),fullfile(audit,'model_mask_sources.csv'));end
if ~isempty(images),writetable(struct2table(vertcat(images{:})),fullfile(audit,'canonical_image_sources.csv'));end
if ~isempty(rois),writetable(vertcat(rois{:}),fullfile(audit,'reader01_roi_sources.csv'));end
end

function writePairedProgress(out,audit,measurements,parityRows,supportRows)
if ~isempty(measurements),writetable(struct2table(vertcat(measurements{:})),fullfile(out,'model_prepost_measurements.csv'));end
if ~isempty(parityRows),writetable(struct2table(vertcat(parityRows{:})),fullfile(audit,'reader01_paired_image_parity.csv'));end
if ~isempty(supportRows),writetable(struct2table(vertcat(supportRows{:})),fullfile(audit,'paired_coverage_sources.csv'));end
end

function T=codeInventory(projectRoot)
Name=["run_sam_rerun_integration_v1";"swir.measure_row";"swir.measure_overlap"; ...
    "r06_measure";"r06s_measure";"bhattacharyyaDistanceGaussian";"p15_math"; ...
    "swir.analysis_auc_bootstrap";"swir.measure_grid";"rgb2lab"];
Path=strings(size(Name));SHA256=Path;
for j=1:numel(Name)
    Path(j)=string(which(char(Name(j))));
    assert(isfile(Path(j)),'samrerun:CodeSource','Cannot fingerprint %s.',char(Name(j)));
    if j>1&&Name(j)~="rgb2lab"
        assert(startsWith(canonical(Path(j)),projectRoot+filesep),'samrerun:CodeCollision', ...
            'Expected the installed project helper for %s.',char(Name(j)));
    end
    SHA256(j)=swir.hash_file(Path(j));
end
T=table(Name,Path,SHA256);
end

function writeReadme(out,Run,O)
text=["# New SAM/MedSAM rerun scoring";"";"Source locked run: `"+string(Run.ID)+"`.";""; ...
    "All 96 supplied mask pairs were scored at five minutes on final encoded/stretched SWIR and the color-corrected registered photograph. The same masks and frozen support are used for both modalities. No masks or images were changed.";""; ...
    "- model_summary.csv: four model rows ready for S11 A-C (gain bootstrap CI, HC3 slope CI, Dice median/IQR)."; ...
    "- model_participant_gain.csv: 96 rows for S11 D; HumanMin/HumanMax are the four-human range for that participant."; ...
    "- model_nominal_measurements.csv: 192 scores with image, mask and support fingerprints."; ...
    "- model_prepost_measurements.csv: 384 scores on identical reviewed pre/five-minute common coverage."; ...
    "- model_table_s2b.csv: model AUCs, paired AUC gains and darker-minus-lighter Welch contrasts."; ...
    "- model_roc_summary.csv / model_roc_curves.csv / model_roc_differences.csv: full model DeltaE ROC outputs."; ...
    "- model_pigmentation_groups.csv: complete darker-minus-lighter final SWIR Welch outputs."; ...
    "- model_mask_overlap.csv: 96 model-versus-current-Reader-1 Dice/IoU rows before support exclusion."; ...
    "- model_paired_statistics.csv / model_ita_statistics.csv / model_descriptive_statistics.csv: full core statistical outputs."; ...
    "- input_masks/: exact frozen copies of the 96 supplied files."; ...
    "- audit/: source hashes, locked common-coverage identities, 48 nominal + 96 paired Reader 1 measurement checks and statistical parity checks.";""; ...
    "Bootstrap seed: "+string(O.Seed)+"; resamples: "+string(O.nBoot)+". The 24 participants, rather than pixels, define the sample size.";""; ...
    "Model p values are unadjusted diagnostic outputs; models are not inserted into the four-human agreement analysis or the existing eight-comparison Holm family.";""; ...
    "The masks do not embed checkpoint/prompt records or inference-image fingerprints. Their exact bytes are pinned, but these missing inference provenance fields must be documented separately.";""; ...
    "The source lock and run state were not modified. These files are a separately identified model-analysis extension, not a replacement lock."];
writeText(fullfile(out,'README.md'),strjoin(text,newline));
end

function writeOutputHashes(out)
files=dir(fullfile(out,'**','*'));files=files(~[files.isdir]);
Path=strings(numel(files),1);SHA256=Path;
for j=1:numel(files)
    full=string(fullfile(files(j).folder,files(j).name));
    Path(j)=replace(extractAfter(full,string(out)+filesep),filesep,'/');SHA256(j)=swir.hash_file(full);
end
writetable(table(Path,SHA256),fullfile(out,'output_file_hashes.csv'));
end

function copyChecked(source,destination)
folder=fileparts(destination);if ~isfolder(folder),mkdir(folder);end
[ok,msg]=copyfile(char(source),char(destination));assert(ok,'samrerun:Copy','%s',msg);
end
function out=inputLabel(method)
out="unencoded SWIR";if endsWith(method,"_encoded"),out="encoded SWIR";end
end
function t=utcnow()
t=string(datetime('now','TimeZone','UTC','Format',"yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"));
end
function p=canonical(p)
p=string(char(java.io.File(char(p)).getCanonicalPath()));
end
function removeTemporary(folder)
if strlength(folder)>0&&isfolder(folder),rmdir(char(folder),'s');end
end
function need(T,fields,label)
assert(all(ismember(fields,string(T.Properties.VariableNames))), ...
    'samrerun:Schema','Unexpected %s columns.',char(label));
end
function x=number(x)
if isnumeric(x)||islogical(x),x=double(x);else,x=str2double(string(x));end
end
function y=truth(x)
if isnumeric(x)||islogical(x),y=logical(x);else,y=ismember(lower(string(x)),["1","true"]);end
end
function writeText(path,body)
fid=fopen(char(path),'w','n','UTF-8');assert(fid>=0,'samrerun:Write','Cannot write %s.',char(path));
cleanup=onCleanup(@()fclose(fid)); %#ok<NASGU>
fwrite(fid,unicode2native(char(body),'UTF-8'),'uint8');
end
