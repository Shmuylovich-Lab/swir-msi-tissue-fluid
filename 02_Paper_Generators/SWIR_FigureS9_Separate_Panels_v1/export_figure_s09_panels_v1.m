function Report = export_figure_s09_panels_v1(projectRoot,runID,varargin)
%EXPORT_FIGURE_S09_PANELS_V1 Separate S9 A/B plots, without legends.
% INPUTS: consolidated projectRoot and the ID of a completed locked run.
%   Example: "pure_v1_20261206_040628_b716861c".
% OUTPUTS: two 600-dpi PNGs, vector PDF/SVGs, editable MATLAB FIGs, selected
%   source CSVs, exact/rounded AUC and line-style tables, and provenance.
%   A = no display stretch. B = with display stretch. Each panel uses the
%   same 24 participants, Reader 1, and matched pre/five-minute ROI support.
%
% The code reads verified locked ROC tables; it never reruns statistics.
% Keep this package beside SWIR_MSI_Project, outside its hashed code tree.
% Options: 'Resolution',600; 'PanelLetters',true; 'FontName','Arial';
%          'OutputFolder',"" (empty = create a unique new run figure folder).

assert(nargin>=2,'s9:Inputs','Specify projectRoot and the locked runID.');
ip=inputParser;
addParameter(ip,'Resolution',600,@(x)isnumeric(x)&&isscalar(x)&&isfinite(x)&&x>=300);
addParameter(ip,'PanelLetters',true,@(x)islogical(x)&&isscalar(x));
addParameter(ip,'FontName','Arial',@(x)ischar(x)||(isstring(x)&&isscalar(x)));
addParameter(ip,'OutputFolder',"",@(x)ischar(x)||(isstring(x)&&isscalar(x)));
parse(ip,varargin{:});O=ip.Results;
projectRoot=string(projectRoot);runID=string(runID);
assert(isscalar(projectRoot)&&isfolder(projectRoot),'s9:Project','Project folder not found.');
assert(isscalar(runID)&&strlength(runID)>0,'s9:RunID','Specify one run ID.');
assert(isfile(fullfile(projectRoot,'startup_swir.m')),'s9:Project', ...
    'Choose SWIR_MSI_Project, the folder containing startup_swir.m.');
addpath(char(projectRoot),'-begin');projectRoot=startup_swir(projectRoot);

% 1. Verify table hashes against the locked run, then select manuscript rows.
X=swir.figure_context(projectRoot,runID,'Figure_S09',["roc_curves.csv","roc_summary.csv"]);
assert(string(X.Run.ID)==runID,'s9:RunID','Loaded a different run.');
assert(string(X.Run.Config.PrimaryReader)=="reader01",'s9:Reader', ...
    'This manuscript figure is defined for primary reader01.');
S=figureStyle(O); Registry=conditionRegistry(S);
[Curves,Summary,Legend]=selectSources(X.Tables,Registry);

% 2. Prepare a new export folder and preserve selected source values.
out=string(O.OutputFolder);
if strlength(out)==0
    tag=string(datetime('now','Format','yyyyMMdd_HHmmss'));
    token=erase(string(char(java.util.UUID.randomUUID())),'-');
    out=fullfile(X.Run.FigureRoot,"Figure_S09_separate_v1_"+tag+"_"+extractBefore(token,9));
end
if isfolder(out)
    d=dir(char(out));d=d(~ismember({d.name},{'.','..'}));
    assert(isempty(d),'s9:OutputExists','Choose a new or empty output folder: %s',out);
else
    [ok,msg]=mkdir(char(out));assert(ok,'s9:Output','%s',msg);
end
sourceOut=fullfile(out,'source_data');mkdir(char(sourceOut));
writetable(Curves,fullfile(sourceOut,'roc_curves.csv'));
writetable(Summary,fullfile(sourceOut,'roc_summary.csv'));
writetable(Legend,fullfile(sourceOut,'legend_values.csv'));

% 3. Export one square ROC panel at a time. Legends are intentionally omitted.
files=strings(0,1);
for panel=["A","B"]
    f=drawPanel(Curves,Registry(Registry.Panel==panel,:),S);
    cleaner=onCleanup(@()closeIfOpen(f));
    files=[files;savePanel(f,out,"Figure_S9"+panel,O.Resolution)]; %#ok<AGROW>
    clear cleaner
end

