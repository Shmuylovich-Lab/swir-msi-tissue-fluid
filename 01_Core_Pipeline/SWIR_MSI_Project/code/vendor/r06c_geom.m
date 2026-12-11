function varargout=r06c_geom(action,rec,data,cfg)
%R06C_GEOM Additive region geometry. No image intensities are used.
% Original records (without BackgroundTools) evaluate EXACTLY as before.
% illumination: explicitly mark-only or exclude (same pixels in all modalities).
% reference: requested background inclusion, automatically minus target buffer,
%            other-affected envelopes, and common exclusions/support.
% other_affected: drawn buffered envelope; background exclusion ONLY.
% Manual references are never substitutes for a failed automatic annulus.
    assert(ismember(action,{'evaluate','policies'}),'r06c:Action','Unknown geometry action.');
    if ~isfield(rec,'BackgroundTools')
        if strcmp(action,'evaluate')
            [M,Q]=r06_geom('evaluate',rec,data,cfg);varargout={M,Q,table()};
        else
            [V,G]=r06_geom('policies',rec,data,cfg);
            V=decorateLegacy(V);varargout={V,G,table()};
        end
        return
    end
    t=rec.BackgroundTools;
    assert(strcmp(t.Version,'ROI06c_regions_v1'),'r06c:Schema','Unknown region schema.');
    R=t.Regions;sz=data.ImageSize;
    [M0,Q]=r06_geom('evaluate',rec,data,cfg);
    validateRegions(R,sz,cfg);
    illum=false(sz);marked=false(sz);other=false(sz);requested=false(sz);
    for j=1:numel(R)
        m=r06_geom('mask',R(j).Shape,sz);
        switch R(j).Kind
            case 'illumination'
                marked=marked|m;if R(j).Exclude,illum=illum|m;end
            case 'reference',requested=requested|m;
            case 'other_affected',other=other|m;
        end
    end
    M=M0;
    M.ValidMask=M0.ValidMask & ~illum;
    M.LesionMask=M0.LesionMask & ~illum;
    M.NominalBackgroundMask=M0.NominalBackgroundMask & ~illum & ~other;
    M.IlluminationMarkedMask=marked;M.IlluminationExcludedMask=illum;
    M.OtherAffectedMask=other;M.ReferenceRequestedMask=requested;
    M.ReferenceBackgroundMask=false(sz);
    M.LesionMaskKeepingIllumination=M0.LesionMask;
    M.NominalBackgroundKeepingIllumination=M0.NominalBackgroundMask & ~other;

    ready=~strcmp(rec.Wheal.Type,'none') && ~strcmp(rec.Buffer.Type,'none') && any(M0.WhealMask(:));
    if ready
        planCfg=cfg;
        if strcmp(action,'evaluate')
            planCfg.GapFractions=cfg.NominalExtraGap;planCfg.WidthFractions=cfg.NominalWidth;planCfg.HalfCentersDeg=[];
        end
        [legacyV,G]=r06_geom('policies',rec,data,planCfg);
        nom=nominalID(cfg);ni=find([legacyV.ID]==nom,1);
        assert(~isempty(ni),'r06c:Nominal','Nominal ring must be in the configured ring grid.');
        np=legacyV(ni).IntendedBackgroundPixels;
        Q.NominalRetainedFraction=nnz(M.NominalBackgroundMask)/max(np,1);
    else
        legacyV=struct([]);G=struct();
    end
    Q.MeasuredLesionPixels=nnz(M.LesionMask);
    Q.NominalBackgroundPixels=nnz(M.NominalBackgroundMask);
    Q.LesionRetainedFraction=nnz(M.LesionMask)/max(nnz(M0.WhealMask),1);
    Q.IlluminationMarkedPixels=nnz(marked);Q.IlluminationExcludedPixels=nnz(illum);
    Q.LesionPixelsRemovedByIllumination=nnz(M0.LesionMask & illum);
    Q.BackgroundPixelsRemovedByIllumination=nnz(M0.NominalBackgroundMask & illum & ~other);
    Q.BackgroundPixelsRemovedByOtherAffected=nnz(M0.NominalBackgroundMask & other);
    Q.RegionAnnotationVersion=string(t.Version);Q.RegionReviewComplete=logical(t.Reviewed);
    Q.ReferenceBackgroundPixels=0;Q.ReferenceRetainedFraction=NaN;Q.ReferenceValid=false;
    Q.ReferenceStatus="not annotated";
    if nnz(M.LesionMask)<cfg.MinLesionPixels
        Q.Errors{end+1}='Too few lesion pixels after designated illumination exclusions';
    end
    if ready && ~adequate(nnz(M.LesionMask),nnz(M.NominalBackgroundMask),Q.NominalRetainedFraction,cfg)
        Q.Warnings{end+1}='Automatic background coverage is limited after region exclusions; no reference fallback is made';
        if ~rec.CoverageAcknowledged,Q.Errors{end+1}='Acknowledge limited background coverage';end
    end
    if any(other(:)&M0.WhealMask(:))
        Q.Warnings{end+1}='Other-affected envelope overlaps target wheal. Target pixels are NOT silently removed';
    end
    if ~t.Reviewed,Q.Errors{end+1}='Review illumination / other affected / reference regions (including none)';end

    % References can be broad inclusion polygons. The intended background is
    % the requested region MINUS known affected/buffer footprints, on a padded
    % canvas. Those intentional holes do not count as failed retained coverage.
    % Off-image/support/blood/object/illumination losses DO count. All are logged.
    [refPlans,refRaw,refIDs,refUIDs,pad]=referencePlans(rec,data,cfg);
    V=struct([]);auditParts={};
    if ready
        for j=1:numel(legacyV)
            v=makeAutomatic(legacyV(j),M0,illum,other,false,cfg);
            V=append(V,v);
        end
    end
    refCount=numel(refPlans);
    for j=1:refCount
        [v,a]=makeReference(refPlans{j},refRaw{j},pad,refIDs(j),refUIDs(j), ...
            M0,illum,other,false,cfg,Q.EquivalentRadiusPixels);
        if refIDs(j)=="REF_COMBINED"
            M.ReferenceBackgroundMask=v.BackgroundMask;
            Q.ReferenceBackgroundPixels=v.BackgroundPixels;
            Q.ReferenceRetainedFraction=v.RetainedFraction;
            Q.ReferenceValid=v.Valid;Q.ReferenceStatus=v.Status;
            if ~v.Valid
                Q.Warnings{end+1}='Independent reference has limited usable coverage/area; it will be unavailable under this policy';
                if ~t.CoverageAcknowledged,Q.Errors{end+1}='Acknowledge limited independent-reference coverage';end
            end
        end
        if ready,V=append(V,v);end
        auditParts{end+1}=a; %#ok<AGROW>
    end
    % Predefined keep-light sensitivity: only dedicated illumination exclusions
    % are restored. Historical acquisition-invalid/object/blood labels are NOT
    % reinterpreted or restored. Other-affected envelopes remain excluded.
    if any(illum(:)) && ready
        for j=1:numel(legacyV)
            v=makeAutomatic(legacyV(j),M0,illum,other,true,cfg);V=append(V,v);
        end
        for j=1:refCount
            [v,a]=makeReference(refPlans{j},refRaw{j},pad,refIDs(j),refUIDs(j), ...
                M0,illum,other,true,cfg,Q.EquivalentRadiusPixels);
            V=append(V,v);auditParts{end+1}=a; %#ok<AGROW>
        end
    end
    audit=table();if ~isempty(auditParts),audit=vertcat(auditParts{:});end
    Q.Errors=unique(Q.Errors,'stable');Q.Warnings=unique(Q.Warnings,'stable');
    G.RegionVersion=t.Version;G.ReferencePlanDefinition= ...
        'requested inclusion minus target wheal/buffer and other-affected envelopes; then common exclusions/support';
    G.IlluminationDefinition='Only Exclude=true illumination regions are removed. Mark-only does not alter pixels.';
    if strcmp(action,'evaluate'),varargout={M,Q,audit};
    else
        assert(ready,'r06c:Incomplete','Define the target wheal and buffer first.');
        varargout={V,G,audit};
    end
