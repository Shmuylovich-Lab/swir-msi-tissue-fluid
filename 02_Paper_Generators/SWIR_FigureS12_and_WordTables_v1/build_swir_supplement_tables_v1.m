function [Tables, Audit] = build_swir_supplement_tables_v1(Source)
%BUILD_SWIR_SUPPLEMENT_TABLES_V1 Build manuscript S1-S3 from numeric tables.
% [Tables,Audit] = build_swir_supplement_tables_v1(Source)
% Source is a struct of MATLAB tables with these fields:
%   roc_summary, roc_differences, reader_agreement, roi_sensitivity_summary,
%   paired_ablation, ita_regression, pigmentation_groups, model_table_s2b.
% All inputs are numeric analysis exports, never values parsed from Word.
% This function only selects, validates and formats existing results. It does
% not refit models, alter ROIs, regenerate bootstrap samples or change a lock.
%
% Tables contains S1, S2A-C and S3A-D, with fields ID, Title, Headers, Rows,
% Notes, Widths (inches; sum=6.5), and PageBreakBefore. Rows are editable text
% cells for the accompanying DOCX writer. Requires MATLAB R2023b or later.

required = {'roc_summary','roc_differences','reader_agreement', ...
    'roi_sensitivity_summary','paired_ablation','ita_regression', ...
    'pigmentation_groups','model_table_s2b'};
for k=1:numel(required)
    name=required{k};
    assert(isfield(Source,name)&&istable(Source.(name)), ...
        'swir:TableSource','Missing numeric source table: %s.',name);
end
R=Source.roc_summary; D=Source.roc_differences;
G=Source.reader_agreement; V=Source.roi_sensitivity_summary;
A=Source.paired_ablation; I=Source.ita_regression;
P=Source.pigmentation_groups; M=Source.model_table_s2b;
F="Encoded_SWIR_historicalStretch"; PH="iPhone_RGB";
DE="DeltaE_CIE76"; BD="BhattacharyyaRGB"; reader="reader01";
readers=["reader01","reader02","reader03","reader04"];
Tables=repmat(section('', '', {}, {}, {}, [], false),1,8);

%% Table S1. Full known-site ROC comparison, primary reader.
conditions=[PH,"Raw_VISNIR_noStretch","Raw_VISNIR_historicalStretch", ...
    "Encoded_VISNIR_noStretch","Encoded_VISNIR_historicalStretch", ...
    "Raw_SWIR_noStretch","Raw_SWIR_historicalStretch", ...
    "Encoded_SWIR_noStretch",F];
labels={'Photography','VIS/NIR, unencoded','VIS/NIR, unencoded', ...
    'VIS/NIR, encoded','VIS/NIR, encoded','SWIR, unencoded', ...
    'SWIR, unencoded','SWIR, encoded','SWIR, encoded'};
stretch={'—','No','Yes','No','Yes','No','Yes','No','Yes'};
metrics=[DE,BD,"BD_R","BD_G","BD_B"];
rows=cell(9,7);rows(:)={'—'};
for r=1:9
    rows(r,1:2)={labels{r},stretch{r}};
    for m=1:5
        % Individual photographic components are intentionally not shown.
        if r==1 && m>2, continue; end
        q=one(R,matches_column(R,'ReaderID',reader)&matches_column(R,'Group','All')& ...
            matches_column(R,'ConditionName',conditions(r))&matches_column(R,'Metric',metrics(m)), ...
            sprintf('S1 %s / %s',conditions(r),metrics(m)));
        expect_count(q,'NSubjects',24);expect_count(q,'NPre',24);expect_count(q,'NPost',24);
        rows{r,m+2}=estimate_ci(q.AUC,q.AUCCIL,q.AUCCIU,3);
    end
