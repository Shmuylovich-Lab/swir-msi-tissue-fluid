function Q=measure_validate_roi(Run,Q,P,index,path)
%MEASURE_VALIDATE_ROI Reject stale/edited imported artifacts before measuring.
assert(~isempty(P),'swir:ROIImage','Current five-minute acquisition is required to validate an ROI.');
t=index(index.Subject==string(Q.Subject)&index.ReaderID==string(Q.ReaderID),:);
assert(height(t)==1&&string(t.Status)=="completed",'swir:ROIIndex','ROI import index lacks one completed row.');
assert(ismember('ResultSHA256',t.Properties.VariableNames)&&strlength(string(t.ResultSHA256))>0, ...
    'swir:ROIIndexHash','ROI result hash is missing; rerun ROI import.');
assert(string(swir.hash_file(path))==string(t.ResultSHA256),'swir:ROIChanged','Imported ROI file differs from its indexed digest.');
assert(isfield(Q,'CurrentRunID')&&string(Q.CurrentRunID)==string(Run.ID), ...
    'swir:ROIRun','Imported ROI belongs to another run.');
assert(isfield(Q,'CurrentImageSourceHash')&&string(Q.CurrentImageSourceHash)==string(P.SourceHash), ...
    'swir:ROISource','ROI is not bound to this five-minute source acquisition.');
assert(isfield(Q,'MaskFingerprint'),'swir:ROIHash','Imported mask fingerprint is missing.');
saved=string(Q.MaskFingerprint);Q=swir.roi_validate(Q,P,[]);
assert(string(Q.MaskFingerprint)==saved,'swir:ROIMaskChanged','Imported ROI masks differ from their saved fingerprint.');
end
