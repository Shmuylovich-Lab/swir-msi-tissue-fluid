function Report = export_figure_s10_panels_v1(projectRoot,runID,varargin)
%EXPORT_FIGURE_S10_PANELS_V1 Separate S10 A-D BD ROC panels without legends.
% INPUTS: the consolidated projectRoot and a completed, locked run ID.
%   Example run: "pure_v1_20261206_040628_b716861c".
% OUTPUTS: four 600-dpi PNGs, vector PDF/SVGs, editable MATLAB FIGs, selected
%   source tables, full-precision/manual-legend AUCs, and source/code hashes.
%   A/B: SWIR without/with display stretch. C/D: VIS/NIR without/with stretch.
%   Every panel uses Reader 1, all 24 participants, and reviewed matched
%   pre/five-minute support. The metric is BD, not Delta E.
%
% The code reads saved ROC vertices and AUCs; it does not refit or resample.
% The unchanged VIS/NIR 850-nm component is drawn once per panel after its
% raw/encoded FPR/TPR identity has been checked. All input rows are retained.
% Keep this package beside SWIR_MSI_Project, outside its hashed code tree.
% Options: 'Resolution',600; 'PanelLetters',true; 'FontName','Arial';
%          'OutputFolder',"" (empty creates a unique new figure folder).

assert(nargin>=2,'s10:Inputs','Specify projectRoot and the locked runID.');
ip=inputParser;
addParameter(ip,'Resolution',600,@(x)isnumeric(x)&&isscalar(x)&&isfinite(x)&&x>=300);
addParameter(ip,'PanelLetters',true,@(x)islogical(x)&&isscalar(x));
addParameter(ip,'FontName','Arial',@(x)ischar(x)||(isstring(x)&&isscalar(x)));
addParameter(ip,'OutputFolder',"",@(x)ischar(x)||(isstring(x)&&isscalar(x)));
parse(ip,varargin{:});O=ip.Results;
projectRoot=string(projectRoot);runID=string(runID);
assert(isscalar(projectRoot)&&isfolder(projectRoot),'s10:Project','Project folder not found.');
assert(isscalar(runID)&&strlength(runID)>0,'s10:RunID','Specify one run ID.');
assert(isfile(fullfile(projectRoot,'startup_swir.m')),'s10:Project', ...
    'Choose SWIR_MSI_Project, the folder containing startup_swir.m.');
addpath(char(projectRoot),'-begin');projectRoot=startup_swir(projectRoot);

% 1. Read only the two verified locked ROC products needed by this figure.
X=swir.figure_context(projectRoot,runID,'Figure_S10',["roc_curves.csv","roc_summary.csv"]);
assert(string(X.Run.ID)==runID,'s10:RunID','Loaded a different run.');
assert(string(X.Run.Config.PrimaryReader)=="reader01",'s10:Reader', ...
    'This manuscript figure is defined for primary reader01.');
S=figureStyle(O);Registry=conditionRegistry(S);
[Curves,Summary,Legend,Identity]=selectSources(X.Tables,Registry);

% 2. Create a new export directory. No locked result is changed or replaced.
out=string(O.OutputFolder);
if strlength(out)==0
    tag=string(datetime('now','Format','yyyyMMdd_HHmmss'));
    token=erase(string(char(java.util.UUID.randomUUID())),'-');
    out=fullfile(X.Run.FigureRoot,"Figure_S10_separate_v1_"+tag+"_"+extractBefore(token,9));
end
if isfolder(out)
    d=dir(char(out));d=d(~ismember({d.name},{'.','..'}));
    assert(isempty(d),'s10:OutputExists','Choose a new or empty output folder: %s',out);
else
    [ok,msg]=mkdir(char(out));assert(ok,'s10:Output','%s',msg);
end
sourceOut=fullfile(out,'source_data');mkdir(char(sourceOut));
writetable(Curves,fullfile(sourceOut,'roc_curves.csv'));
writetable(Summary,fullfile(sourceOut,'roc_summary.csv'));
writetable(Legend,fullfile(sourceOut,'legend_values.csv'));
writetable(Legend(Legend.ShowInPanel,:),fullfile(sourceOut,'plot_registry.csv'));