end
Tables(1)=section('S1','Table S1. Full known-site ROC comparison.', ...
    {'Image condition','Display stretch','ΔE','Joint RGB BD','Red BD','Green BD','Blue BD'},rows, ...
    {['Values are area under the ROC curve (AUC) with participant-bootstrap 95% confidence intervals. ' ...
      'Reader 1; n = 24 participants, with pre-injection negatives and five-minute positives measured at the same anatomical site. ' ...
      'Each bootstrap sample retains a participant''s paired time points. Higher scores classify an image as post-injection; scores are not inverted.'], ...
     ['For SWIR, red, green and blue denote the 1200, 1300 and 1600 nm components. ' ...
      'Encoded SWIR components are 850 nm minus the corresponding SWIR band. For VIS/NIR, the unencoded components are 540, 650 and 850 nm; ' ...
      'encoded components are 850 minus 540 nm, 850 minus 650 nm, and unchanged 850 nm. ' ...
      'Display stretch is applied after spectral encoding and normalization when indicated.']}, ...
    [1.20,.70,.92,.92,.92,.92,.92],true);

%% Table S2A. Absolute agreement in contrast among the four human readers.
rows=cell(4,4);k=0;
for c=[PH,F]
    for metric=[DE,BD]
        k=k+1;q=one(G,matches_column(G,'ConditionName',c)&matches_column(G,'Metric',metric),'S2A ICC');
        expect_count(q,'NSubjects',24);expect_count(q,'NReaders',4);
        label='Photography';if c==F,label='Final SWIR';end
        rows(k,:)={label,metric_label(metric),'24', ...
            estimate_ci(q.ICC_A1,q.ICC_A1_CIL,q.ICC_A1_CIU,3)};
    end
end
Tables(2)=section('S2A','Table S2. Sensitivity to ROI definition.', ...
    {'Image condition','Score','Participants','ICC(A,1) [95% CI]'},rows, ...
    {['A. Interreader agreement in five-minute contrast measurements. ICC(A,1) is the two-way, single-measure, absolute-agreement intraclass correlation coefficient. ' ...
      'Confidence intervals use participant-row bootstrap resampling with the four reader measurements retained together. ' ...
      'Final SWIR denotes the encoded, display-stretched composite.']},[1.55,1.5,1.05,2.4],true);

%% Table S2B. Reader 1 and four prompt-guided model configurations.
rows=cell(5,5);
sw=one(R,matches_column(R,'ReaderID',reader)&matches_column(R,'Group','All')&matches_column(R,'ConditionName',F)&matches_column(R,'Metric',DE),'S2B SWIR AUC');
ph=one(R,matches_column(R,'ReaderID',reader)&matches_column(R,'Group','All')&matches_column(R,'ConditionName',PH)&matches_column(R,'Metric',DE),'S2B photo AUC');
dif=one(D,matches_column(D,'ReaderID',reader)&matches_column(D,'Group','All')& ...
    matches_column(D,'ConditionA',F)&matches_column(D,'ConditionB',PH)&matches_column(D,'MetricA',DE)&matches_column(D,'MetricB',DE)& ...
    matches_column(D,'ComparisonType','planned_condition'),'S2B paired AUC difference');
pg=one(P,matches_column(P,'ReaderID',reader)&matches_column(P,'ConditionName',F)&matches_column(P,'Metric',DE)&matches_column(P,'Outcome','condition'),'S2B darker-lighter');
expect_count(sw,'NSubjects',24);expect_count(ph,'NSubjects',24);expect_count(dif,'NSubjects',24);
[est,lo,hi,~,~]=darker_minus_lighter(pg);
rows(1,:)={'Reader 1',estimate_ci(sw.AUC,sw.AUCCIL,sw.AUCCIU,3), ...
    estimate_ci(ph.AUC,ph.AUCCIL,ph.AUCCIU,3), ...
    estimate_ci(dif.AUCDifference,dif.CIL,dif.CIU,3),estimate_ci(est,lo,hi,2)};
methods=["sam_v2_one_click_box_raw","sam_v2_one_click_box_encoded", ...
    "medsam_one_click_box_raw","medsam_one_click_box_encoded"];