% 4. Record numerical and rendering provenance separately from run analysis.
codePath=string(mfilename('fullpath'))+".m";
P=struct('Exporter','export_figure_s09_panels_v1','RunID',runID, ...
    'ReaderID',"reader01",'Group',"All",'NSubjects',24, ...
    'LockedRoot',string(X.Run.LockedRoot), ...
    'LockSHA256',swir.hash_file(fullfile(X.Run.LockedRoot,'LOCK.json')), ...
    'FigureCodeFile',codePath,'FigureCodeSHA256',swir.hash_file(codePath), ...
    'CreatedUTC',string(datetime('now','TimeZone','UTC','Format',"yyyy-MM-dd'T'HH:mm:ss.SSS'Z'")), ...
    'SourceFiles',X.SourceFiles,'SourceSHA256',X.SourceHashes, ...
    'Metric',"DeltaE_CIE76",'MeasurementSet',"matched_pre_five_min_support", ...
    'CurveRule',"Saved FPR/TPR joined in PointOrder; no smoothing or resampling", ...
    'LegendPolicy',"No legend or AUC annotations in panel files; see source_data/legend_values.csv", ...
    'ResolutionDPI',O.Resolution,'AxesTicks',[0 0.5 1],'Style',S,'OutputFiles',files);
writeJSON(fullfile(out,'provenance.json'),P);
Path=files;SHA256=strings(size(files));
for k=1:numel(files),SHA256(k)=swir.hash_file(files(k));end
writetable(table(Path,SHA256),fullfile(out,'exported_file_hashes.csv'));
Report=struct('RunID',runID,'OutputFolder',out,'Files',files,'Legend',Legend,'Status',"complete");
fprintf('\nSeparate Figure S9 panels exported from locked run %s\n%s\n',runID,out);
disp(Legend(:,{'Panel','Label','LineStyle','ColorHex','DisplayedAUC'}));
end

function S=figureStyle(O)
S=struct('WidthInches',3.8,'HeightInches',3.65,'FontName',char(O.FontName), ...
    'FontSize',11,'AxisLabelSize',12,'TitleSize',11.5,'PanelLetterSize',17, ...
    'Purple',[126 47 142]/255,'Orange',[197 106 12]/255,'Gray',[116 120 127]/255, ...
    'Ink',[53 53 53]/255,'Reference',[200 200 200]/255,'Grid',[230 230 230]/255, ...
    'SWIRLineWidth',2.5,'VISLineWidth',2.2,'PhotoLineWidth',2.2, ...
    'AxisLineWidth',1.2,'ReferenceLineWidth',0.9,'GridLineWidth',0.65, ...
    'AxesPosition',[0.205 0.165 0.725 0.75479452055],'PanelLetters',O.PanelLetters);
end

