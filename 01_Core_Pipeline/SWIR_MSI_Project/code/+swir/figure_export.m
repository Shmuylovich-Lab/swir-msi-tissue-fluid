function R = figure_export(X,f,plotData,extraFiles)
%FIGURE_EXPORT Numerical source data and graphics, all keyed to one locked run.
% PlotData stores displayed values at full precision. Exporting does not fit
% models, update measurements, or modify any locked table.
if nargin<4,extraFiles=strings(0,1);end
assert(isgraphics(f,'figure'),'swir:FigureHandle','Expected a figure handle.');
if ~isfolder(X.Out),mkdir(X.Out);end
sourceDir=fullfile(X.Out,'source_data');if ~isfolder(sourceDir),mkdir(sourceDir);end
stem=fullfile(X.Out,X.ID+'__'+string(X.Run.ID));
cleanup=onCleanup(@()swir.figure_close(f)); %#ok<NASGU>
files=unique([X.SourceFiles(:);string(extraFiles(:)); ...
    fullfile(X.Run.LockedRoot,'subjects.csv'); ...
    fullfile(X.Run.LockedRoot,'figures.csv')],'stable');
files=files(isfile(files)); hashes=strings(size(files));
for i=1:numel(files)
    if startsWith(files(i),string(X.Run.LockedRoot)+filesep)|| ...
            startsWith(files(i),string(X.Run.ProcessedRoot)+filesep)
        swir.figure_verify_source(X,files(i));
    end
    hashes(i)=swir.hash_file(files(i));
    k=find(X.SourceFiles==files(i));
    if ~isempty(k)
        assert(all(X.SourceHashes(k)==hashes(i)),'swir:FigureSourceChanged', ...
            'Source changed after it was loaded: %s.',files(i));
    end
    [~,name,ext]=fileparts(files(i));
    if startsWith(files(i),string(X.Run.LockedRoot)+filesep)
        destination=fullfile(sourceDir,string(name)+string(ext));
        copyfile(files(i),destination);
        assert(swir.hash_file(destination)==hashes(i),'swir:FigureCopy','Source copy hash differs.');
    end
end
SourceFiles=table(files,hashes,'VariableNames',{'Path','SHA256'});
RunID=string(X.Run.ID); FigureID=X.ID; %#ok<NASGU>
save(fullfile(sourceDir,'plot_data.mat'),'plotData','SourceFiles','RunID','FigureID','-v7.3');
writetable(SourceFiles,fullfile(sourceDir,'source_files_sha256.csv'));
fields=fieldnames(plotData);
for i=1:numel(fields)
    value=plotData.(fields{i});
    if istable(value),writetable(value,fullfile(sourceDir,string(fields{i})+'.csv'));end
end
drawnow; savefig(f,stem+'.fig');
exportgraphics(f,stem+'.png','Resolution',300,'BackgroundColor','white');
exportgraphics(f,stem+'.pdf','ContentType','vector','BackgroundColor','white');
R=struct('ItemID',X.ID,'RunID',RunID,'Scope',string(X.Run.Scope), ...
    'Status','generated','OutputFolder',X.Out,'FigureStem',stem, ...
    'CreatedUTC',string(datetime('now','TimeZone','UTC','Format',"yyyy-MM-dd'T'HH:mm:ss'Z'")), ...
    'SourceCount',height(SourceFiles),'NumericalTablesRecomputed',false, ...
    'PipelineVersion',X.Run.PipelineVersion,'AnalysisCodeHash',X.Run.CodeHash, ...
    'FigureCodeHash',X.Run.ReviewCodeHash, ...
    'Notes',string(X.Settings.Notes));
swir.write_json(fullfile(X.Out,'export_manifest.json'),R);
for i=1:numel(files)
    assert(swir.hash_file(files(i))==hashes(i),'swir:FigureSourceChanged','Source changed during export: %s.',files(i));
end
end
