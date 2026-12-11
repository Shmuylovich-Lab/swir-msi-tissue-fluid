function [Files, Source] = f7b_plot_panels(G,outDir,varargin)
%F7B_PLOT_PANELS Conspicuous Figure 7B/C/D assets from one verified lock.
% [Files, Source] = f7b_plot_panels(G,outDir)
% G is returned by f7b_load_tables. No regression, ROC, or bootstrap is fitted
% here. Saved ITA observations, HC3 fitted-mean limits, ROC operating points,
% and AUC estimates are drawn without alteration.
%
% Outputs:
%   PanelB/PanelC/PanelD: separate 62 x 66 mm plot canvases with large axes,
%       readable labels, stronger line weights and markers; no legends or
%       pigmentation arrows are placed over the data. Assemble in BioRender.
%   LegendB/LegendC/LegendD: separate legend artwork with current AUC values.
%   LabeledPreview: B/C/D together, with letters and legends below the plots.
%   source_data: exact plotted values, locked fit statistics, and style keys.
%
% Each artwork is PNG (600 dpi default), vector PDF/SVG, and editable FIG.
% Existing output files are never overwritten. This helper uses the graphics
% functions already used by the SWIR figure pipeline, without extra toolboxes.

ip=inputParser;
addParameter(ip,'Resolution',600,@(v)isnumeric(v)&&isscalar(v)&&isfinite(v)&& ...
    v==fix(v)&&v>=150&&v<=2400);
addParameter(ip,'Visible','off',@(v)isscalar(string(v))&&any(string(v)==["off","on"]));
parse(ip,varargin{:});o=ip.Results;
outDir=string(outDir);
assert(isscalar(outDir)&&~ismissing(outDir)&&strlength(outDir)>0, ...
    'swir:F7PlotOutput','Provide one nonempty output folder.');
validateInputs(G);
C=palette();
[DE,dc,BDA,bc]=orderedROC(G);

Source=struct('Points',G.Points,'FitCurve',G.FitCurve,'FitStats',G.FitStats, ...
    'DeltaEAUC',DE,'BDAUC',BDA,'ROCCurves',curveRows(G,DE,dc,BDA,bc), ...
    'Styles',styleTable(C));
Files=struct('PanelB',paths(outDir,'B_DeltaE_vs_ITA'), ...
    'PanelC',paths(outDir,'C_DeltaE_ROC'), ...
    'PanelD',paths(outDir,'D_BD_ROC'), ...
    'LegendB',paths(outDir,'B_legend'), ...
    'LegendC',paths(outDir,'C_legend_current_AUC'), ...
    'LegendD',paths(outDir,'D_legend_current_AUC'), ...
    'LabeledPreview',paths(outDir,'BCD_labeled_preview'), ...
    'SourceFolder',fullfile(outDir,'source_data'),'Palette',C);
fields={'PanelB','PanelC','PanelD','LegendB','LegendC','LegendD','LabeledPreview'};
for j=1:numel(fields),assertFresh(Files.(fields{j}));end
names=fieldnames(Source);
for j=1:numel(names)
    p=fullfile(Files.SourceFolder,string(names{j})+".csv");
    assert(~isfile(p),'swir:F7PlotExists','Existing source file: %s.',p);
end
if ~isfolder(outDir),mkdir(outDir);end
if ~isfolder(Files.SourceFolder),mkdir(Files.SourceFolder);end
for j=1:numel(names)
    writetable(Source.(names{j}),fullfile(Files.SourceFolder,string(names{j})+".csv"));
end

% Independent plots: the axes occupy nearly the entire square field.
f=newFigure(62,66,o.Visible);guard=onCleanup(@()closeFigure(f));
ax=newAxes(f,[13.2 12.5 46.8 46.8],62,66,C);
drawB(ax,G,C);exportArtwork(f,Files.PanelB,o.Resolution);clear guard

