function L = verify_lock(Run)
%VERIFY_LOCK Verify the locked tables AND referenced numerical image/ROI files.
% A hash lock detects later changes; it is not an operating-system write lock.
f=fullfile(Run.LockedRoot,'LOCK.json');if ~isfile(f),error('swir:NotLocked','Missing lock manifest: %s',f);end
L=swir.read_json(f);
assert(string(L.RunID)==string(Run.ID),'swir:LockRun','Lock/run identity mismatch.');
for field=["PipelineVersion","CodeHash","ConfigHash","MetadataHash"]
    assert(string(L.(field))==string(Run.(field)),'swir:LockIdentity','Lock %s differs from run.',field);
end
verify_entries(L.Files,Run.LockedRoot);
if isfield(L,'References'),verify_entries(L.References,Run.ProjectRoot);end
end
function verify_entries(entries,base)
for k=1:numel(entries)
    rel=string(entries(k).Path);
    assert(~startsWith(rel,["/","\"])&&~contains(rel,".."),'swir:LockPath','Invalid relative locked path.');
    file=fullfile(base,replace(rel,"/",filesep));
    if ~isfile(file)||swir.hash_file(file)~=string(entries(k).SHA256)
        error('swir:LockChanged','Locked source missing or changed: %s.',file);
    end
end
end
