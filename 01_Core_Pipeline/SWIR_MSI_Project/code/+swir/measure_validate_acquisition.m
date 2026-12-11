function P=measure_validate_acquisition(Run,P,index,path)
%MEASURE_VALIDATE_ACQUISITION Reject changed numeric files under old image IDs.
t=index(index.Subject==string(P.Subject)&index.Timepoint==string(P.Timepoint),:);
assert(height(t)==1&&string(t.Status)=="complete",'swir:ImageIndex','Image index lacks one completed acquisition.');
assert(ismember('ResultSHA256',t.Properties.VariableNames)&&strlength(string(t.ResultSHA256))>0, ...
    'swir:ImageIndexHash','Processed image hash missing; rerun processing.');
assert(string(swir.hash_file(path))==string(t.ResultSHA256),'swir:ImageChanged','Processed image file differs from its indexed digest.');
assert(isfield(P,'RunID')&&string(P.RunID)==string(Run.ID),'swir:ImageRun','Numeric image belongs to another run.');
assert(string(P.SourceHash)==string(t.SourceHash),'swir:ImageSource','Image source identity differs from the index.');
for j=1:numel(P.Images)
    assert(string(P.Images(j).Fingerprint)==string(swir.hash_array(P.Images(j).RGB)), ...
        'swir:ImageFingerprint','Numeric RGB differs from its saved fingerprint.');
end
end
