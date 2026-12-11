function p=r06c_phase(rec)
%R06C_PHASE Read-only classification; missing fields mean legacy, not no artifacts.
    p=struct('RegionAnnotationVersion',"legacy_no_region_review", ...
        'RegionReviewComplete',false,'IlluminationMarks',0, ...
        'IlluminationExclusions',0,'ReferenceRegions',0,'OtherAffectedRegions',0);
    if ~isfield(rec,'BackgroundTools'),return;end
    t=rec.BackgroundTools;p.RegionAnnotationVersion=string(t.Version);
    p.RegionReviewComplete=logical(t.Reviewed);
    if isempty(t.Regions),return;end
    p.IlluminationMarks=sum(strcmp({t.Regions.Kind},'illumination'));
    p.IlluminationExclusions=sum(strcmp({t.Regions.Kind},'illumination') & [t.Regions.Exclude]);
    p.ReferenceRegions=sum(strcmp({t.Regions.Kind},'reference'));
    p.OtherAffectedRegions=sum(strcmp({t.Regions.Kind},'other_affected'));
end
