function Q = roi_validate(Q,P,expected)
%ROI_VALIDATE Validate a saved annotation against one current acquisition.
% Does not resize, intersect, repair, select a replacement, or modify masks.
% Empty sensitivity variants are retained with their numerical status. The
% designated nominal pair must contain pixels in both disjoint classes.
    required = {'Subject','ReaderID','SourceKind','ImageSize','SnapshotID', ...
        'RevisionID','NominalVariantID','Variants'};
    assert(isstruct(Q)&&isscalar(Q)&&all(isfield(Q,required)), ...
        'swir:ROIFormat','Q is missing required identity or mask fields.');
    for f={'Subject','ReaderID','SourceKind','SnapshotID','RevisionID','NominalVariantID'}
        Q.(f{1})=string(Q.(f{1}));
        assert(isscalar(Q.(f{1}))&&~ismissing(Q.(f{1})), ...
            'swir:ROIIdentity','ROI identity fields must be nonmissing scalar strings.');
    end
    assert(string(Q.Subject)==string(P.Subject),'swir:ROISubject', ...
        'ROI subject %s does not match image subject %s.',string(Q.Subject),string(P.Subject));
    if nargin>=3 && ~isempty(expected)
        compare('Subject','swir:ROISubject');
        compare('ReaderID','swir:ROIReader');
        compare('SnapshotID','swir:ROISnapshot');
        compare('RevisionID','swir:ROIRevision');
        compare('NominalVariantID','swir:ROINominal');
        compare('SourceKind','swir:ROISourceKind');
    end
    assert(ismember(string(Q.SourceKind),["human","model"]),'swir:ROISourceKind', ...
        'SourceKind must be human or model.');
    assert(strlength(string(Q.ReaderID))>0 && strlength(string(Q.RevisionID))>0 && ...
        strlength(string(Q.SnapshotID))>0,'swir:ROIIdentity','Empty reader, snapshot or revision ID.');
    sz = size(P.Support);
    assert(islogical(P.Support)&&ismatrix(P.Support)&& ...
        isequal(double(Q.ImageSize(:)'),double(sz)), ...
        'swir:ROIGrid','ROI ImageSize differs from the processed acquisition grid.');
    V = Q.Variants;
    assert(isstruct(V)&&~isempty(V)&&all(isfield(V,{'ID','LesionMask','BackgroundMask'})), ...
        'swir:ROIVariants','Q.Variants must contain ID, LesionMask and BackgroundMask.');
    ids = string({V.ID});
    assert(all(strlength(ids)>0)&&numel(unique(ids))==numel(ids), ...
        'swir:ROIDuplicateVariant','Variant IDs must be nonempty and unique.');
    nominal = find(ids==string(Q.NominalVariantID));
    assert(isscalar(nominal),'swir:ROINominal','Exactly one designated nominal variant is required.');
    for k=1:numel(V)
        L=V(k).LesionMask; B=V(k).BackgroundMask;
        assert(islogical(L)&&islogical(B)&&isequal(size(L),sz)&&isequal(size(B),sz), ...
            'swir:ROIGrid','Variant %s masks must be logical arrays on the exact input grid.',ids(k));
        assert(~any(L(:)&B(:)),'swir:ROIOverlap','Variant %s lesion/background overlap.',ids(k));
        assert(~any((L(:)|B(:))&~P.Support(:)), ...
            'swir:ROISupport','Variant %s contains pixels outside current shared support.',ids(k));
        if k==nominal
            assert(any(L(:))&&any(B(:)),'swir:ROIEmptyNominal', ...
                'Nominal lesion and background must each contain at least one pixel.');
        end
    end
    if isfield(Q,'CurrentImageSourceHash') && strlength(string(Q.CurrentImageSourceHash))>0
        assert(string(Q.CurrentImageSourceHash)==string(P.SourceHash), ...
            'swir:ROIImageSource','This canonical mask file was bound to a different source acquisition.');
    end
    if isfield(Q,'AnalysisGridID') && strlength(string(Q.AnalysisGridID))>0 && ...
            isfield(P,'AnalysisGridID') && strlength(string(P.AnalysisGridID))>0
        assert(string(Q.AnalysisGridID)==string(P.AnalysisGridID), ...
            'swir:ROIGridIdentity','ROI and acquisition AnalysisGridID differ.');
    end
    Q.ImageSize=double(sz); Q.Variants=V;
    Q.VariantCount=numel(V);
    Q.HasSeparateReference=any(contains(ids,"__REF_COMBINED"));
    % Enumerate the expected IDs, rather than declaring any 105 arbitrary
    % masks a complete sensitivity grid.
    lesions=["L_ERODE_10","L_ERODE_05","L_ORIGINAL","L_DILATE_05","L_DILATE_10"];
    bg=strings(1,0);
    for gap=[0 10 25]
        for width=[40 60 80 100]
            bg(end+1)=string(sprintf('BUF_G%02d_W%02d',gap,width)); %#ok<AGROW>
        end
    end
    for angle=0:45:315, bg(end+1)=string(sprintf('HALF_%03d',angle)); end %#ok<AGROW>
    bg(end+1)="NO_BUFFER_G00_W80";
    requiredIDs=reshape(lesions(:)+"__"+bg,1,[]);
    Q.SensitivityAvailable=all(ismember(requiredIDs,ids));
    Q.SensitivityMissingIDs=requiredIDs(~ismember(requiredIDs,ids));
    if Q.SensitivityAvailable
        Q.SensitivityStatus="complete_grid";
    elseif numel(V)==1
        Q.SensitivityStatus="nominal_only";
    else
        Q.SensitivityStatus="partial_grid";
    end
    mh=cell(numel(V),1);
    for k=1:numel(V),mh{k}=r06_hash(V(k).ID,V(k).LesionMask,V(k).BackgroundMask);end
    Q.MaskFingerprint=string(r06_hash(strjoin(mh,'|')));

    function compare(field,id)
        if isfield(expected,field)
            value=string(expected.(field));
            if ~ismissing(value)&&strlength(value)>0
                assert(string(Q.(field))==value,id,'ROI %s differs from the manifest.',field);
            end
        end
    end
end