% 3. Export square panels, without legends or numerical AUC annotations.
files=strings(0,1);
for panel=["A","B","C","D"]
    r=Registry(Registry.Panel==panel&Registry.ShowInPanel,:);
    f=drawPanel(Curves,r,S);cleaner=onCleanup(@()closeIfOpen(f));
    files=[files;savePanel(f,out,"Figure_S10"+panel,O.Resolution)]; %#ok<AGROW>
    clear cleaner
end

% 4. Save provenance and a separate manual-legend table with current AUCs.
codePath=string(mfilename('fullpath'))+".m";
P=struct('Exporter','export_figure_s10_panels_v1','RunID',runID, ...
    'ReaderID',"reader01",'Group',"All",'NSubjects',24, ...
    'LockedRoot',string(X.Run.LockedRoot), ...
    'LockSHA256',swir.hash_file(fullfile(X.Run.LockedRoot,'LOCK.json')), ...
    'FigureCodeFile',codePath,'FigureCodeSHA256',swir.hash_file(codePath), ...
    'CreatedUTC',string(datetime('now','TimeZone','UTC','Format',"yyyy-MM-dd'T'HH:mm:ss.SSS'Z'")), ...
    'SourceFiles',X.SourceFiles,'SourceSHA256',X.SourceHashes, ...
    'Metrics',["BhattacharyyaRGB","BD_R","BD_G","BD_B"], ...
    'MeasurementSet',"matched_pre_five_min_support", ...
    'CurveRule',"Saved FPR/TPR joined in PointOrder; no smoothing, flipping or resampling", ...
    'LegendPolicy',"No legends or AUC text in panel images; use source_data/legend_values.csv", ...
    'VIS850Policy',"Raw/encoded curve identity checked; unchanged reference drawn once per VIS panel", ...
    'CurveIdentityChecks',Identity,'UniqueSourceSeries',height(Summary), ...
    'PlottedSeries',nnz(Registry.ShowInPanel),'ResolutionDPI',O.Resolution, ...
    'AxesTicks',[0 0.5 1],'Style',S,'OutputFiles',files);
writeJSON(fullfile(out,'provenance.json'),P);
Path=files;SHA256=strings(size(files));
for k=1:numel(files),SHA256(k)=swir.hash_file(files(k));end
writetable(table(Path,SHA256),fullfile(out,'exported_file_hashes.csv'));
Report=struct('RunID',runID,'OutputFolder',out,'Files',files, ...
    'Legend',Legend,'CurveIdentityChecks',Identity,'Status',"complete");
fprintf('\nSeparate Figure S10 panels exported from locked run %s\n%s\n',runID,out);
disp(Legend(:,{'Panel','Component','Encoding','DisplayedAUC','ShowInPanel'}));
end

function S=figureStyle(O)
S=struct('WidthInches',3.8,'HeightInches',3.65,'FontName',char(O.FontName), ...
    'FontSize',11,'AxisLabelSize',12,'TitleSize',11.5,'PanelLetterSize',17, ...
    'Purple',[126 47 142]/255,'Red',[177 82 78]/255,'Green',[0 131 115]/255, ...
    'Blue',[36 106 165]/255,'Gray',[116 120 127]/255, ...
    'Ink',[53 53 53]/255,'Reference',[200 200 200]/255,'Grid',[230 230 230]/255, ...
    'JointLineWidth',2.5,'ComponentLineWidth',2.2,'PhotoLineWidth',1.8, ...
    'AxisLineWidth',1.2,'ReferenceLineWidth',0.9,'GridLineWidth',0.65, ...
    'AxesPosition',[0.205 0.165 0.725 0.75479452055],'PanelLetters',O.PanelLetters);
end