modelLabels={'SAM 2.1, unencoded','SAM 2.1, encoded','MedSAM, unencoded','MedSAM, encoded'};
for k=1:4
    q=one(M,matches_column(M,'Method',methods(k)),'S2B model');expect_count(q,'N',24);expect_count(q,'NDarker',12);expect_count(q,'NLighter',12);
    rows(k+1,:)={modelLabels{k},estimate_ci(q.SWIRAUC,q.SWIRAUCLo,q.SWIRAUCHi,3), ...
        estimate_ci(q.PhotoAUC,q.PhotoAUCLo,q.PhotoAUCHi,3), ...
        estimate_ci(q.AUCGain,q.AUCGainLo,q.AUCGainHi,3), ...
        estimate_ci(q.GroupDifference,q.GroupDifferenceLo,q.GroupDifferenceHi,2)};
end
Tables(3)=section('S2B','B. Known-site ROC and exploratory pigmentation-group comparisons.', ...
    {'ROI definition','SWIR AUC','Photography AUC','SWIR − photo AUC gain','Darker − lighter SWIR ΔE'},rows, ...
    {['Each model used a user click inside the wheal to position a bounding box. The encoded/unencoded label identifies the image used for segmentation. ' ...
      'All listed ROI definitions score the final encoded, display-stretched SWIR image and the corresponding photograph. ' ...
      'The AUCs and AUC gains use participant-bootstrap 95% intervals. AUC gains use the same participant draws for both modalities.'], ...
     ['The final column is the five-minute mean SWIR ΔE difference between darker (ITA < 10°) and lighter (ITA ≥ 10°) groups, ' ...
      'with a Welch 95% confidence interval; there are 12 participants per group. These are exploratory group comparisons.']}, ...
    [1.7,1.15,1.15,1.2,1.3],false);

%% Table S2C. Restrict to complete, comparable geometric sensitivity policies.
% The raw roi_policy_ranges table includes incomplete policies. It must not
% supply manuscript extrema: the stated analysis requires all 24 pairs.
rows=cell(4,3);extraRefCount=zeros(4,1);minima=zeros(4,1);maxima=zeros(4,1);
for k=1:4
    base=matches_column(V,'ReaderID',readers(k))&matches_column(V,'Metric',DE)&matches_column(V,'ConditionA',F)&matches_column(V,'ConditionB',PH);
    complete=V.N==24&V.ExpectedN==24&V.MissingN==0&matches_column(V,'Status','complete');
    backgrounds=string(V.BackgroundPolicyID);
    % 12 buffered annuli + 8 half-annuli + the unbuffered annulus = 21.
    geometric=startsWith(backgrounds,"BUF_")|startsWith(backgrounds,"HALF_")|backgrounds=="NO_BUFFER_G00_W80";
    q=V(base&complete&geometric,:);
    assert(height(q)==105,'swir:ROIPolicyCount','%s has %d complete geometric policies; expected 105.',readers(k),height(q));
    assert(numel(unique(string(q.VariantID)))==105,'swir:DuplicatePolicy','Duplicate ROI policy rows.');
    assert(numel(unique(string(q.LesionPolicyID)))==5 && numel(unique(string(q.BackgroundPolicyID)))==21, ...
        'swir:ROIPolicyGrid','Expected five lesion boundaries crossed with 21 background definitions.');
    assert(all(isfinite(q.MeanDifference)),'swir:Nonfinite','Nonfinite complete-policy mean.');
    minima(k)=min(q.MeanDifference);maxima(k)=max(q.MeanDifference);
    rows(k,:)={sprintf('Reader %d',k),'105',[number(minima(k),2),' to ',number(maxima(k),2)]};
    extraRefCount(k)=sum(base&complete&backgrounds=="REF_COMBINED");
end
Tables(4)=section('S2C','C. Geometric and background-sampling sensitivity.', ...
    {'Reader','Complete 24-pair variants','Range of paired mean ΔE gains'},rows, ...
    {['Each reader contributed five wheal boundaries (nominal, and inward/outward offsets of 5% and 10% of the original equivalent radius) ' ...
      'crossed with 21 background choices. Only variants with all 24 participant pairs are included. The range spans cohort mean paired gains ' ...
      '(final SWIR minus photography) across these 105 variants; it is not a confidence interval.'], ...
      sprintf('Reader 1 also had %d complete variants using separately drawn background reference regions; these are separate from the 105 geometric variants.',extraRefCount(1))}, ...
      [1.25,1.75,3.5],true);