function R=conditionRegistry(S)
% This registry also supplies the manual-legend lookup table; photography is
% deliberately repeated in each panel, with the same saved ROC/AUC values.
Panel=[repmat("A",5,1);repmat("B",5,1)];
PanelTitle=[repmat("No display stretch",5,1);repmat("With display stretch",5,1)];
LegendOrder=repmat((1:5)',2,1);
Label=repmat(["Encoded SWIR";"Unencoded SWIR";"Encoded VIS/NIR";"Unencoded VIS/NIR";"Photography"],2,1);
ConditionName=["Encoded_SWIR_noStretch";"Raw_SWIR_noStretch"; ...
    "Encoded_VISNIR_noStretch";"Raw_VISNIR_noStretch";"iPhone_RGB"; ...
    "Encoded_SWIR_historicalStretch";"Raw_SWIR_historicalStretch"; ...
    "Encoded_VISNIR_historicalStretch";"Raw_VISNIR_historicalStretch";"iPhone_RGB"];
ColorHex=repmat(["#7E2F8E";"#7E2F8E";"#C56A0C";"#C56A0C";"#74787F"],2,1);
LineStyle=repmat(["solid";"dashed";"solid";"dashed";"solid"],2,1);
MATLABLineStyle=repmat(["-";"--";"-";"--";"-"],2,1);
RGB=repmat([S.Purple;S.Purple;S.Orange;S.Orange;S.Gray],2,1);
LineWidth=repmat([S.SWIRLineWidth;S.SWIRLineWidth;S.VISLineWidth;S.VISLineWidth;S.PhotoLineWidth],2,1);
R=table(Panel,PanelTitle,LegendOrder,Label,ConditionName,ColorHex,LineStyle,MATLABLineStyle,RGB,LineWidth);
end

function [C,A,L]=selectSources(T,R)
reader="reader01";metric="DeltaE_CIE76";group="All";
C=T.roc_curves;A=T.roc_summary;
needColumns(C,["ReaderID","ConditionName","Metric","Group","FPR","TPR","PointOrder"],'roc_curves');
needColumns(A,["ReaderID","ConditionName","Metric","Group","AUC","NSubjects", ...
    "NPre","NPost","Status","MeasurementSet"],'roc_summary');
conditions=unique(R.ConditionName,'stable');
C=C(string(C.ReaderID)==reader&string(C.Metric)==metric&string(C.Group)==group& ...
    ismember(string(C.ConditionName),conditions),:);
A=A(string(A.ReaderID)==reader&string(A.Metric)==metric&string(A.Group)==group& ...
    ismember(string(A.ConditionName),conditions),:);
assert(height(A)==9,'s9:Rows','Expected one summary for each of the nine imaging conditions.');
assert(all(string(A.Status)=="complete"),'s9:Incomplete','One or more ROC summaries are incomplete.');
assert(all(string(A.MeasurementSet)=="matched_pre_five_min_support"),'s9:Support', ...
    'S9 requires reviewed matched pre/five-minute support.');
assert(all(numericColumn(A.NSubjects)==24)&all(numericColumn(A.NPre)==24)& ...
    all(numericColumn(A.NPost)==24),'s9:Cohort','Every condition must include all 24 participants at both time points.');
for condition=conditions'
    a=A(string(A.ConditionName)==condition,:);c=C(string(C.ConditionName)==condition,:);
    assert(height(a)==1&&height(c)>=2,'s9:Keys','Missing/duplicate ROC series: %s.',condition);
    order=numericColumn(c.PointOrder);[order,ix]=sort(order);c=c(ix,:);
    assert(numel(unique(order))==height(c),'s9:Order','Duplicate ROC point order.');
    x=numericColumn(c.FPR);y=numericColumn(c.TPR);
    assert(all(isfinite(x))&&all(isfinite(y))&&all(x>=0&x<=1)&&all(y>=0&y<=1), ...
        's9:ROC','ROC coordinates must be finite and within [0,1].');
    assert(all(diff(x)>=-1e-12)&&all(diff(y)>=-1e-12)&& ...
        abs(x(1))+abs(y(1))<1e-10&&abs(x(end)-1)+abs(y(end)-1)<1e-10, ...
        's9:ROC','ROC coordinates are not ordered from (0,0) to (1,1).');
    assert(abs(trapz(x,y)-numericColumn(a.AUC))<1e-10,'s9:AUC', ...
        'Saved curve does not match its saved AUC for %s.',condition);
end
L=R(:,{'Panel','PanelTitle','LegendOrder','Label','ConditionName','ColorHex','LineStyle'});
L.AUC=nan(height(L),1);L.DisplayedAUC=strings(height(L),1);
for k=1:height(L)
    a=A(string(A.ConditionName)==L.ConditionName(k),:);
    L.AUC(k)=numericColumn(a.AUC);L.DisplayedAUC(k)=string(sprintf('%.3f',L.AUC(k)));
end
L.NSubjects=repmat(24,height(L),1);L.ReaderID=repmat(reader,height(L),1);
L.Group=repmat(group,height(L),1);L.Metric=repmat(metric,height(L),1);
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
% Only the labelled major positions have grid lines. Manual lines keep the
% same faint thickness in older MATLAB exports and avoid quarter divisions.
for tick=[0 0.5 1]
    plot(ax,[0 1],[tick tick],'-','Color',S.Grid,'LineWidth',S.GridLineWidth);
    plot(ax,[tick tick],[0 1],'-','Color',S.Grid,'LineWidth',S.GridLineWidth);
end
plot(ax,[0 1],[0 1],':','Color',S.Reference,'LineWidth',S.ReferenceLineWidth);
% Draw the lower-discrimination comparators first and SWIR last, making the
% upper-left SWIR curves visible where series coincide near the boundaries.
for k=[5 4 3 2 1]
    c=C(string(C.ConditionName)==R.ConditionName(k),:);
    [~,ix]=sort(numericColumn(c.PointOrder));c=c(ix,:);
    plot(ax,numericColumn(c.FPR),numericColumn(c.TPR),char(R.MATLABLineStyle(k)), ...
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
% No legend, swatches, or AUC text is placed in either panel.
end

function files=savePanel(f,out,base,resolution)
drawnow;base=fullfile(out,string(base));
print(f,char(base+".png"),'-dpng',sprintf('-r%d',round(resolution)));
print(f,char(base+".pdf"),'-dpdf','-painters');
print(f,char(base+".svg"),'-dsvg','-painters');
savefig(f,char(base+".fig"));
files=base+[".png";".pdf";".svg";".fig"];
assert(all(isfile(files)),'s9:Export','One or more panel files were not written.');
end

function needColumns(T,names,label)
missing=names(~ismember(names,string(T.Properties.VariableNames)));
assert(isempty(missing),'s9:Columns','%s is missing columns: %s',label,strjoin(missing,', '));
end

function x=numericColumn(v)
if isnumeric(v)||islogical(v),x=double(v);else,x=str2double(string(v));end
x=x(:);
end

function writeJSON(path,value)
fid=fopen(char(path),'w','n','UTF-8');assert(fid>=0,'s9:Write','Cannot write %s.',path);
c=onCleanup(@()fclose(fid));fprintf(fid,'%s\n',jsonencode(value,'PrettyPrint',true));clear c
end

function closeIfOpen(f)
if isgraphics(f),close(f);end
end