function R=conditionRegistry(S)
% Define conditions and styles, never hard-coded AUC values. There are 36
% legend/source-reference rows and 34 plotted series: C/D omit one duplicate
% encoded 850-nm curve each. Photography is repeated in all four panels.
N=36;Panel=strings(N,1);PanelTitle=Panel;Component=Panel;Encoding=Panel;
ConditionName=Panel;Metric=Panel;ColorHex=Panel;LineStyle=Panel;MATLABLineStyle=Panel;
LineWidth=zeros(N,1);PlotOrder=zeros(N,1);ShowInPanel=true(N,1);Note=Panel;RGB=zeros(N,3);
panels=["A","B","C","D"];
titles=["SWIR, no display stretch","SWIR, with display stretch", ...
    "VIS/NIR, no display stretch","VIS/NIR, with display stretch"];
families=["SWIR","SWIR","VISNIR","VISNIR"];
suffixes=["noStretch","historicalStretch","noStretch","historicalStretch"];
metrics=["BhattacharyyaRGB","BD_R","BD_G","BD_B"];
colors=[S.Purple;S.Red;S.Green;S.Blue];hex=["#7E2F8E","#B1524E","#008373","#246AA5"];
prefixes=["Raw","Encoded"];encodings=["Unencoded","Encoded"];
n=0;
for p=1:4
    if p<=2,components=["Joint RGB","1200 nm","1300 nm","1600 nm"];
    else,components=["Joint RGB","540 nm","650 nm","850 nm"];end
    for v=1:2
        for m=1:4
            n=n+1;Panel(n)=panels(p);PanelTitle(n)=titles(p);Component(n)=components(m);
            Encoding(n)=encodings(v);ConditionName(n)=prefixes(v)+"_"+families(p)+"_"+suffixes(p);
            Metric(n)=metrics(m);ColorHex(n)=hex(m);RGB(n,:)=colors(m,:);
            if v==1,LineStyle(n)="dashed";MATLABLineStyle(n)="--";
            else,LineStyle(n)="solid";MATLABLineStyle(n)="-";end
            if m==1,LineWidth(n)=S.JointLineWidth;PlotOrder(n)=7+v;
            else,LineWidth(n)=S.ComponentLineWidth;PlotOrder(n)=2*(m-1)+(v-1);end
            if p>=3&&m==4
                Note(n)="Unchanged 850 nm reference; drawn once using the raw-input series.";
                if v==2,ShowInPanel(n)=false;end
            end
        end
    end
    n=n+1;Panel(n)=panels(p);PanelTitle(n)=titles(p);Component(n)="Photography";
    Encoding(n)="Reference";ConditionName(n)="iPhone_RGB";Metric(n)="BhattacharyyaRGB";
    ColorHex(n)="#74787F";RGB(n,:)=S.Gray;LineStyle(n)="solid";MATLABLineStyle(n)="-";
    LineWidth(n)=S.PhotoLineWidth;PlotOrder(n)=1;
    Note(n)="The identical joint-RGB BD photography reference appears in all four panels.";
end
assert(n==N&&nnz(ShowInPanel)==34,'s10:Registry','Unexpected panel registry size.');
R=table(Panel,PanelTitle,Component,Encoding,ConditionName,Metric,ColorHex,LineStyle, ...
    MATLABLineStyle,RGB,LineWidth,PlotOrder,ShowInPanel,Note);
end

function [C,A,L,Identity]=selectSources(T,R)
reader="reader01";group="All";C=T.roc_curves;A=T.roc_summary;
needColumns(C,["ReaderID","ConditionName","Metric","Group","FPR","TPR","PointOrder"],'roc_curves');
needColumns(A,["ReaderID","ConditionName","Metric","Group","AUC","NSubjects", ...
    "NPre","NPost","Status","MeasurementSet"],'roc_summary');
keys=unique(seriesKeys(R),'stable');
assert(numel(keys)==33,'s10:Registry','Expected 33 unique source series.');
C=C(string(C.ReaderID)==reader&string(C.Group)==group&ismember(seriesKeys(C),keys),:);
A=A(string(A.ReaderID)==reader&string(A.Group)==group&ismember(seriesKeys(A),keys),:);
assert(height(A)==33&&numel(unique(seriesKeys(A)))==33, ...
    's10:Rows','Expected one summary for each of 33 BD source series.');
