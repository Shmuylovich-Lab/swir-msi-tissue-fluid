function Run=run_03_measure(projectRoot,runID)
%RUN_03_MEASURE Frozen-ROI measurements from saved numeric RGB/Lab arrays.
% Run after run_02_import_rois. This step writes working tables only. Missing
% subject/reader/condition cases remain explicit rows, never silent omissions.
projectRoot=startup_swir(projectRoot);Run=swir.read_run(projectRoot,runID);
assert(~isfolder(Run.LockedRoot),'swir:Locked','Create a new run to change locked results.');
conditions=swir.measure_conditions();readers=swir.measure_readers(Run.Config);
roiIndex=swir.read_table(fullfile(Run.ProcessedRoot,'rois_index.csv'));
imageIndex=swir.read_table(fullfile(Run.ProcessedRoot,'images_index.csv'));
nominal={};variants={};paired={};overlaps={};status={};baselineAudits={};supportAudits={};
for s=1:numel(Run.Subjects)
    subject=Run.Subjects(s);
    fprintf('Measuring %s (%d/%d)\n',subject,s,numel(Run.Subjects));
    [post,postMessage]=swir.measure_load(fullfile(Run.ProcessedRoot,'images',subject,'five_min.mat'),'P',subject,'five_min');
    [pre,preMessage]=swir.measure_load(fullfile(Run.ProcessedRoot,'images',subject,'pre.mat'),'P',subject,'pre');
    [post,postMessage]=validateImage(post,postMessage,subject,'five_min');
    [pre,preMessage]=validateImage(pre,preMessage,subject,'pre');
    Q=cell(numel(readers),1);qm=strings(numel(readers),1);
    for r=1:numel(readers)
        roiPath=fullfile(Run.ProcessedRoot,'rois',readers(r),subject+'.mat');
        [Q{r},qm(r)]=swir.measure_load(roiPath,'Q',subject,readers(r));
        if ~isempty(Q{r})
            try
                Q{r}=swir.measure_validate_roi(Run,Q{r},post,roiIndex,roiPath);
            catch ME
                Q{r}=[];qm(r)=string(ME.identifier)+": "+string(ME.message);
            end
        end
    end
    [Pairs,pairMessage,baselineAudit]=swir.measure_pair_masks(Run,subject,pre,post,Q,readers);
    baselineAudits{end+1}=struct2table(baselineAudit); %#ok<AGROW>
    for r=1:numel(readers)
        ar=struct('RunID',string(Run.ID),'Subject',subject,'ReaderID',readers(r), ...
            'Status',"unavailable",'Message',joinErrors(pairMessage,qm(r)), ...
            'ResultFile',"",'ResultSHA256',"",'ReviewID',"",'ReviewHash',"",'SupportPolicy',"", ...
            'OriginalPostLesionPixels',NaN,'OriginalPostBackgroundPixels',NaN, ...
            'PairedPostLesionPixels',NaN,'PairedPostBackgroundPixels',NaN, ...
            'PreLesionPixels',NaN,'PreBackgroundPixels',NaN, ...
            'PostLesionRetainedFraction',NaN,'PostBackgroundRetainedFraction',NaN);
        if ~isempty(Pairs{r})
            Pair=Pairs{r};Pair.RunID=string(Run.ID);Pair.Subject=subject;Pair.ReaderID=readers(r); %#ok<NASGU>
            Pair.PreSourceHash=string(pre.SourceHash);Pair.PostSourceHash=string(post.SourceHash);
            Pair.PreImageNames=string({pre.Images.Name});Pair.PostImageNames=string({post.Images.Name});
            Pair.PreImageFingerprints=string({pre.Images.Fingerprint});Pair.PostImageFingerprints=string({post.Images.Fingerprint});
            folder=fullfile(Run.ProcessedRoot,'paired_masks',readers(r));if ~isfolder(folder),mkdir(folder);end
            pairPath=fullfile(folder,subject+'.mat');save(pairPath,'Pair','-v7.3');
            ar.ResultFile=string(pairPath);ar.ResultSHA256=string(swir.hash_file(pairPath));
            ar.Status="available";ar.Message="";
            for f=["ReviewID","ReviewHash","SupportPolicy","OriginalPostLesionPixels", ...
                    "OriginalPostBackgroundPixels","PairedPostLesionPixels","PairedPostBackgroundPixels", ...
                    "PreLesionPixels","PreBackgroundPixels","PostLesionRetainedFraction","PostBackgroundRetainedFraction"]
                ar.(f)=Pair.(f);
            end
        end
        supportAudits{end+1}=struct2table(ar); %#ok<AGROW>
    end
    overlaps{end+1}=swir.measure_overlap(Run,subject,readers,Q); %#ok<AGROW>
    for c=1:numel(conditions)
        condition=conditions(c);
        [postCache,postError]=imageCache(post,condition,postMessage);
        [preCache,preError]=imageCache(pre,condition,preMessage);
        for r=1:numel(readers)
            q=Q{r};V=[];nom=[];
            if ~isempty(q)
                V=q.Variants;nom=V(string({V.ID})==string(q.NominalVariantID));
            end
            err=joinErrors(qm(r),postError);
            postSupport=[];if ~isempty(post),postSupport=post.Support;end
            z=swir.measure_row(Run,subject,readers(r),condition,'five_min',post,q,nom,postCache,postSupport,'single_acquisition_support',err);
            nominal{end+1}=z; %#ok<AGROW>
            if isempty(V)
                variants{end+1}=z; %#ok<AGROW>
            else
                for v=1:numel(V)
                    variants{end+1}=swir.measure_row(Run,subject,readers(r),condition,'five_min',post,q,V(v),postCache,postSupport,'single_acquisition_support',err); %#ok<AGROW>
                end
            end
            err=joinErrors(qm(r),postError,preError,pairMessage);pv=nom;qv=nom;ps=[];qs=[];
            policy="pre_five_min_pair_unavailable";
            if ~isempty(Pairs{r})
                pv=Pairs{r}.PreVariant;qv=Pairs{r}.PostVariant;
                ps=Pairs{r}.PreSupport;qs=Pairs{r}.PostSupport;policy=Pairs{r}.SupportPolicy;
            end
            za=swir.measure_row(Run,subject,readers(r),condition,'pre',pre,q,pv,preCache,ps,policy,err);
            zb=swir.measure_row(Run,subject,readers(r),condition,'five_min',post,q,qv,postCache,qs,policy,err);
            if ~isempty(Pairs{r})
                za.ReviewID=Pairs{r}.ReviewID;zb.ReviewID=Pairs{r}.ReviewID;
                za.ReviewHash=Pairs{r}.ReviewHash;zb.ReviewHash=Pairs{r}.ReviewHash;
            end
            paired{end+1}=za;paired{end+1}=zb; %#ok<AGROW>
        end
    end
    for r=1:numel(readers)
        z=struct('RunID',string(Run.ID),'Subject',subject,'ReaderID',readers(r), ...
            'Analysis',"ROI_sensitivity_availability",'Status',"unavailable", ...
            'Message',qm(r),'AvailableVariants',0,'SensitivityStatus',"unavailable");
        if ~isempty(Q{r})
            z.AvailableVariants=numel(Q{r}.Variants);
            if isfield(Q{r},'SensitivityStatus'),z.SensitivityStatus=string(Q{r}.SensitivityStatus);end
            if isfield(Q{r},'SensitivityAvailable')&&Q{r}.SensitivityAvailable
                z.Status="available";z.Message="Frozen or deterministically reconstructed ROI policies imported.";
            else
                z.Status="incomplete";z.Message="Only supplied policies were measured; full sensitivity grid is unavailable.";
            end
        end
        status{end+1}=z; %#ok<AGROW>
    end