f=newFigure(62,66,o.Visible);guard=onCleanup(@()closeFigure(f));
ax=newAxes(f,[13.2 12.5 46.8 46.8],62,66,C);
drawC(ax,DE,dc,C);exportArtwork(f,Files.PanelC,o.Resolution);clear guard

f=newFigure(62,66,o.Visible);guard=onCleanup(@()closeFigure(f));
ax=newAxes(f,[13.2 12.5 46.8 46.8],62,66,C);
drawD(ax,BDA,bc,C);exportArtwork(f,Files.PanelD,o.Resolution);clear guard

f=newFigure(62,18,o.Visible);guard=onCleanup(@()closeFigure(f));
drawLegendB(f,[.025 .05 .95 .90],C);
exportArtwork(f,Files.LegendB,o.Resolution);clear guard

f=newFigure(62,30,o.Visible);guard=onCleanup(@()closeFigure(f));
drawLegendC(f,[.025 .025 .95 .95],DE,C);
exportArtwork(f,Files.LegendC,o.Resolution);clear guard

f=newFigure(70,39,o.Visible);guard=onCleanup(@()closeFigure(f));
drawLegendD(f,[.025 .025 .95 .95],BDA,C);
exportArtwork(f,Files.LegendD,o.Resolution);clear guard

% Labeled preview puts all explanatory artwork below the plots, leaving the
% operating points visible. Individual assets above are the BioRender inputs.
W=190;H=113;
f=newFigure(W,H,o.Visible);guard=onCleanup(@()closeFigure(f));
left=[13.2 77.2 141.2];
ax=newAxes(f,[left(1) 59 46.8 46.8],W,H,C);drawB(ax,G,C);
ax=newAxes(f,[left(2) 59 46.8 46.8],W,H,C);drawC(ax,DE,dc,C);
ax=newAxes(f,[left(3) 59 46.8 46.8],W,H,C);drawD(ax,BDA,bc,C);
for j=1:3
    annotation(f,'textbox',[(left(j)-12.4)/W 107/H 6/W 5/H], ...
        'String',char('B'+j-1),'Margin',0,'EdgeColor','none', ...
        'FontName',C.Font,'FontSize',13,'FontWeight','bold','Color',C.Ink);
end
drawLegendB(f,[7/W 19/H 52/W 18/H],C);
drawLegendC(f,[68/W 8/H 58/W 29/H],DE,C);
drawLegendD(f,[131/W 5/H 58/W 34/H],BDA,C);
annotation(f,'textbox',[.025 .005 .95 .032],'String', ...
    sprintf('Reader %s | n = %d | five-minute contrast and reviewed pre/post ROC | %s', ...
    char(G.ReaderID),G.N,char(G.RunID)), ...
    'Interpreter','none','FontName',C.Font,'FontSize',6.4,'Color',C.Muted, ...
    'EdgeColor','none','Margin',0,'HorizontalAlignment','center');
exportArtwork(f,Files.LabeledPreview,o.Resolution);clear guard
end

function validateInputs(G)
required={'RunID','ReaderID','N','Points','FitCurve','FitStats','DE', ...
    'DECurves','BDA','BDCurves'};
assert(isstruct(G)&&isscalar(G)&&all(isfield(G,required)), ...
    'swir:F7PlotInput','Use the G structure returned by f7b_load_tables.');
assert(isscalar(G.N)&&G.N==24,'swir:F7PlotCohort','Expected the complete 24-participant cohort.');
requireTable(G.Points,["Subject","ITA","SWIR_DeltaE","Photo_DeltaE"],24,'Points');
requireTable(G.FitCurve,["ITA","Fitted","HC3CIL","HC3CIU"],[],'FitCurve');
requireTable(G.FitStats,["SlopePer10ITA","HC3CIL","HC3CIU"],1,'FitStats');
requireTable(G.DE,["ConditionName","Metric","AUC"],4,'DE');
requireTable(G.BDA,["ConditionName","Metric","AUC"],8,'BDA');
assert(numel(unique(string(G.Points.Subject)))==24 && ...
    all(isfinite([G.Points.ITA;G.Points.SWIR_DeltaE;G.Points.Photo_DeltaE])) && ...
    all(G.Points.SWIR_DeltaE>=0) && all(G.Points.Photo_DeltaE>=0), ...
    'swir:F7PlotPoints','Missing, duplicate, or invalid participant observations.');