%% Table S3A. Primary-reader mean paired differences and pointwise intervals.
contrastIDs=["Encoded_SWIR_vs_photo","Matched_encoded_SWIR_vs_VISNIR", ...
    "Matched_raw_SWIR_vs_VISNIR","Encoding_SWIR_stretched", ...
    "Encoding_SWIR_unstretched","Stretch_encoded_SWIR", ...
    "Encoding_VISNIR_stretched","Stretch_encoded_VISNIR"];
contrastLabels={'Final SWIR − photography','SWIR − VIS/NIR, encoded and stretched', ...
    'SWIR − VIS/NIR, unencoded and stretched','SWIR encoded − unencoded, with stretch', ...
    'SWIR encoded − unencoded, without stretch','SWIR stretched − unstretched, encoded', ...
    'VIS/NIR encoded − unencoded, with stretch','VIS/NIR stretched − unstretched, encoded'};
rows=cell(16,5);idx=0;
for c=1:8
    for metric=[DE,BD]
        idx=idx+1;q=one(A,matches_column(A,'ReaderID',reader)&matches_column(A,'ContrastID',contrastIDs(c))&matches_column(A,'Metric',metric),'S3A contrast');
        expect_count(q,'N',24);digits=2;if metric==BD,digits=3;end
        label=contrastLabels{c};if metric==BD,label='';end
        rows(idx,:)={label,metric_label(metric),number(q.MeanDifference,digits), ...
            interval(q.MeanCIL,q.MeanCIU,digits),interval(q.BootstrapMeanCIL,q.BootstrapMeanCIU,digits)};
    end
end
Tables(5)=section('S3A','Table S3. Sensitivity of statistical conclusions to confidence interval method and paired test.', ...
    {'Contrast','Score','Mean paired difference','Paired t 95% CI','Participant bootstrap 95% CI'},rows, ...
    {['A. Eight planned contrasts for Reader 1 and two metrics. Each contrast is calculated as the first named condition minus the second ' ...
      'within a participant; positive differences indicate higher contrast in the first condition. Final SWIR denotes the encoded, display-stretched composite. ' ...
      'Intervals are pointwise. The paired t and signed-rank P values are Holm-adjusted across the eight planned contrasts separately for each reader, metric, and test (see D).']}, ...
    [2.1,1.0,1.0,1.15,1.25],true);

%% Table S3B. ITA regression interval sensitivity, primary reader.
q=one(I,matches_column(I,'ReaderID',reader)&matches_column(I,'ConditionName',F)&matches_column(I,'Metric',DE),'S3B ITA regression');expect_count(q,'N',24);
rows={'Final SWIR ΔE',signed_number(q.SlopePer10ITA,2), ...
    interval(q.HC3CIL,q.HC3CIU,2),interval(q.BootstrapCIL,q.BootstrapCIU,2), ...
    [number(q.SpearmanRho,2),' (',number(q.SpearmanP,2),')']};
Tables(6)=section('S3B','B. Relation of final SWIR ΔE to ITA.', ...
    {'Outcome','Slope per 10° ITA','HC3 95% CI','Participant bootstrap 95% CI','Spearman ρ (P value)'},rows, ...
    {['Reader 1; n = 24. HC3 denotes type 3 heteroskedasticity-consistent standard errors. ' ...
      'The slope is expressed as ΔE units per 10° increase in ITA. Bootstrap intervals resample participants.']}, ...
    [1.3,1.0,1.3,1.65,1.25],false);

