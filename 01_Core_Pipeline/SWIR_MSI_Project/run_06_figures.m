function Status = run_06_figures(projectRoot,runID,items,failFast)
%RUN_06_FIGURES Regenerate selected numbered outputs from one immutable run.
%   run_06_figures(projectRoot,runID) attempts all 24 manuscript outputs and
%   records missing auxiliary sources or incomplete panels without relabeling
%   archived results. An individual builder is also directly callable.
%   run_06_figures(projectRoot,runID,["Figure_06","Figure_07","Table_S1"])
%   Each output folder contains PNG/PDF/FIG plus source_data and provenance;
%   Video_01 exports a synchronized video and its source-frame manifest.
if nargin<3,items=strings(0,1);end
if nargin<4,failFast=false;end
projectRoot=startup_swir(projectRoot);
Run=swir.read_run(projectRoot,runID,'locked');
swir.verify_lock(Run); % One full integrity pass; builders verify consumed files.
M=swir.read_table(fullfile(Run.LockedRoot,'figures.csv'));
swir.figure_require(M,["ItemID","Entrypoint","BuilderStatus"],'figures.csv');
assert(height(M)==24&&numel(unique(M.ItemID))==24,'swir:FigureManifest', ...
    'Manifest must enumerate 8 main figures, 12 supplements, 3 tables and 1 video.');
if isempty(items),items=M.ItemID;else,items=string(items(:));end
assert(all(ismember(items,M.ItemID)),'swir:FigureManifest','Unknown requested figure/table/video ID.');
rows=cell(numel(items),1);
for i=1:numel(items)
    k=find(M.ItemID==items(i));name=string(M.Entrypoint(k));
    expected="make_"+lower(extractBefore(items(i),'_'))+"_"+extractAfter(items(i),'_');
    assert(name==expected&&isvarname(char(name)),'swir:FigureManifest','Unexpected entrypoint for %s.',items(i));
    state="failed";message="";out=fullfile(Run.FigureRoot,items(i));
    fprintf('Figures %d/%d | %s\n',i,numel(items),items(i));
    try
        fn=str2func(char(name));R=fn(projectRoot,runID);
        state=string(R.Status);out=string(R.OutputFolder);
        if isfield(R,'IncompleteReason'),message=string(R.IncompleteReason);end
        if isfield(R,'AuxiliaryExecution'),message=string(R.AuxiliaryExecution);end
    catch ME
        id=string(ME.identifier);
        missingPrefixes=["swir:FigureAuxMissing","swir:FigureAuxMetadata","swir:FigureInput", ...
            "swir:FigureExampleMetadata","swir:FigureExampleScope"];
        if any(startsWith(id,missingPrefixes)),state="blocked_missing_input";end
        message=id+": "+string(ME.message);
        warning('swir:FigureNotGenerated','%s: %s',items(i),message);
        if failFast,rethrow(ME);end
    end
    rows{i}=table(string(Run.ID),items(i),name,string(M.BuilderStatus(k)),state,string(out),message, ...
        'VariableNames',{'RunID','ItemID','Entrypoint','BuilderStatus','ExecutionStatus','OutputFolder','Message'});
end
Status=vertcat(rows{:});
if ~isfolder(Run.FigureRoot),mkdir(Run.FigureRoot);end
writetable(Status,fullfile(Run.FigureRoot,'figure_status.csv'));
swir.write_json(fullfile(Run.FigureRoot,'figure_status.json'),table2struct(Status));
fprintf('Generated: %d | Partial: %d | Blocked: %d | Failed: %d\n', ...
    nnz(Status.ExecutionStatus=="generated"),nnz(Status.ExecutionStatus=="partial"), ...
    nnz(Status.ExecutionStatus=="blocked_missing_input"),nnz(Status.ExecutionStatus=="failed"));
end