end
N=struct2table(vertcat(nominal{:}));V=struct2table(vertcat(variants{:}));
B=struct2table(vertcat(paired{:}));O=vertcat(overlaps{:});S=struct2table(vertcat(status{:}));
writetable(N,fullfile(Run.WorkingRoot,'nominal_measurements.csv'));
writetable(V,fullfile(Run.WorkingRoot,'roi_sensitivity_measurements.csv'));
writetable(B,fullfile(Run.WorkingRoot,'prepost_measurements.csv'));
writetable(O,fullfile(Run.WorkingRoot,'mask_overlap.csv'));
writetable(S,fullfile(Run.WorkingRoot,'measurement_status.csv'));
writetable(vertcat(baselineAudits{:}),fullfile(Run.WorkingRoot,'baseline_alignment_audit.csv'));
writetable(vertcat(supportAudits{:}),fullfile(Run.WorkingRoot,'paired_support_audit.csv'));
issues=[addSet(N(N.Status~="measured",:),"nominal"); ...
    addSet(B(B.Status~="measured",:),"prepost"); ...
    addSet(V(V.Status~="measured",:),"ROI_sensitivity")];
writetable(issues,fullfile(Run.WorkingRoot,'measurement_issues.csv'));
files=["nominal_measurements.csv","roi_sensitivity_measurements.csv","prepost_measurements.csv", ...
    "mask_overlap.csv","measurement_status.csv","baseline_alignment_audit.csv", ...
    "paired_support_audit.csv","measurement_issues.csv"];