end

function v=makeAutomatic(v0,M0,illum,other,keep,cfg)
    v=v0;lighting=illum;if keep,lighting=false(size(illum));end
    v.LesionMask=M0.LesionMask & ~lighting;
    v.BackgroundMask=v0.BackgroundMask & ~lighting & ~other;
    v.ParentPolicyID=v0.ID;v.BaseFamily=v0.Family;
    v.ReferenceRegionID="";v.ReferenceAreaDefinition="automatic annulus";
    v.KeepIllumination=logical(keep);v.IsIlluminationSensitivity=logical(keep);
    v.LightingLossLesionPixels=nnz(M0.LesionMask & lighting);
    v.LightingLossBackgroundPixels=nnz(v0.BackgroundMask & lighting & ~other);
    v.OtherAffectedLossBackgroundPixels=nnz(v0.BackgroundMask & other);
    if keep,v.ID=v0.ID+"_KEEP_LIGHT";v.Family=v0.Family+"_keep_light";end
    v.LesionPixels=nnz(v.LesionMask);v.BackgroundPixels=nnz(v.BackgroundMask);
    v.RetainedFraction=v.BackgroundPixels/max(v.IntendedBackgroundPixels,1);
    v.LostWithinFrame=v0.LostWithinFrame+nnz(v0.BackgroundMask & (lighting|other));
    [v.Valid,v.Status]=quality(v.LesionPixels,v.BackgroundPixels,v.RetainedFraction,cfg);
    v.CentroidOffsetOverRadius=offset(v.LesionMask,v.BackgroundMask,sqrt(nnz(M0.WhealMask)/pi));
    assert(v.IntendedBackgroundPixels==v.BackgroundPixels+v.LostToCrop+v.LostWithinFrame,'r06c:Counts','Automatic pixel accounting failed.');
