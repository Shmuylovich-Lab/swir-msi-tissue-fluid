function [M,Q,cache,reused]=r06_ui_geometry(cache,rec,data,cfg)
%R06_UI_GEOMETRY Bounded session cache for repeated UI geometry/QC requests.
% Store save/finalization still evaluates the actual geometry independently.
% Only fields unused by r06_geom/r06c_geom are removed from the cache key.
    key=rec;
    ignore={'Masks','GeometryQC','Events','RevisionID','ParentRevisionID','SavedUTC'};
    for k=1:numel(ignore)
        if isfield(key,ignore{k}),key=rmfield(key,ignore{k});end
    end
    reused=isstruct(cache)&&isfield(cache,'RecordKey')&& ...
        isequaln(cache.RecordKey,key)&&isequaln(cache.Cfg,cfg)&& ...
        strcmp(cache.DisplayFingerprint,data.DisplayFingerprint)&& ...
        isequal(cache.ImageSize,data.ImageSize)&&isequal(cache.Support,data.Support);
    if reused,M=cache.Masks;Q=cache.QC;return;end
    count=0;if isstruct(cache)&&isfield(cache,'Computations'),count=cache.Computations;end
    [M,Q]=r06c_geom('evaluate',rec,data,cfg);
    cache=struct('RecordKey',key,'Cfg',cfg,'DisplayFingerprint',data.DisplayFingerprint, ...
        'ImageSize',data.ImageSize,'Support',data.Support,'Masks',M,'QC',Q,'Computations',count+1);
end