F=G.FitCurve;
assert(height(F)>=2&&all(isfinite([F.ITA;F.Fitted;F.HC3CIL;F.HC3CIU]))&& ...
    all(diff(F.ITA)>0)&&all(F.HC3CIL<=F.Fitted)&&all(F.Fitted<=F.HC3CIU), ...
    'swir:F7PlotFit','Invalid saved HC3 fitted-mean curve.');
assert(isstruct(G.DECurves)&&numel(G.DECurves)==4 && ...
    isstruct(G.BDCurves)&&numel(G.BDCurves)==8, ...
    'swir:F7PlotCurves','Expected four DeltaE and eight BD curves.');
end

function requireTable(T,fields,n,label)
assert(istable(T)&&all(ismember(fields,string(T.Properties.VariableNames)))&& ...
    (isempty(n)||height(T)==n),'swir:F7PlotSchema','Invalid %s table.',label);
end

function [DE,dc,BDA,bc]=orderedROC(G)
deNames=["Encoded_SWIR_historicalStretch";"Raw_SWIR_historicalStretch"; ...
    "Raw_VISNIR_historicalStretch";"iPhone_RGB"];
ix=zeros(4,1);
for j=1:4
    ix(j)=one(string(G.DE.ConditionName)==deNames(j)&string(G.DE.Metric)=="DeltaE_CIE76");
end
DE=G.DE(ix,:);dc=G.DECurves(ix);
bdNames=["Raw_SWIR_historicalStretch";"Encoded_SWIR_historicalStretch"];
metrics=["BhattacharyyaRGB";"BD_R";"BD_G";"BD_B"];
ix=zeros(8,1);
for e=1:2
    for j=1:4
        k=(e-1)*4+j;
        ix(k)=one(string(G.BDA.ConditionName)==bdNames(e)&string(G.BDA.Metric)==metrics(j));
    end
end
BDA=G.BDA(ix,:);bc=G.BDCurves(ix);
for j=1:4,validateCurve(dc(j),DE.AUC(j));end
for j=1:8,validateCurve(bc(j),BDA.AUC(j));end
end

function k=one(mask)
k=find(mask);assert(isscalar(k),'swir:F7PlotSeries','Expected one matching locked series.');
end

function validateCurve(c,auc)
assert(all(isfield(c,{'X','Y'}))&&isnumeric(c.X)&&isnumeric(c.Y)&& ...
    isvector(c.X)&&isvector(c.Y)&&numel(c.X)==numel(c.Y)&&numel(c.X)>=2, ...
    'swir:F7PlotCurve','Invalid ROC coordinates.');
x=c.X(:);y=c.Y(:);
assert(all(isfinite([x;y]))&&all(x>=0&x<=1)&&all(y>=0&y<=1)&& ...
    all(diff(x)>=0)&&all(diff(y)>=0)&& ...
    isequal([x(1) y(1) x(end) y(end)],[0 0 1 1])&& ...
    isscalar(auc)&&isfinite(auc)&&abs(trapz(x,y)-auc)<=1e-10, ...
    'swir:F7PlotCurve','ROC coordinates disagree with the saved AUC.');
end

function C=palette()
C=struct('Purple',[123 50 148]/255,'Orange',[212 119 16]/255, ...
    'Photo',[109 117 128]/255,'Red',[177 82 78]/255, ...
    'Green',[0 131 115]/255,'Blue',[36 106 165]/255, ...
    'Ink',[.13 .15 .17],'Muted',[.31 .35 .39], ...
    'Grid',[.83 .85 .87],'Chance',[.60 .63 .67], ...
    'Font','Arial');