%% Table S3C. Exploratory darker-minus-lighter comparison.
rows=cell(2,4);pgConditions=[F,F+"_minus_iPhone_RGB"];
pgOutcomes=["condition","SWIR_photo_gain"];
pgLabels={'Final SWIR ΔE','SWIR − photography ΔE gain'};
for k=1:2
    q=one(P,matches_column(P,'ReaderID',reader)&matches_column(P,'Metric',DE)&matches_column(P,'ConditionName',pgConditions(k))&matches_column(P,'Outcome',pgOutcomes(k)), ...
        'S3C pigmentation-group difference');
    [est,lo,hi,blo,bhi]=darker_minus_lighter(q);
    rows(k,:)={pgLabels{k},number(est,2),interval(lo,hi,2),interval(blo,bhi,2)};
end
Tables(7)=section('S3C','C. Exploratory darker-minus-lighter differences.', ...
    {'Outcome','Mean difference','Welch 95% CI','Within-group bootstrap 95% CI'},rows, ...
    {['Reader 1; 12 participants in each group. Differences are darker (ITA < 10°) minus lighter (ITA ≥ 10°). ' ...
      'For each outcome, 3,000 bootstrap samples resample participants separately within each pigmentation group.']}, ...
    [2.0,1.0,1.6,1.9],false);

%% Table S3D. Paired tests on opposite sides of the adjusted 0.05 threshold.
planned=ismember(string(A.ReaderID),readers)&ismember(string(A.ContrastID),contrastIDs)&ismember(string(A.Metric),[DE,BD]);
Q=A(planned,:);
assert(height(Q)==64,'swir:AblationCount','Expected 64 reader/metric/contrast rows, found %d.',height(Q));
assert(height(unique(Q(:,{'ReaderID','Metric','ContrastID'})))==64,'swir:DuplicateContrast','Duplicate planned contrast keys.');
assert(all(Q.N==24)&all(Q.HolmFamilySize==8),'swir:AblationFamily','Expected 24 pairs and Holm families of eight.');
assert(all(isfinite(Q.HolmPairedT_P))&&all(isfinite(Q.HolmSignedRank_P)),'swir:Nonfinite','Missing adjusted P values.');
discordant=xor(Q.HolmPairedT_P<0.05,Q.HolmSignedRank_P<0.05);
X=Q(discordant,:);nr=height(X);
% Explicit sort keeps the unstretched SWIR example before the stretched one.
order=zeros(nr,3);
for k=1:nr
    order(k,1)=find(readers==string(X.ReaderID(k)),1);
    cid=string(X.ContrastID(k));order(k,2)=find(contrastIDs==cid,1);
    if cid=="Encoding_SWIR_unstretched",order(k,2)=0;end
    order(k,3)=double(string(X.Metric(k))==BD);
end
[~,ix]=sortrows(order);X=X(ix,:);rows=cell(nr,6);
allEncoding=true;
for k=1:nr
    cid=string(X.ContrastID(k));metric=string(X.Metric(k));digits=2;if metric==BD,digits=3;end
    switch cid
        case "Encoding_SWIR_unstretched",label='SWIR, without stretch';
        case "Encoding_SWIR_stretched",label='SWIR, with stretch';
        case "Encoding_VISNIR_stretched",label='VIS/NIR, with stretch';
        otherwise
            allEncoding=false;label=contrastLabels{find(contrastIDs==cid,1)};
    end
    readerNumber=find(readers==string(X.ReaderID(k)),1);
    rows(k,:)={sprintf('%d',readerNumber),metric_label(metric),label, ...
        signed_number(X.MeanDifference(k),digits),pvalue(X.HolmPairedT_P(k)),pvalue(X.HolmSignedRank_P(k))};
end
comparisonHeader='Condition comparison';
if allEncoding,comparisonHeader='Encoded − unencoded comparison';end
note=sprintf(['The tests agree on whether the Holm-adjusted P value is below 0.05 in %d of 64 comparisons. ' ...
    'The %d rows shown are the exceptions. Each mean difference is computed from 24 participant pairs. ' ...
    'Both tests are two-sided: the paired t test evaluates a zero mean paired difference; the signed-rank test evaluates a symmetric distribution of paired differences centered at zero. ' ...
    'P values are Holm-adjusted within eight planned contrasts separately for each reader, metric and test. ' ...
    'A P value above 0.05 does not establish absence of a change.'],64-nr,nr);