F=struct('Name',{},'SHA256',{});
for j=1:numel(files),F(j)=struct('Name',files(j),'SHA256',swir.hash_file(fullfile(Run.WorkingRoot,files(j))));end
manifest=struct('RunID',Run.ID,'CodeHash',Run.CodeHash,'ConfigHash',Run.ConfigHash, ...
    'ImagesIndexSHA256',swir.hash_file(fullfile(Run.ProcessedRoot,'images_index.csv')), ...
    'ROIsIndexSHA256',swir.hash_file(fullfile(Run.ProcessedRoot,'rois_index.csv')),'Files',F);
swir.write_json(fullfile(Run.WorkingRoot,'measurement_manifest.json'),manifest);
human=ismember(S.ReaderID,string(Run.Config.Readers));
complete=all(N.Status=="measured")&&all(B.Status=="measured")&&all(S.Status(human)=="available");
Run.Stages.Measurements="incomplete";
if complete,Run.Stages.Measurements="complete";end
Run.Status="measurements_"+Run.Stages.Measurements;
swir.save_run(Run);
fprintf('Measurements saved: %d nominal, %d paired-time, %d ROI-policy rows. Status: %s\n',height(N),height(B),height(V),Run.Stages.Measurements);
    function [P,message]=validateImage(P,message,subject,timepoint)
        if isempty(P),return;end
        try
            P=swir.measure_validate_acquisition(Run,P,imageIndex,fullfile(Run.ProcessedRoot,'images',subject,string(timepoint)+".mat"));
        catch ME
            P=[];message=string(ME.identifier)+": "+string(ME.message);
        end
    end
end
function [cache,message]=imageCache(P,condition,message)
cache=[];
if ~isempty(P)
    try
        k=find(string({P.Images.Name})==condition);
        assert(numel(k)==1,'swir:Condition','Expected exactly one %s image.',condition);
        rgb=P.Images(k).RGB;
        assert(isequal([size(rgb,1),size(rgb,2)],size(P.Support)),'swir:ImageSize','Image/support grids differ.');
        cache=r06_measure(rgb);
    catch ME
        message=string(ME.identifier)+": "+string(ME.message);
    end
end
end
function out=joinErrors(varargin)
x=string(varargin);x=x(strlength(x)>0);out=strjoin(unique(x,'stable')," | ");
end
function T=addSet(T,name)
T.MeasurementSet=repmat(string(name),height(T),1);
end