C.Band=1-.16*(1-C.Purple);
end

function f=newFigure(w,h,visible)
cm=[w h]/10;
f=figure('Visible',char(visible),'Color','white','Units','centimeters', ...
    'Position',[2 2 cm],'PaperUnits','centimeters','PaperSize',cm, ...
    'PaperPositionMode','manual','PaperPosition',[0 0 cm], ...
    'Renderer','painters');
end

function ax=newAxes(f,box,W,H,C)
ax=axes('Parent',f,'Units','normalized','Position',box./[W H W H], ...
    'FontName',C.Font,'FontSize',9.5,'FontWeight','bold', ...
    'LineWidth',1.0,'TickDir','out','TickLength',[.014 .014], ...
    'Color','white','XColor',C.Ink,'YColor',C.Ink,'Box','off', ...
    'XGrid','off','YGrid','on','GridColor',C.Grid,'GridAlpha',.8, ...
    'Layer','bottom','SortMethod','childorder');
hold(ax,'on');
end

function drawB(ax,G,C)
F=G.FitCurve;P=G.Points;
maxY=max([P.SWIR_DeltaE;P.Photo_DeltaE;F.HC3CIU]);
top=max(75,15*ceil((maxY+max(3,.04*maxY))/15));
bottom=min(-3,min([F.HC3CIL;P.SWIR_DeltaE;P.Photo_DeltaE])-2);
xlow=min(-50,10*floor((min(P.ITA)-2)/10));
xhigh=max(50,10*ceil((max(P.ITA)+2)/10));
set(ax,'XLim',[xlow xhigh],'XTick',(-40:20:40), ...
    'YLim',[bottom top],'YTick',0:15:top);
patch(ax,[F.ITA;flipud(F.ITA)],[F.HC3CIL;flipud(F.HC3CIU)],C.Band, ...
    'EdgeColor','none','HandleVisibility','off');
plot(ax,F.ITA,F.Fitted,'Color',C.Purple,'LineWidth',1.9,'HandleVisibility','off');
plot(ax,P.ITA,P.SWIR_DeltaE,'o','LineStyle','none','MarkerSize',6.0, ...
    'MarkerFaceColor',C.Purple,'MarkerEdgeColor','white','LineWidth',.55);
plot(ax,P.ITA,P.Photo_DeltaE,'^','LineStyle','none','MarkerSize',6.0, ...
    'MarkerFaceColor','white','MarkerEdgeColor',C.Photo,'LineWidth',1.15);
xlabel(ax,['Individual typology angle, ITA (' char(176) ')'], ...
    'FontName',C.Font,'FontSize',9.4,'FontWeight','bold');
ylabel(ax,'Wheal - background \DeltaE_{76}', ...
    'FontName',C.Font,'FontSize',10,'FontWeight','bold','Interpreter','tex');
end

function rocAxes(ax,C)
% A small physical margin keeps the 0 and 1 operating points and their heavy
% strokes visible; all data still remain exactly in [0,1].
set(ax,'XLim',[-.02 1.02],'YLim',[-.02 1.02], ...
    'XTick',[0 .5 1],'YTick',[0 .25 .5 .75 1], ...
    'YTickLabel',{'0','','0.5','','1'});
plot(ax,[0 1],[0 1],':','Color',C.Chance,'LineWidth',1.0,'HandleVisibility','off');
xlabel(ax,'False-positive rate','FontSize',10,'FontWeight','bold');
ylabel(ax,'Sensitivity','FontSize',10,'FontWeight','bold');
end

