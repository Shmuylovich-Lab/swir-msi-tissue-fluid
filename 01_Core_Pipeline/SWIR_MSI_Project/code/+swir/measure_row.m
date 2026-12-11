function z = measure_row(Run,subject,reader,condition,timepoint,P,Q,V,cache,support,policy,message)
%MEASURE_ROW Measure numeric arrays, without a new stretch or ROI normalization.
% Every row retains the image, ROI, support and mask provenance. Mean Lab is
% averaged AFTER rgb2lab; DeltaE is the norm of the difference of these means.
% r06s_measure uses the same corrected Gaussian fit as r06_measure and records
% empty/one-pixel cases without dropping valid mean-colour results.
if nargin<12, message=""; end
z=struct('RunID',string(Run.ID),'Subject',string(subject), ...
    'ReaderID',string(reader),'SourceKind',"human",'SnapshotID',"", ...
    'RevisionID',"",'VariantID',string(Run.Config.NominalVariantID), ...
    'Timepoint',string(timepoint),'ConditionName',string(condition), ...
    'AcquisitionID',"",'ImageFingerprint',"",'SourceHash',"", ...
    'ROISourceHash',"",'MaskFingerprint',"",'SupportHash',"", ...
    'SupportPolicy',string(policy),'AnalysisGridID',"",'ReviewID',"",'ReviewHash',"", ...
    'OriginalLesionPixels',NaN,'OriginalBackgroundPixels',NaN, ...
    'LesionPixels',NaN,'BackgroundPixels',NaN, ...
    'ExcludedLesionPixels',NaN,'ExcludedBackgroundPixels',NaN, ...
    'DeltaE_CIE76',NaN,'BhattacharyyaRGB',NaN,'BD_R',NaN,'BD_G',NaN,'BD_B',NaN, ...
    'LesionMeanL',NaN,'LesionMeanA',NaN,'LesionMeanB',NaN, ...
    'BackgroundMeanL',NaN,'BackgroundMeanA',NaN,'BackgroundMeanB',NaN, ...
    'DeltaL',NaN,'DeltaA',NaN,'DeltaB',NaN, ...
    'BestSingleChannelBD',NaN,'RGBMinusBestBD',NaN, ...
    'BD_MeanTerm',NaN,'BD_CovarianceTerm',NaN,'BD_RegularizationVariance',NaN, ...
    'RGB_BD_GainOverBestSingle',NaN,'MeanColorComputable',false, ...
    'BDComputable',false,'MeanColorStatus',"unavailable",'BDStatus',"unavailable", ...
    'LesionPolicyID',"",'BackgroundPolicyID',"",'LesionOffsetFraction',NaN, ...
    'GapFraction',NaN,'WidthFraction',NaN,'AngleDeg',NaN, ...
    'SensitivityStatus',"unavailable",'Status',"unavailable",'Message',string(message));
if isfield(Run.Config,'ModelReaders') && ismember(string(reader),string(Run.Config.ModelReaders))
    z.SourceKind="model";
end
if ~isempty(Q)
    for f=["SourceKind","SnapshotID","RevisionID","SensitivityStatus"]
        if isfield(Q,f), z.(f)=string(Q.(f)); end
    end
    if isfield(Q,'SourceHash'),z.ROISourceHash=string(Q.SourceHash);end
    if isfield(Q,'NominalVariantID'),z.VariantID=string(Q.NominalVariantID);end
end
if ~isempty(P)
    z.AcquisitionID=string(P.AcquisitionID);z.SourceHash=string(P.SourceHash);
    if isfield(P,'AnalysisGridID'),z.AnalysisGridID=string(P.AnalysisGridID);end
    k=find(string({P.Images.Name})==condition);
    if numel(k)==1,z.ImageFingerprint=string(P.Images(k).Fingerprint);end
end
if ~isempty(V)
    z.VariantID=string(V.ID);
    for f=["LesionPolicyID","BackgroundPolicyID"]
        if isfield(V,f),z.(f)=string(V.(f));end
    end
    for f=["LesionOffsetFraction","GapFraction","WidthFraction","AngleDeg"]
        if isfield(V,f),z.(f)=double(V.(f));end
    end
end
if strlength(string(message))>0 || isempty(cache) || isempty(V),return;end
try
    L=V.LesionMask;B=V.BackgroundMask;
    assert(islogical(L)&&islogical(B)&&islogical(support) && ...
        isequal(size(L),size(B),size(support),cache.ImageSize), ...
        'swir:MaskSize','Masks/support must be logical on the numeric image grid.');
    assert(~any(L(:)&B(:)),'swir:MaskOverlap','Lesion and background overlap.');
    z.OriginalLesionPixels=nnz(L);z.OriginalBackgroundPixels=nnz(B);
    L=L&support;B=B&support;
    z.LesionPixels=nnz(L);z.BackgroundPixels=nnz(B);
    z.ExcludedLesionPixels=z.OriginalLesionPixels-z.LesionPixels;
    z.ExcludedBackgroundPixels=z.OriginalBackgroundPixels-z.BackgroundPixels;
    z.MaskFingerprint=swir.hash_array(cat(3,L,B));
    z.SupportHash=swir.hash_array(support);
    m=r06s_measure(cache,L,B);
    for f=string(m.Properties.VariableNames)
        z.(f)=m.(f)(1);
    end
    if nnz(L)>0 && nnz(B)>0
        lm=mean(cache.Lab(L(:),:),1);bm=mean(cache.Lab(B(:),:),1);
        z.LesionMeanL=lm(1);z.LesionMeanA=lm(2);z.LesionMeanB=lm(3);
        z.BackgroundMeanL=bm(1);z.BackgroundMeanA=bm(2);z.BackgroundMeanB=bm(3);
    end
    if z.MeanColorComputable && z.BDComputable
        z.Status="measured";z.Message="";
    elseif z.MeanColorComputable
        z.Status="partial";z.Message=z.BDStatus;
    else
        z.Message=z.MeanColorStatus;
    end
catch ME
    z.Status="unavailable";z.Message=string(ME.identifier)+": "+string(ME.message);
end
end