if allEncoding
    note=['Each row compares encoded minus unencoded images with spectral family and display stretch held fixed. ' ...
        'Positive mean differences indicate higher contrast after encoding. ',note];
end
Tables(8)=section('S3D','D. Comparisons sensitive to the choice of paired test.', ...
    {'Reader','Metric',comparisonHeader,'Mean paired difference','Holm-adjusted paired t P','Holm-adjusted signed-rank P'}, ...
    rows,{note},[.65,.8,1.7,.85,1.25,1.25],false);

Audit=struct('SchemaVersion','swir_supplement_tables_v1','NParticipants',24, ...
    'NReaders',4,'NModelConfigurations',4,'PlannedComparisons',64, ...
    'TestsAgreeAtAdjusted005',64-nr,'TestsDisagreeAtAdjusted005',nr, ...
    'S2CCompleteGeometricVariants',repmat(105,4,1),'S2CAdditionalReferenceVariants',extraRefCount, ...
    'S2CMinimumMeanGain',minima,'S2CMaximumMeanGain',maxima, ...
    'SourceFields',{required},'TableIDs',{string({Tables.ID})});
end

function S=section(id,title,headers,rows,notes,widths,pageBreak)
S=struct('ID',id,'Title',title,'Headers',{headers},'Rows',{rows}, ...
    'Notes',{notes},'Widths',widths,'PageBreakBefore',pageBreak);
if ~isempty(widths),assert(abs(sum(widths)-6.5)<1e-10,'swir:TableWidths','Table widths must sum to 6.5 inches.');end
end
function tf=matches_column(T,name,value)
assert(ismember(name,T.Properties.VariableNames),'swir:TableSchema','Missing column %s.',name);
tf=string(T.(name))==string(value);
end
function Q=one(T,mask,where)
Q=T(mask,:);assert(height(Q)==1,'swir:TableSelection','%s: expected exactly one row, found %d.',where,height(Q));
if ismember('Status',Q.Properties.VariableNames),assert(string(Q.Status)=="complete",'swir:Incomplete','%s is incomplete.',where);end
end
function expect_count(Q,field,value)
assert(ismember(field,Q.Properties.VariableNames)&&isnumeric(Q.(field))&&isequal(double(Q.(field)),double(value)), ...
    'swir:TableDenominator','Expected %s = %d.',field,value);
end
function label=metric_label(metric)
label='ΔE';if string(metric)=="BhattacharyyaRGB",label='Joint RGB BD';end
end
function s=number(x,digits)
assert(isnumeric(x)&&isscalar(x)&&isfinite(x),'swir:Nonfinite','Expected one finite numeric estimate.');
s=strrep(sprintf('%.*f',digits,x),'-','−');
end
function s=signed_number(x,digits)
s=number(x,digits);if x>0,s=['+',s];end
end
function s=interval(lo,hi,digits)
assert(lo<=hi,'swir:Interval','Reversed confidence limits.');
s=['[',number(lo,digits),', ',number(hi,digits),']'];
end
function s=estimate_ci(est,lo,hi,digits)
s=[number(est,digits),sprintf('\n'),interval(lo,hi,digits)];
end
function s=pvalue(p)
assert(p>=0&&p<=1,'swir:PValue','P value outside [0,1].');
if p<0.001,s='<0.001';else,s=number(p,3);end
end
function [est,lo,hi,blo,bhi]=darker_minus_lighter(q)
expect_count(q,'N_A',12);expect_count(q,'N_B',12);
direction=string(q.Direction);
if direction=="LPS minus DPS"
    est=-q.MeanDifference_AminusB;lo=-q.CIU;hi=-q.CIL;
    blo=-q.BootstrapMeanCIU;bhi=-q.BootstrapMeanCIL;
elseif direction=="DPS minus LPS"
    est=q.MeanDifference_AminusB;lo=q.CIL;hi=q.CIU;
    blo=q.BootstrapMeanCIL;bhi=q.BootstrapMeanCIU;
else
    error('swir:GroupDirection','Unrecognized stored group difference direction: %s.',direction);
end
end