function drawC(ax,T,curves,C)
rocAxes(ax,C);
colors=[C.Purple;C.Purple;C.Orange;C.Photo];
styles={'-','--','--','-'};width=[2.15 1.95 1.55 1.55];
for j=[4 3 1 2]
    plot(ax,curves(j).X,curves(j).Y,'LineStyle',styles{j}, ...
        'Color',colors(j,:),'LineWidth',width(j), ...
        'DisplayName',sprintf('%s | AUC %.3f',char(T.ConditionName(j)),T.AUC(j)));
end
end

function drawD(ax,T,curves,C)
rocAxes(ax,C);colors=[C.Purple;C.Red;C.Green;C.Blue];
styles={'--','-'};
for j=[4 3 2 1]
    for e=[2 1]
        k=(e-1)*4+j;width=1.5;
        if j==1,width=2.15-.20*(e==1);end
        plot(ax,curves(k).X,curves(k).Y,'LineStyle',styles{e}, ...
            'Color',colors(j,:),'LineWidth',width, ...
            'DisplayName',sprintf('%s | %s | AUC %.3f', ...
            char(T.ConditionName(k)),char(T.Metric(k)),T.AUC(k)));
    end
end
end

function ax=legendAxes(f,box,C)
ax=axes('Parent',f,'Units','normalized','Position',box,'Visible','off', ...
    'Color','white','XLim',[0 1],'YLim',[0 1]);hold(ax,'on');
ax.UserData=C;
end

function drawLegendB(f,box,C)
ax=legendAxes(f,box,C);
colors=[C.Purple;C.Photo];markers={'o','^'};faces={C.Purple,'white'};
labels={'Encoded SWIR','Photography'};
for j=1:2
    y=.72-(j-1)*.45;
    plot(ax,.055,y,'LineStyle','none','Marker',markers{j}, ...
        'MarkerSize',6,'MarkerFaceColor',faces{j},'MarkerEdgeColor',colors(j,:), ...
        'LineWidth',1.15);
    legendText(ax,.15,y,labels{j},9.5,'bold','left',C);
end
end

function drawLegendC(f,box,T,C)
ax=legendAxes(f,box,C);
colors=[C.Purple;C.Purple;C.Orange;C.Photo];styles={'-','--','--','-'};
labels={'Encoded SWIR','Unencoded SWIR','Unencoded VIS/NIR','Photography'};
legendText(ax,.985,.91,'AUC',8.8,'bold','right',C);
for j=1:4
    y=.70-(j-1)*.19;
    plot(ax,[.015 .125],[y y],styles{j},'Color',colors(j,:),'LineWidth',1.8);
    legendText(ax,.16,y,labels{j},8.6,'normal','left',C);
    legendText(ax,.985,y,sprintf('%.3f',T.AUC(j)),8.6,'normal','right',C);
end
end

function drawLegendD(f,box,T,C)
ax=legendAxes(f,box,C);colors=[C.Purple;C.Red;C.Green;C.Blue];
labels={'Joint RGB','1200 nm','1300 nm','1600 nm'};
legendText(ax,.80,.97,'AUC',8.7,'bold','center',C);
legendText(ax,.665,.83,'Unencoded',7.9,'normal','right',C);
legendText(ax,.985,.83,'Encoded',7.9,'normal','right',C);
plot(ax,[.53 .665],[.76 .76],'--','Color',C.Ink,'LineWidth',1.25);
plot(ax,[.85 .985],[.76 .76],'-','Color',C.Ink,'LineWidth',1.25);
for j=1:4
    y=.65-(j-1)*.135;
    plot(ax,[.015 .125],[y y],'-','Color',colors(j,:),'LineWidth',1.8);
    legendText(ax,.155,y,labels{j},8.6,'normal','left',C);
    legendText(ax,.665,y,sprintf('%.3f',T.AUC(j)),8.6,'normal','right',C);
    legendText(ax,.985,y,sprintf('%.3f',T.AUC(j+4)),8.6,'normal','right',C);
end
legendText(ax,.015,.085,'Encoded components: 850 nm minus',6.5,'normal','left',C);
legendText(ax,.015,.025,'the labeled SWIR wavelength.',6.5,'normal','left',C);
end

