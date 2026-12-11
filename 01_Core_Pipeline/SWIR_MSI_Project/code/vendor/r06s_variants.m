function [V,G,RA]=r06s_variants(rec,data,cfg,opt)
%R06S_VARIANTS Cross fixed background plans with pre-exclusion lesion offsets.
% Geometry depends only on saved shapes/support, never on image contrast.
% Legacy area/retention thresholds are retained as audit flags, not gates.
% Lesion offsets are signed Euclidean pixel distances, in units of the
% original in-frame wheal equivalent radius. Every exclusion is reapplied
% AFTER geometry changes. The saved approved buffer is never refitted.
    sz=double(data.ImageSize(:)');
    assert(numel(sz)==2 && all(sz>0) && all(sz==floor(sz)), ...
        'r06s:ImageSize','ImageSize must contain two positive integers.');
    assert(isequal(size(data.Support),sz),'r06s:SupportSize','Support size differs from ImageSize.');
    [M,~]=r06_geom('evaluate',rec,data,cfg);
    E=M.WhealMask;r=sqrt(nnz(E)/pi);
    [illum,other]=regionMasks(rec,sz);
    ordinary=M.ValidMask & ~M.ExclusionMask;
    assert(any(E(:)) && ~strcmp(rec.Wheal.Type,'none') && ~strcmp(rec.Buffer.Type,'none'), ...
        'r06s:Geometry','The frozen case must contain a wheal and an approved buffer.');
    [base,G,RA]=r06c_geom('policies',rec,data,cfg);
    id=string({base.ID});
    keep=(startsWith(id,"BUF_") | startsWith(id,"HALF_")) & ~logical([base.KeepIllumination]);
    if opt.IncludeCombinedReference
        assert(nnz(id=="REF_COMBINED")==1,'r06s:Reference','The primary-reader case must contain the separate background reference.');
        keep=keep | id=="REF_COMBINED";
    end
    base=base(keep);
    assert(numel(base)==20+double(opt.IncludeCombinedReference), ...
        'r06s:Grid','Expected 12 buffered rings, eight half-rings, and the designated reference if applicable.');
    pad=lesionPad(rec,sz,r,opt.LesionOffsets,cfg);
    ep=r06_geom('mask',rec.Wheal,sz,pad);
    iy=pad+(1:sz(1));ix=pad+(1:sz(2));
    outward=bwdist(ep);inward=bwdist(~ep);
    masks=cell(1,numel(opt.LesionOffsets));intended=zeros(size(masks));
    lesionIDs=strings(size(masks));unionLesion=false(sz);
    for j=1:numel(opt.LesionOffsets)
        delta=opt.LesionOffsets(j)*r;
        if delta<0,plan=ep & inward>abs(delta);
        elseif delta>0,plan=ep | outward<=delta;
        else,plan=ep;
        end
        masks{j}=plan(iy,ix);intended(j)=nnz(plan);
        lesionIDs(j)=lesionID(opt.LesionOffsets(j));
        unionLesion=unionLesion | masks{j};
    end
    assert(numel(unique(lesionIDs))==numel(lesionIDs),'r06s:LesionIDs', ...
        'Lesion offsets collide after ID rounding; use distinct whole-percent offsets.');
    fixedForbidden=unionLesion;

    % A broad manual reference is frozen once for the entire comparison.
    % Usually the accepted buffer already excludes the expanded lesions.
    % No per-lesion relocation or favorable-region choice.
    fixedRemoved=zeros(1,numel(base));
    for k=1:numel(base)
        if isReference(base(k))
            before=base(k).BackgroundMask;
            fixedRemoved(k)=nnz(before & fixedForbidden);
            base(k).BackgroundMask=before & ~fixedForbidden;
            base(k).BackgroundPixels=nnz(base(k).BackgroundMask);
        end
    end
    RA=annotateReferenceAudit(RA,base,fixedRemoved);
    plan=outward>0 & outward<=cfg.NominalWidth*r;
    v=emptyBackground();v.ID=string(sprintf('NO_BUFFER_G00_W%02d',round(100*cfg.NominalWidth)));
    v.ParentPolicyID=v.ID;v.Family="no_buffer_ring";v.GapFraction=0;
    v.WidthFraction=cfg.NominalWidth;v.IntendedBackgroundPixels=nnz(plan);
    v.BackgroundMask=plan(iy,ix) & ordinary & ~illum & ~other & ~E;
    v.BackgroundPixels=nnz(v.BackgroundMask);base=appendBase(base,v);

    V=struct([]);
    for j=1:numel(masks)
        for k=1:numel(base)
            b=base(k);L=masks{j} & ordinary & ~illum;
            % Background plans remain fixed at the original approved buffer.
            % If dilation reaches beyond that buffer, only overlapping lesion
            % geometry is subtracted; the ring is not recentered/resized.
            B=b.BackgroundMask & ~masks{j};
            v=variant(lesionIDs(j)+"__"+b.ID,b.Family,L,B, ...
                intended(j),b.IntendedBackgroundPixels,cfg);
            v.Source="revised";v.LesionPolicyID=lesionIDs(j);v.BackgroundPolicyID=b.ID;
            v.LesionOffsetFraction=opt.LesionOffsets(j);
            v.GapFraction=b.GapFraction;v.WidthFraction=b.WidthFraction;v.AngleDeg=b.AngleDeg;
            v.KeepIllumination=logical(b.KeepIllumination);
            v.ReferenceRegionID=string(b.ReferenceRegionID);v.ParentPolicyID=string(b.ParentPolicyID);
            v.BackgroundOverlapRemovedPixels=nnz(b.BackgroundMask & masks{j});
            if k<=numel(fixedRemoved),v.FixedReferenceRemovedPixels=fixedRemoved(k);end
            V=appendVariant(V,v);
        end
    end

    assert(numel(unique(string({V.ID})))==numel(V),'r06s:VariantIDs','Duplicate analysis variant IDs.');
    for j=1:numel(V)
        assert(~any(V(j).LesionMask(:)&V(j).BackgroundMask(:)), ...
            'r06s:ClassOverlap','A lesion/background analysis pair overlaps.');
        V(j).CoverageAcknowledged=logical(fieldOr(rec,'CoverageAcknowledged',false));
        V(j).ReferenceCoverageAcknowledged=false;
        if isfield(rec,'BackgroundTools')
            V(j).ReferenceCoverageAcknowledged=logical(fieldOr(rec.BackgroundTools,'CoverageAcknowledged',false));
        end
        V(j).ExtentTruncatedAcknowledged=logical(fieldOr(rec,'ExtentTruncated',false));
    end
    G.NominalBackgroundID=string(sprintf('BUF_G%02d_W%02d', ...
        round(100*cfg.NominalExtraGap),round(100*cfg.NominalWidth)));
    G.OriginalLesionPolicyID="L_ORIGINAL";G.Radius=r;
    G.LesionPolicyIDs=lesionIDs;G.BackgroundPolicyIDs=string({base.ID});
    G.LesionOffsets=opt.LesionOffsets;G.LesionMorphologyPadPixels=pad;
    G.LesionUnionMask=unionLesion;G.FixedReferenceForbiddenMask=fixedForbidden;
    G.ReferenceAvailable=any(string({base.ID})=="REF_COMBINED");
    G.ReferenceFixedAcrossLesionVariants=true;
    G.ReferenceFixedRemovalPixels=sum(fixedRemoved);
    G.PrimaryReferenceFixedRemovalPixels=0;
    ri=find(string({base.ID})=="REF_COMBINED",1);
    if ~isempty(ri),G.PrimaryReferenceFixedRemovalPixels=fixedRemoved(ri);end
    G.ReferenceFixedRemovalDefinition= ...
        'Each reference is fixed after removing the union of the five shifted and unshifted wheal geometries. Per-policy counts are in ReferenceAudit.';
    G.GeometryNote= ...
        'Pre-exclusion wheal offsets by signed Euclidean distance; radius fixed from original in-frame wheal. Approved buffer and annuli remain fixed. Exclusions reapplied after lesion morphology; other-affected regions exclude background only.';
    G.EligibilityDefinition= ...
        'Acknowledgments and legacy coverage/area thresholds never gate analysis. NumericallyEligible requires two pixels per class for covariance BD; mean-color DeltaE remains computable with one per class.';
    G.CoverageAcknowledged=logical(fieldOr(rec,'CoverageAcknowledged',false));
    G.ReferenceCoverageAcknowledged=false;
    if isfield(rec,'BackgroundTools')
        G.ReferenceCoverageAcknowledged=logical(fieldOr(rec.BackgroundTools,'CoverageAcknowledged',false));
    end
end

function [illum,other]=regionMasks(rec,sz)
    illum=false(sz);other=false(sz);
    if ~isfield(rec,'BackgroundTools'),return;end
    R=rec.BackgroundTools.Regions;
    for j=1:numel(R)
        m=r06_geom('mask',R(j).Shape,sz);
        if strcmp(R(j).Kind,'illumination') && R(j).Exclude,illum=illum|m;
        elseif strcmp(R(j).Kind,'other_affected'),other=other|m;
        end
    end
end
function pad=lesionPad(rec,sz,r,offsets,cfg)
    xy=rec.Wheal.XY;
    if isempty(xy),spill=0;
    else
        assert(all(isfinite(xy(:))),'r06s:Coordinates','Nonfinite wheal coordinates.');
        spill=max([0;.5-xy(:,1);xy(:,1)-sz(2)-.5;.5-xy(:,2);xy(:,2)-sz(1)-.5]);
    end
    distance=max([abs(offsets),cfg.NominalWidth]);
    pad=ceil(spill+distance*r+5);
    assert(prod(sz+2*pad)<=cfg.MaxCanvasPixels,'r06s:Canvas','Lesion sensitivity requires too large a padded canvas.');
end
function id=lesionID(f)
    if f==0,id="L_ORIGINAL";
    elseif f<0,id=string(sprintf('L_ERODE_%02d',round(100*abs(f))));
    else,id=string(sprintf('L_DILATE_%02d',round(100*f)));
    end
end
function v=variant(id,family,L,B,nlInt,nbInt,cfg)
    nl=nnz(L);nb=nnz(B);lret=nl/max(nlInt,1);bret=nb/max(nbInt,1);
    ratio=NaN;if nl>0,ratio=nb/nl;end
    issues={};
    if bret<cfg.MinRetainedFraction,issues{end+1}='insufficient retained background coverage';end
    if nb<cfg.MinBackgroundPixels,issues{end+1}='too few background pixels';end
    if nl<cfg.MinLesionPixels,issues{end+1}='too few lesion pixels';end
    if nb<cfg.MinBackgroundToLesionRatio*nl,issues{end+1}='background/lesion area below minimum';end
    eligible=nl>=2 && nb>=2;
    if nl==0 || nb==0,status="empty lesion or background: metrics unavailable";
    elseif ~eligible,status="mean color available; covariance BD requires two pixels per class";
    else,status="computable";
    end
    v=struct('ID',string(id),'Family',string(family),'LesionMask',logical(L), ...
        'BackgroundMask',logical(B),'LesionPolicyID',"",'BackgroundPolicyID',"", ...
        'LesionOffsetFraction',NaN,'GapFraction',NaN,'WidthFraction',NaN,'AngleDeg',NaN, ...
        'KeepIllumination',false,'LesionPixels',nl,'BackgroundPixels',nb, ...
        'IntendedLesionPixels',nlInt,'IntendedBackgroundPixels',nbInt, ...
        'LesionRetainedFraction',lret,'RetainedFraction',bret, ...
        'BackgroundToLesionRatio',ratio,'LegacyQCpass',isempty(issues), ...
        'LegacyQCStatus',string(strjoin(issues,'; ')),'NumericallyEligible',eligible, ...
        'NumericalStatus',status,'Source',"",'ReferenceRegionID',"",'ParentPolicyID',"", ...
        'BackgroundOverlapRemovedPixels',0,'FixedReferenceRemovedPixels',0, ...
        'CoverageAcknowledged',false,'ReferenceCoverageAcknowledged',false, ...
        'ExtentTruncatedAcknowledged',false);
end
function tf=isReference(b)
    tf=startsWith(string(b.Family),'independent_reference');
end
function A=annotateReferenceAudit(A,base,removed)
    if isempty(A),return;end
    n=height(A);A.FixedReferenceRemovedPixels=zeros(n,1);
    A.FixedReferenceRemovedByRevisedLesionUnion=zeros(n,1);
    A.FixedReferenceRemainingPixels=nan(n,1);
    A.FixedAcrossLesionVariants=false(n,1);
    A.AnalysisPolicySelected=false(n,1);
    A.AnalysisEligibilityUsesAcknowledgment=false(n,1);
    for j=1:n
        k=find(string({base.ID})==string(A.VariantID(j)),1);
        if isempty(k),continue;end
        A.FixedAcrossLesionVariants(j)=true;A.AnalysisPolicySelected(j)=true;
        A.FixedReferenceRemovedPixels(j)=removed(k);
        A.FixedReferenceRemovedByRevisedLesionUnion(j)=removed(k);
        A.FixedReferenceRemainingPixels(j)=nnz(base(k).BackgroundMask);
    end
end
function out=appendVariant(out,v)
    if isempty(out),out=v;else,out(end+1)=v;end
end
function b=emptyBackground()
    b=struct('ID',"",'Family',"",'LesionMask',false(0),'BackgroundMask',false(0), ...
        'Valid',false,'Status',"",'GapFraction',NaN,'WidthFraction',NaN,'AngleDeg',NaN, ...
        'LesionPixels',0,'BackgroundPixels',0,'IntendedBackgroundPixels',0, ...
        'RetainedFraction',NaN,'LostToCrop',0,'LostWithinFrame',0, ...
        'CentroidOffsetOverRadius',NaN,'ParentPolicyID',"",'BaseFamily',"", ...
        'ReferenceRegionID',"",'ReferenceAreaDefinition',"",'KeepIllumination',false, ...
        'IsIlluminationSensitivity',false,'LightingLossLesionPixels',0, ...
        'LightingLossBackgroundPixels',0,'OtherAffectedLossBackgroundPixels',0);
end
function out=appendBase(out,b)
    if isempty(out),out=b;
    else
        % Legacy base helpers may carry extra fields in a later GUI release.
        % New no-buffer plans need only this helper's consumed metadata.
        fields=fieldnames(out);
        for j=1:numel(fields),if ~isfield(b,fields{j}),b.(fields{j})=[];end,end
        fields=fieldnames(b);
        for j=1:numel(fields),if ~isfield(out,fields{j}),[out.(fields{j})]=deal([]);end,end
        b=orderfields(b,out);out(end+1)=b;
    end
end
function value=fieldOr(s,n,d)
    value=d;if isfield(s,n),value=s.(n);end
end
