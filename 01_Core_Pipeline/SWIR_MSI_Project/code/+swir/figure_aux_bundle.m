function R = figure_aux_bundle(projectRoot,runID,figureID,inputID)
%FIGURE_AUX_BUNDLE Render explicit plot-ready bench/video/acne panels.
% This is a rendering boundary, not raw bench/video/acne remeasurement.
% Schema is documented in docs/FIGURES.md. All data/asset hashes are required.
X=swir.figure_context(projectRoot,runID,figureID,strings(0,1));
[path,row]=swir.figure_aux_input(X,inputID);
A=load(path,'B');assert(isfield(A,'B'),'swir:AuxBundle','MAT must contain struct B.');B=A.B;
assert(all(isfield(B,{'SchemaVersion','FigureID','Panels','SourceFiles','Provenance'})), ...
    'swir:AuxBundle','B needs SchemaVersion,FigureID,Panels,SourceFiles,Provenance.');
assert(string(B.SchemaVersion)=="swir_aux_plot_v1"&&string(B.FigureID)==X.ID, ...
    'swir:AuxBundle','Wrong auxiliary schema or figure identity.');
P=B.Panels;assert(isstruct(P)&&~isempty(P),'swir:AuxBundle','At least one actual panel is required.');
required=split(string(row.RequiredPanels),'|');required=required(strlength(required)>0);
assert(all(ismember(required,string({P.ID})))&&numel(unique(string({P.ID})))==numel(P), ...
    'swir:AuxBundle','Required panels missing/repeated for %s: %s.',X.ID,strjoin(required,', '));
S=B.SourceFiles;swir.figure_require(S,["Path","SHA256"],'B.SourceFiles');
assert(~isempty(S),'swir:AuxBundle','Record underlying numerical source files; self-contained artwork alone is insufficient.');
extra=string(path);
for i=1:height(S)
    p=swir.resolve_path(X.Run.ProjectRoot,S.Path(i));
    assert(isfile(p)&&strcmpi(swir.hash_file(p),S.SHA256(i)),'swir:AuxSourceHash','Source missing/changed: %s.',p);
    extra(end+1,1)=p; %#ok<AGROW>
end
if X.ID=="Figure_08"
    assert(isfield(B,'PipelineVersion')&&isfield(B,'RunID')&& ...
        string(B.PipelineVersion)==string(X.Run.PipelineVersion)&&string(B.RunID)==string(X.Run.ID), ...
        'swir:AcneRun','Acne bundle must come from the current pure-subtraction run, not archived RGB.');
    assert(isfield(B,'Measurements')&&istable(B.Measurements), ...
        'swir:AcneRun','Current-run acne bundle must include its descriptive measurement table.');
    swir.figure_require(B.Measurements,["CaseID","ConditionName","DeltaE_CIE76", ...
        "LesionMeanL","LesionMeanA","LesionMeanB", ...
        "BackgroundMeanL","BackgroundMeanA","BackgroundMeanB"],'B.Measurements');
end
n=numel(P);cols=min(3,ceil(sqrt(n)));rows=ceil(n/cols);
if isfield(B,'Layout'),rows=B.Layout(1);cols=B.Layout(2);end
assert(rows*cols>=n,'swir:AuxBundle','Layout has fewer tiles than panels.');
[f,t]=swir.figure_new(X,rows,cols,[30 max(11,8*rows)]);cl=onCleanup(@()swir.figure_close(f)); %#ok<NASGU>
plotData=struct('SourceManifest',S);palette=lines(12);
for i=1:n
    ax=nexttile(t,i);kind=string(P(i).Kind);
    if kind=="image"
        assert(isfield(P(i),'Image')&&~isempty(P(i).Image),'swir:AuxBundle','Image panel %s has no pixels.',P(i).ID);
        im=P(i).Image;assert(ndims(im)==3&&size(im,3)==3,'swir:AuxBundle','Image panels need RGB arrays.');
        image(ax,im);axis(ax,'image');axis(ax,'off');
    elseif ismember(kind,["line","scatter","bar"])
        D=P(i).Data;swir.figure_require(D,["Series","X","Y"],"Panel "+P(i).ID);
        assert(isnumeric(D.X)&&isnumeric(D.Y)&&~isempty(D),'swir:AuxBundle','Plot data must be nonempty numeric X/Y.');
        hold(ax,'on');series=unique(string(D.Series),'stable');
        for j=1:numel(series)
            q=D(string(D.Series)==series(j),:);c=palette(mod(j-1,size(palette,1))+1,:);
            ls='-';if ismember('LineStyle',D.Properties.VariableNames),u=unique(string(q.LineStyle));assert(isscalar(u));ls=char(u);end
            if kind=="line"
                plot(ax,q.X,q.Y,ls,'Color',c,'LineWidth',1.3,'DisplayName',series(j));
            elseif kind=="scatter"
                plot(ax,q.X,q.Y,'o','LineStyle','none','Color',c,'MarkerFaceColor',c,'DisplayName',series(j));
            else
                bar(ax,q.X,q.Y,'FaceColor',c,'DisplayName',series(j));
            end
            if all(ismember({'Lower','Upper'},D.Properties.VariableNames))
                errorbar(ax,q.X,q.Y,q.Y-q.Lower,q.Upper-q.Y,'LineStyle','none','Color',c,'HandleVisibility','off');
            end
        end
        xlabel(ax,string(P(i).XLabel),'Interpreter','none');ylabel(ax,string(P(i).YLabel),'Interpreter','none');
        legend(ax,'Location','best','Interpreter','none','Box','off','FontSize',7);swir.figure_axes(ax);
        plotData.(matlab.lang.makeValidName("Panel_"+string(P(i).ID)))=D;
    else
        error('swir:AuxBundle','Unsupported kind %s. Empty/text-only placeholders are not plot panels.',kind);
    end
    title(ax,string(P(i).ID)+"  "+string(P(i).Title),'Interpreter','none','FontSize',10);
end
plotData.BundleProvenance=B.Provenance;plotData.AuxiliaryBundle=B;
if isfield(B,'Measurements'),plotData.Measurements=B.Measurements;end
X.SourceFiles=[X.SourceFiles;extra];
X.SourceHashes=[X.SourceHashes;string(row.SHA256);string(S.SHA256)];
R=swir.figure_export(X,f,plotData,extra);clear cl
R.AuxiliaryExecution='Rendered checksum-pinned supplied measurements/assets; raw-source measurement was not rerun by this figure entrypoint.';
swir.write_json(fullfile(R.OutputFolder,'export_manifest.json'),R);
end
