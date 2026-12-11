function expectedHash = figure_verify_source(X,path)
%FIGURE_VERIFY_SOURCE Verify only the locked numerical source being consumed.
% run_06 checks the full lock once; standalone figures check every dependency.
p=string(path);locked=string(X.Run.LockedRoot)+filesep;project=string(X.Run.ProjectRoot)+filesep;
if startsWith(p,locked)
    rel=extractAfter(p,strlength(locked));entries=X.Lock.Files;
elseif startsWith(p,project)
    rel=extractAfter(p,strlength(project));
    assert(isfield(X.Lock,'References'),'swir:FigureLock','Lock has no numerical image/ROI references.');
    entries=X.Lock.References;
else
    error('swir:FigureLock','Canonical numerical source is outside this project: %s.',p);
end
rel=replace(rel,string(filesep),'/');names=replace(string({entries.Path}),string(filesep),'/');
k=find(names==rel);assert(isscalar(k),'swir:FigureLock','Source not uniquely covered by lock: %s.',p);
expectedHash=string(entries(k).SHA256);
assert(isfile(p)&&swir.hash_file(p)==expectedHash,'swir:FigureLock','Locked source missing/changed: %s.',p);
end