function legendText(ax,x,y,s,sz,weight,alignment,C)
text(ax,x,y,s,'FontName',C.Font,'FontSize',sz,'FontWeight',weight, ...
    'Color',C.Ink,'HorizontalAlignment',alignment,'VerticalAlignment','middle', ...
    'Interpreter','none','Clipping','off');
end

function T=curveRows(G,DE,dc,BDA,bc)
parts=cell(12,1);
for j=1:12
    if j<=4,S=DE;curves=dc;k=j;panel="C";else,S=BDA;curves=bc;k=j-4;panel="D";end
    x=curves(k).X(:);y=curves(k).Y(:);n=numel(x);
    parts{j}=table(repmat(panel,n,1),repmat(string(G.RunID),n,1), ...
        repmat(string(G.ReaderID),n,1),repmat(string(S.ConditionName(k)),n,1), ...
        repmat(string(S.Metric(k)),n,1),(1:n)',x,y,repmat(S.AUC(k),n,1), ...
        'VariableNames',{'Panel','RunID','ReaderID','ConditionName','Metric', ...
        'PointOrder','FPR','Sensitivity','AUC'});
end
T=vertcat(parts{:});
end

function T=styleTable(C)
panel=["B";"B";repmat("C",4,1);repmat("D",8,1)];
condition=["Encoded_SWIR_historicalStretch";"iPhone_RGB"; ...
    "Encoded_SWIR_historicalStretch";"Raw_SWIR_historicalStretch"; ...
    "Raw_VISNIR_historicalStretch";"iPhone_RGB"; ...
    repmat("Raw_SWIR_historicalStretch",4,1);repmat("Encoded_SWIR_historicalStretch",4,1)];
metric=[repmat("DeltaE_CIE76",6,1);repmat(["BhattacharyyaRGB";"BD_R";"BD_G";"BD_B"],2,1)];
color=[C.Purple;C.Photo;C.Purple;C.Purple;C.Orange;C.Photo; ...
    repmat([C.Purple;C.Red;C.Green;C.Blue],2,1)];
lineStyle=["none";"none";"-";"--";"--";"-"; ...
    repmat("--",4,1);repmat("-",4,1)];
lineWidth=[.55;1.15;2.15;1.95;1.55;1.55;1.95;1.5;1.5;1.5;2.15;1.5;1.5;1.5];
marker=["o";"^";repmat("none",12,1)];markerSize=[6;6;zeros(12,1)];
T=table(panel,condition,metric,color(:,1),color(:,2),color(:,3), ...
    lineStyle,lineWidth,marker,markerSize, ...
    'VariableNames',{'Panel','ConditionName','Metric','ColorR','ColorG','ColorB', ...
    'LineStyle','LineWidthPoints','Marker','MarkerSizePoints'});
end

function P=paths(out,stem)
stem=string(stem);
P=struct('PNG',fullfile(out,stem+".png"),'PDF',fullfile(out,stem+".pdf"), ...
    'SVG',fullfile(out,stem+".svg"),'FIG',fullfile(out,stem+".fig"));
end

function assertFresh(P)
names=fieldnames(P);
for j=1:numel(names)
    assert(~isfile(P.(names{j})),'swir:F7PlotExists', ...
        'Existing plot asset: %s. Use a new output folder.',P.(names{j}));
end
end

function exportArtwork(f,P,resolution)
drawnow;savefig(f,char(P.FIG));
% PRINT retains the deliberately chosen full canvas and all direct axes,
% including standalone legend axes, without automatic tight-crop resizing.
print(f,char(P.PNG),'-dpng',sprintf('-r%d',resolution));
print(f,char(P.PDF),'-dpdf','-painters');
print(f,char(P.SVG),'-dsvg','-painters');
end

function closeFigure(f)
if isgraphics(f),close(f);end
end
