function X = figure_context(projectRoot,runID,figureID,requiredTables)
%FIGURE_CONTEXT Read one locked run. Figures never call a statistics engine.
% requiredTables are CSV basenames inside tables/locked/<runID>.
if nargin<4,requiredTables=strings(0,1);end
projectRoot=swir.project(projectRoot);
Run=swir.read_run(projectRoot,runID,'locked');
assert(isfolder(Run.LockedRoot),'swir:FigureUnlocked', ...
    'Lock run %s with run_05_lock before making figures.',Run.ID);
% A batch checks the entire lock once. Standalone calls verify every consumed
% source against this same manifest, without rehashing unrelated acquisitions.
lockPath=fullfile(Run.LockedRoot,'LOCK.json');
assert(isfile(lockPath),'swir:FigureUnlocked','No LOCK.json exists for %s.',Run.ID);
L=swir.read_json(lockPath);
for field=["RunID","PipelineVersion","CodeHash","ConfigHash","MetadataHash"]
    runField=field;if field=="RunID",runField="ID";end
    assert(string(L.(field))==string(Run.(runField)),'swir:FigureLock','Lock/run identity mismatch: %s.',field);
end
M=swir.read_table(fullfile(Run.LockedRoot,'figures.csv'));
k=find(M.ItemID==string(figureID));
assert(isscalar(k),'swir:FigureManifest','Expected one manifest row for %s.',figureID);
X=struct('Run',Run,'ID',string(figureID),'Settings',M(k,:), ...
    'Out',fullfile(Run.FigureRoot,string(figureID)),'Tables',struct(),'Lock',L, ...
    'SourceFiles',strings(0,1),'SourceHashes',strings(0,1));
for i=1:numel(requiredTables)
    name=string(requiredTables(i)); p=fullfile(Run.LockedRoot,name);
    assert(isfile(p),'swir:FigureInput','Required locked table is missing: %s.',p);
    swir.figure_verify_source(X,p);
    X.Tables.(matlab.lang.makeValidName(erase(name,'.csv')))=swir.read_table(p);
    X.SourceFiles(end+1,1)=p; X.SourceHashes(end+1,1)=swir.hash_file(p);
end
swir.figure_verify_source(X,fullfile(Run.LockedRoot,'subjects.csv'));
swir.figure_verify_source(X,fullfile(Run.LockedRoot,'figures.csv'));
end