assert(all(string(A.Status)=="complete"),'s10:Incomplete','One or more ROC summaries are incomplete.');
assert(all(string(A.MeasurementSet)=="matched_pre_five_min_support"),'s10:Support', ...
    'S10 requires reviewed matched pre/five-minute support.');
assert(all(numericColumn(A.NSubjects)==24)&all(numericColumn(A.NPre)==24)& ...
    all(numericColumn(A.NPost)==24),'s10:Cohort','Every condition must include all 24 participants at both time points.');
for key=keys'
    a=A(seriesKeys(A)==key,:);c=C(seriesKeys(C)==key,:);
    assert(height(a)==1&&height(c)>=2,'s10:Keys','Missing/duplicate ROC series: %s.',key);
    order=numericColumn(c.PointOrder);[order,ix]=sort(order);c=c(ix,:);
    assert(numel(unique(order))==height(c),'s10:Order','Duplicate ROC point order.');
    x=numericColumn(c.FPR);y=numericColumn(c.TPR);
    assert(all(isfinite(x))&&all(isfinite(y))&&all(x>=0&x<=1)&&all(y>=0&y<=1), ...
        's10:ROC','ROC coordinates must be finite and within [0,1].');
    assert(all(diff(x)>=-1e-12)&&all(diff(y)>=-1e-12)&& ...
        abs(x(1))+abs(y(1))<1e-10&&abs(x(end)-1)+abs(y(end)-1)<1e-10, ...
        's10:ROC','ROC coordinates are not ordered from (0,0) to (1,1).');
    assert(abs(trapz(x,y)-numericColumn(a.AUC))<1e-10,'s10:AUC', ...
        'Saved ROC coordinates disagree with the saved AUC for %s.',key);
end

% A shared 850-nm input does not alone prove identical saved ROC coordinates.
% Verify the coordinates before omitting either encoded duplicate.
Identity=struct();
suffixes=["noStretch","historicalStretch"];
for k=1:2
    a=curveXY(C,"Raw_VISNIR_"+suffixes(k),"BD_B");
    b=curveXY(C,"Encoded_VISNIR_"+suffixes(k),"BD_B");
    same=isequal(a,b);
    assert(same,'s10:VIS850Identity', ...
        'Raw/encoded 850-nm ROC coordinates differ for %s; do not silently omit a curve.',suffixes(k));
    Identity.("VIS850_"+suffixes(k))=same;
end
Identity.PanelCJointRawEncodedCurvesIdentical=isequal( ...
    curveXY(C,"Raw_VISNIR_noStretch","BhattacharyyaRGB"), ...
    curveXY(C,"Encoded_VISNIR_noStretch","BhattacharyyaRGB"));
% Coincident curves are rendered at their actual locations, without offsets.

L=R(:,{'Panel','PanelTitle','Component','Encoding','ConditionName','Metric', ...
    'ColorHex','LineStyle','LineWidth','PlotOrder','ShowInPanel','Note'});
L.AUC=nan(height(L),1);L.DisplayedAUC=strings(height(L),1);
for k=1:height(L)
    a=A(string(A.ConditionName)==L.ConditionName(k)&string(A.Metric)==L.Metric(k),:);
    L.AUC(k)=numericColumn(a.AUC);
    if L.ShowInPanel(k),L.DisplayedAUC(k)=string(sprintf('%.3f',L.AUC(k)));
    else,L.DisplayedAUC(k)="-";end
end
L.NSubjects=repmat(24,height(L),1);L.ReaderID=repmat(reader,height(L),1);L.Group=repmat(group,height(L),1);
end

function k=seriesKeys(T)
k=string(T.ConditionName)+"|"+string(T.Metric);k=k(:);
end

function xy=curveXY(C,condition,metric)
c=C(string(C.ConditionName)==condition&string(C.Metric)==metric,:);
assert(height(c)>=2,'s10:Curve','Missing ROC coordinates: %s / %s.',condition,metric);
[~,ix]=sort(numericColumn(c.PointOrder));c=c(ix,:);
xy=[numericColumn(c.FPR),numericColumn(c.TPR)];
end