end

function [v,A]=makeReference(plan,raw,pad,id,uid,M0,illum,other,keep,cfg,r)
    sz=size(M0.WhealMask);iy=pad+(1:sz(1));ix=pad+(1:sz(2));in=plan(iy,ix);
    lighting=illum;if keep,lighting=false(sz);end
    L=M0.LesionMask & ~lighting;
    beforeLight=in & M0.ValidMask & ~M0.ExclusionMask;
    B=beforeLight & ~lighting;
    assert(~any(B(:)&(M0.WhealMask(:)|M0.BufferMask(:)|other(:))),'r06c:Overlap','Reference enters an affected region/buffer.');
    np=nnz(plan);nb=nnz(B);nl=nnz(L);ret=nb/max(np,1);
    family="independent_reference";outID=id;
    if keep,family="independent_reference_keep_light";outID=id+"_KEEP_LIGHT";end
    [ok,status]=quality(nl,nb,ret,cfg);
    v=struct('ID',outID,'Family',family,'LesionMask',L,'BackgroundMask',B, ...
        'Valid',ok,'Status',status,'GapFraction',NaN,'WidthFraction',NaN,'AngleDeg',NaN, ...
        'LesionPixels',nl,'BackgroundPixels',nb,'IntendedBackgroundPixels',np, ...
        'RetainedFraction',ret,'LostToCrop',np-nnz(in),'LostWithinFrame',nnz(in)-nb, ...
        'CentroidOffsetOverRadius',offset(L,B,r), ...
        'ParentPolicyID',id,'BaseFamily',"independent_reference", ...
        'ReferenceRegionID',uid,'ReferenceAreaDefinition',"drawn area minus affected/buffer regions", ...
        'KeepIllumination',logical(keep),'IsIlluminationSensitivity',logical(keep), ...
        'LightingLossLesionPixels',nnz(M0.LesionMask & lighting), ...
        'LightingLossBackgroundPixels',nnz(beforeLight & lighting), ...
        'OtherAffectedLossBackgroundPixels',NaN);
    % Separately show requested-versus-eligible geometry. No intended crop loss
    % is hidden by first clipping the requested polygon to the image frame.
    A=table(outID,uid,logical(keep),nnz(raw),nnz(raw)-np,np,nnz(in),nb, ...
        np-nnz(in),nnz(in & ~M0.ValidMask),nnz(in & M0.ValidMask & M0.ExclusionMask), ...
        nnz(beforeLight & lighting),ret,ok,status, ...
        'VariableNames',{'VariantID','ReferenceRegionID','KeepIllumination', ...
        'RequestedPixelsPadded','IntentionallyRemovedAffectedBufferPixels', ...
        'IntendedBackgroundPixels','WithinFramePixels','RetainedPixels', ...
        'LostToCrop','LostToInvalidSupport','LostToBloodOrObject','LostToIllumination', ...
        'RetainedFraction','Valid','Status'});
    assert(np==nb+A.LostToCrop+A.LostToInvalidSupport+A.LostToBloodOrObject+A.LostToIllumination, ...
        'r06c:Counts','Independent reference pixel accounting failed.');
end

function [plans,raws,ids,uids,pad]=referencePlans(rec,data,cfg)
    R=rec.BackgroundTools.Regions;ii=find(strcmp({R.Kind},'reference'));
    plans={};raws={};ids=strings(0,1);uids=ids;pad=0;
    if isempty(ii),return;end
    sz=data.ImageSize;xy=[rec.Wheal.XY;rec.Buffer.XY];
    for j=1:numel(R),xy=[xy;R(j).Shape.XY];end %#ok<AGROW>
    spill=max([0;.5-xy(:,1);xy(:,1)-sz(2)-.5;.5-xy(:,2);xy(:,2)-sz(1)-.5]);
    pad=ceil(spill)+3;
    assert(prod(sz+2*pad)<=cfg.MaxCanvasPixels,'r06c:Canvas','Independent reference requires too large a padded canvas.');
    forbidden=r06_geom('mask',rec.Wheal,sz,pad)|r06_geom('mask',rec.Buffer,sz,pad);
    for j=reshape(find(strcmp({R.Kind},'other_affected')),1,[])
        forbidden=forbidden|r06_geom('mask',R(j).Shape,sz,pad);
    end
    total=false(sz+2*pad);
    for j=1:numel(ii)
        e=R(ii(j));raw=r06_geom('mask',e.Shape,sz,pad);total=total|raw;
        raws{end+1}=raw;plans{end+1}=raw&~forbidden; %#ok<AGROW>
        id=char(e.ID);id=id(1:min(12,numel(id)));
        ids(end+1,1)="REF_"+string(id);uids(end+1,1)=string(e.ID); %#ok<AGROW>
    end
    % ALL references are combined by pixel union; no best-region choice or
    % duplicate weighting in overlapping polygons. Larger regions contribute
    % more pixels, which is explicit in the audit.
    raws{end+1}=total;plans{end+1}=total&~forbidden;
    ids(end+1,1)="REF_COMBINED";uids(end+1,1)="union_all_reference_regions";
    assert(numel(unique(ids))==numel(ids),'r06c:IDs','Reference ID prefix collision.');
end

function validateRegions(R,sz,cfg)
    if isempty(R),return;end
    ids={R.ID};assert(numel(unique(ids))==numel(ids),'r06c:IDs','Duplicate region IDs.');
    for j=1:numel(R)
        e=R(j);
        assert(ismember(e.Kind,{'illumination','reference','other_affected'}),'r06c:Kind','Unknown region kind.');
        assert(islogical(e.Exclude)&&isscalar(e.Exclude),'r06c:Decision','Exclude must be one logical value.');
        assert(~isempty(strtrim(e.Reason)),'r06c:Reason','Every new region needs a recorded reason.');
        assert(~strcmp(e.Shape.Type,'none') && size(e.Shape.XY,2)==2 && size(e.Shape.XY,1)>=3, ...
            'r06c:Shape','Empty or malformed region shape.');
        xy=e.Shape.XY;lim=cfg.MaxCoordinateMarginFactor;
        assert(all(isfinite(xy(:)))&&all(xy(:,1)>=-lim*sz(2)&xy(:,1)<=(1+lim)*sz(2)& ...
            xy(:,2)>=-lim*sz(1)&xy(:,2)<=(1+lim)*sz(1)), ...
            'r06c:Coordinates','Region extends implausibly far outside the image.');
        if strcmp(e.Kind,'illumination')
            assert(ismember(e.Subtype,{'bright','shadow','nonuniform'}),'r06c:Subtype','Unknown illumination category.');
        elseif strcmp(e.Kind,'reference')
            assert(~e.Exclude,'r06c:Reference','Reference regions are inclusion regions, not exclusions.');
        else
            assert(e.Exclude,'r06c:OtherAffected','Other affected envelopes must be background exclusions.');
        end
    end
end
function [ok,status]=quality(nl,nb,ret,cfg)
    issues={};
    if ret<cfg.MinRetainedFraction,issues{end+1}='insufficient retained background coverage';end
    if nb<cfg.MinBackgroundPixels,issues{end+1}='too few background pixels';end
    if nb<cfg.MinBackgroundToLesionRatio*nl,issues{end+1}='background/lesion area below minimum';end
    if nl<cfg.MinLesionPixels,issues{end+1}='too few lesion pixels';end
    ok=isempty(issues);status=string(strjoin(issues,'; '));
end
function tf=adequate(nl,nb,ret,cfg),[tf,~]=quality(nl,nb,ret,cfg);end
function o=offset(L,B,r)
    o=NaN;[y,x]=find(B);[ly,lx]=find(L);
    if ~isempty(x)&&~isempty(lx)&&isfinite(r)&&r>0,o=norm([mean(x)-mean(lx),mean(y)-mean(ly)])/r;end
end
function V=append(V,v)
    if isempty(V),V=v;else,v=orderfields(v,V);V(end+1)=v;end
end
function id=nominalID(cfg)
    id=string(sprintf('BUF_G%02d_W%02d',round(100*cfg.NominalExtraGap),round(100*cfg.NominalWidth)));
end
function V=decorateLegacy(V)
    for j=1:numel(V)
        V(j).ParentPolicyID=V(j).ID;V(j).BaseFamily=V(j).Family;
        V(j).ReferenceRegionID="";V(j).ReferenceAreaDefinition="automatic annulus";
        V(j).KeepIllumination=false;V(j).IsIlluminationSensitivity=false;
        V(j).LightingLossLesionPixels=0;V(j).LightingLossBackgroundPixels=0;
        V(j).OtherAffectedLossBackgroundPixels=0;
    end
end