function f=drawPanel(C,R,S)
f=figure('Visible','off','Color','w','Units','inches', ...
    'Position',[1 1 S.WidthInches S.HeightInches],'Renderer','painters', ...
    'InvertHardcopy','off','PaperUnits','inches', ...
    'PaperPosition',[0 0 S.WidthInches S.HeightInches], ...
    'PaperSize',[S.WidthInches S.HeightInches],'PaperPositionMode','manual');
ax=axes(f,'Units','normalized','Position',S.AxesPosition);hold(ax,'on');
set(ax,'FontName',S.FontName,'FontSize',S.FontSize,'LineWidth',S.AxisLineWidth, ...
    'XColor',S.Ink,'YColor',S.Ink,'Box','off','TickDir','out','TickLength',[0.018 0.018], ...
    'XLim',[0 1],'YLim',[0 1],'XTick',[0 0.5 1],'YTick',[0 0.5 1], ...
    'XTickLabel',{'0','0.5','1'},'YTickLabel',{'0','0.5','1'}, ...
    'XMinorTick','off','YMinorTick','off','XMinorGrid','off','YMinorGrid','off', ...
    'XGrid','off','YGrid','off','Layer','bottom','Color','w');
for tick=[0 0.5 1]
    plot(ax,[0 1],[tick tick],'-','Color',S.Grid,'LineWidth',S.GridLineWidth);
    plot(ax,[tick tick],[0 1],'-','Color',S.Grid,'LineWidth',S.GridLineWidth);
end
plot(ax,[0 1],[0 1],':','Color',S.Reference,'LineWidth',S.ReferenceLineWidth);
R=sortrows(R,'PlotOrder');
for k=1:height(R)
    xy=curveXY(C,R.ConditionName(k),R.Metric(k));
    plot(ax,xy(:,1),xy(:,2),char(R.MATLABLineStyle(k)), ...
        'Color',R.RGB(k,:),'LineWidth',R.LineWidth(k),'Clipping','off');
end
xlabel(ax,'False-positive rate','FontWeight','bold','FontSize',S.AxisLabelSize);
ylabel(ax,'Sensitivity','FontWeight','bold','FontSize',S.AxisLabelSize);
title(ax,char(R.PanelTitle(1)),'Interpreter','none','FontSize',S.TitleSize,'FontWeight','bold');
if S.PanelLetters
    annotation(f,'textbox',[0.035 0.91 0.10 0.075],'String',char(R.Panel(1)), ...
        'EdgeColor','none','Margin',0,'FontName',S.FontName, ...
        'FontSize',S.PanelLetterSize,'FontWeight','bold','Color',S.Ink);
end
% No legend, swatches, or AUC annotations are placed in any panel.
end

function files=savePanel(f,out,base,resolution)
drawnow;base=fullfile(out,string(base));
print(f,char(base+".png"),'-dpng',sprintf('-r%d',round(resolution)));
print(f,char(base+".pdf"),'-dpdf','-painters');
print(f,char(base+".svg"),'-dsvg','-painters');
savefig(f,char(base+".fig"));
files=base+[".png";".pdf";".svg";".fig"];
assert(all(isfile(files)),'s10:Export','One or more panel files were not written.');
end

function needColumns(T,names,label)
missing=names(~ismember(names,string(T.Properties.VariableNames)));
assert(isempty(missing),'s10:Columns','%s is missing columns: %s',label,strjoin(missing,', '));
end

function x=numericColumn(v)
if isnumeric(v)||islogical(v),x=double(v);else,x=str2double(string(v));end
x=x(:);
end

function writeJSON(path,value)
fid=fopen(char(path),'w','n','UTF-8');assert(fid>=0,'s10:Write','Cannot write %s.',path);
c=onCleanup(@()fclose(fid));fprintf(fid,'%s\n',jsonencode(value,'PrettyPrint',true));clear c
end

function closeIfOpen(f)
if isgraphics(f),close(f);end
end
