function Report = export_figure_s08_panels_v1(projectRoot,runID,varargin)
%EXPORT_FIGURE_S08_PANELS_V1 Export separate manuscript-ready S8 A, B and C.
% INPUTS
%   projectRoot : consolidated SWIR_MSI_Project folder.
%   runID       : completed, locked run, e.g.
%                 "pure_v1_20261206_040628_b716861c".
%   This function reads the locked roc_curves.csv, roc_summary.csv and
%   pigmentation_groups.csv. It does not calculate new measurements or tests.
%
% OUTPUTS
%   Each panel: PNG (600 dpi by default), vector PDF/SVG, editable MATLAB FIG.
%   Selected source tables, the displayed C values, hashes, and provenance.
%   Each invocation creates a new output directory under the run's figures.
%
% OPTIONS
%   'Resolution',600       raster export dpi, minimum 300
%   'OutputFolder',""       optional NEW or empty output directory
%   'FontName','Arial'      publication font
%   'PanelLetters',true     false omits the A/B/C panel letters
%
% Keep this package beside SWIR_MSI_Project, outside its code directory, so
% figure styling does not change the processing code hash of a locked run.

ip=inputParser;
addParameter(ip,'Resolution',600,@(x)isnumeric(x)&&isscalar(x)&&isfinite(x)&&x>=300);
addParameter(ip,'OutputFolder',"",@(x)ischar(x)||(isstring(x)&&isscalar(x)));
addParameter(ip,'FontName','Arial',@(x)ischar(x)||(isstring(x)&&isscalar(x)));
addParameter(ip,'PanelLetters',true,@(x)islogical(x)&&isscalar(x));
parse(ip,varargin{:}); O=ip.Results;
assert(nargin>=2,'s8:Inputs','Specify projectRoot and the locked runID.');
projectRoot=string(projectRoot); runID=string(runID);
assert(isscalar(projectRoot)&&isfolder(projectRoot),'s8:Project','Project folder not found.');
assert(isscalar(runID)&&strlength(runID)>0,'s8:RunID','Specify one run ID.');
assert(isfile(fullfile(projectRoot,'startup_swir.m')),'s8:Project', ...
    'Choose SWIR_MSI_Project, the folder containing startup_swir.m.');
addpath(char(projectRoot),'-begin');
projectRoot=startup_swir(projectRoot);

% 1. Verify the locked input identities and hashes using the core pipeline.
required=["roc_curves.csv","roc_summary.csv","pigmentation_groups.csv"];
X=swir.figure_context(projectRoot,runID,'Figure_S08',required);
assert(string(X.Run.ID)==runID,'s8:RunID','Loaded a different run.');
assert(string(X.Run.Config.PrimaryReader)=="reader01",'s8:Reader', ...
    'This manuscript figure is defined for primary reader01.');
[Curves,Summary,Groups,Display]=selectSources(X.Tables);

% 2. Create a new export directory, leaving all locked tables untouched.
out=string(O.OutputFolder);
if strlength(out)==0
    tag=string(datetime('now','Format','yyyyMMdd_HHmmss'));
    token=erase(string(char(java.util.UUID.randomUUID())),'-');
    out=fullfile(X.Run.FigureRoot,"Figure_S08_separate_v1_"+tag+"_"+extractBefore(token,9));
end
if isfolder(out)
    d=dir(char(out)); d=d(~ismember({d.name},{'.','..'}));
    assert(isempty(d),'s8:OutputExists','Choose a new or empty output folder: %s',out);
else
    [ok,msg]=mkdir(char(out)); assert(ok,'s8:Output','%s',msg);
end
sourceOut=fullfile(out,'source_data'); mkdir(char(sourceOut));
writetable(Curves,fullfile(sourceOut,'roc_curves.csv'));
writetable(Summary,fullfile(sourceOut,'roc_summary.csv'));
writetable(Groups,fullfile(sourceOut,'pigmentation_groups.csv'));
writetable(Display,fullfile(sourceOut,'panel_C_display_values.csv'));

% 3. Draw each panel on its own canvas with compact, consistent styling.
S=style(O);
files=strings(0,1);
for k=1:2
    group=["DPS","LPS"]; letter=["A","B"];
    f=drawROC(Curves,Summary,group(k),letter(k),S);
    cleaner=onCleanup(@()closeIfOpen(f));
    files=[files;savePanel(f,out,"Figure_S8"+letter(k),O.Resolution)]; %#ok<AGROW>
    clear cleaner
end
f=drawContrast(Display,S); cleaner=onCleanup(@()closeIfOpen(f));
files=[files;savePanel(f,out,'Figure_S8C',O.Resolution)];
clear cleaner

% 4. Record exactly which locked tables and rendering code were used.
CodePath=string(mfilename('fullpath'))+".m";
Provenance=struct('Exporter','export_figure_s08_panels_v1', ...
    'RunID',runID,'ReaderID',"reader01",'LockedRoot',string(X.Run.LockedRoot), ...
    'LockSHA256',swir.hash_file(fullfile(X.Run.LockedRoot,'LOCK.json')), ...
    'FigureCodeFile',CodePath,'FigureCodeSHA256',swir.hash_file(CodePath), ...
    'CreatedUTC',string(datetime('now','TimeZone','UTC','Format',"yyyy-MM-dd'T'HH:mm:ss.SSS'Z'")), ...
    'ResolutionDPI',O.Resolution,'SourceFiles',X.SourceFiles,'SourceSHA256',X.SourceHashes, ...
    'RocMetric',"DeltaE_CIE76",'RocMeasurementSet',"matched_pre_five_min_support", ...
    'PanelCDirection',"DPS minus LPS",'PanelCInterval',"pointwise 95% Welch CI", ...
    'ROCLineRule',"Saved FPR/TPR points joined in PointOrder; no smoothing", ...
    'AxesTicksROC',[0 0.5 1],'Style',S,'OutputFiles',files);
writeJSON(fullfile(out,'provenance.json'),Provenance);
Path=files; SHA256=strings(size(files));
for k=1:numel(files), SHA256(k)=swir.hash_file(files(k)); end
writetable(table(Path,SHA256),fullfile(out,'exported_file_hashes.csv'));
Report=struct('RunID',runID,'OutputFolder',out,'Files',files, ...
    'AUC',Summary,'PanelC',Display,'Status',"complete");
fprintf('\nSeparate Figure S8 panels exported from locked run %s\n%s\n',runID,out);
disp(Summary(:,{'Group','ConditionName','NSubjects','AUC'}));
disp(Display(:,{'Outcome','DisplayEstimate','DisplayCIL','DisplayCIU'}));
end

function [C,A,G,D]=selectSources(T)
% Select exact manuscript conditions; never average readers or modalities.
reader="reader01"; metric="DeltaE_CIE76";
conditions=["Encoded_SWIR_historicalStretch","iPhone_RGB"];
groups=["DPS","LPS"];
C=T.roc_curves; A=T.roc_summary; G=T.pigmentation_groups;
needColumns(C,["ReaderID","ConditionName","Metric","Group","FPR","TPR","PointOrder"],'roc_curves');
needColumns(A,["ReaderID","ConditionName","Metric","Group","NSubjects","NPre","NPost", ...
    "AUC","Status","MeasurementSet"],'roc_summary');
needColumns(G,["ReaderID","ConditionName","Metric","Outcome","Direction","GroupA","GroupB", ...
    "N_A","N_B","MeanDifference_AminusB","CIL","CIU","Status"],'pigmentation_groups');
C=C(string(C.ReaderID)==reader & string(C.Metric)==metric & ...
    ismember(string(C.ConditionName),conditions) & ismember(string(C.Group),groups),:);
A=A(string(A.ReaderID)==reader & string(A.Metric)==metric & ...
    ismember(string(A.ConditionName),conditions) & ismember(string(A.Group),groups),:);
G=G(string(G.ReaderID)==reader & string(G.Metric)==metric & ...
    ((string(G.ConditionName)==conditions(1)&string(G.Outcome)=="condition") | ...
    (string(G.ConditionName)==conditions(1)+"_minus_iPhone_RGB"&string(G.Outcome)=="SWIR_photo_gain")),:);
assert(height(A)==4&&height(G)==2,'s8:Rows','Expected four ROC summaries and two group contrasts.');
assert(all(string(A.Status)=="complete")&&all(string(G.Status)=="complete"), ...
    's8:Incomplete','Required source rows are not complete.');
assert(all(string(A.MeasurementSet)=="matched_pre_five_min_support"), ...
    's8:Support','ROC input must use the reviewed matched pre/five-minute support.');
assert(all(numericColumn(A.NSubjects)==12)&all(numericColumn(A.NPre)==12)& ...
    all(numericColumn(A.NPost)==12),'s8:Cohort','Each ROC subgroup must contain 12 participants at each time point.');
assert(all(numericColumn(G.N_A)==12)&all(numericColumn(G.N_B)==12), ...
    's8:Cohort','Panel C requires 12 participants in each pigmentation group.');
for group=groups
    for condition=conditions
        a=A(string(A.Group)==group&string(A.ConditionName)==condition,:);
        c=C(string(C.Group)==group&string(C.ConditionName)==condition,:);
        assert(height(a)==1&&height(c)>=2,'s8:Keys','Missing/duplicate ROC series: %s / %s.',group,condition);
        order=numericColumn(c.PointOrder); [order,ix]=sort(order); c=c(ix,:);
        assert(numel(unique(order))==height(c),'s8:Order','Duplicate ROC point order.');
        x=numericColumn(c.FPR);y=numericColumn(c.TPR);
        assert(all(isfinite(x))&&all(isfinite(y))&&all(x>=0&x<=1)&&all(y>=0&y<=1), ...
            's8:ROC','ROC coordinates must be finite and within [0,1].');
        assert(all(diff(x)>=-1e-12)&&all(diff(y)>=-1e-12)&& ...
            abs(x(1))+abs(y(1))<1e-10&&abs(x(end)-1)+abs(y(end)-1)<1e-10, ...
            's8:ROC','ROC coordinates are not ordered from (0,0) to (1,1).');
        assert(abs(trapz(x,y)-numericColumn(a.AUC))<1e-10,'s8:AUC', ...
            'Saved curve does not match its saved AUC: %s / %s.',group,condition);
    end
end

% Convert the table's direction explicitly. C uses Welch CIL/CIU, not the
% separate bootstrap columns. Reversing a contrast reverses endpoint order.
ix=zeros(2,1); outcomes=["condition","SWIR_photo_gain"];
for k=1:2
    j=find(string(G.Outcome)==outcomes(k)); assert(isscalar(j),'s8:Groups','Nonunique group outcome.'); ix(k)=j;
end
G=G(ix,:);D=G;
D.DisplayDirection=repmat("DPS minus LPS",2,1);
D.DisplayEstimate=numericColumn(G.MeanDifference_AminusB);
D.DisplayCIL=numericColumn(G.CIL);D.DisplayCIU=numericColumn(G.CIU);
for k=1:2
    direction=string(G.Direction(k));ga=string(G.GroupA(k));gb=string(G.GroupB(k));
    if direction=="LPS minus DPS"&&ga=="LPS"&&gb=="DPS"
        D.DisplayEstimate(k)=-numericColumn(G.MeanDifference_AminusB(k));
        D.DisplayCIL(k)=-numericColumn(G.CIU(k));D.DisplayCIU(k)=-numericColumn(G.CIL(k));
    elseif ~(direction=="DPS minus LPS"&&ga=="DPS"&&gb=="LPS")
        error('s8:Direction','Unrecognized group contrast direction; refusing to guess.');
    end
end
assert(all(isfinite([D.DisplayEstimate;D.DisplayCIL;D.DisplayCIU]))&& ...
    all(D.DisplayCIL<=D.DisplayEstimate&D.DisplayEstimate<=D.DisplayCIU), ...
    's8:Interval','Invalid group estimate or confidence interval.');
end

function S=style(O)
S=struct('WidthInches',3.8,'HeightInches',3.65,'FontName',char(O.FontName), ...
    'FontSize',11,'AxisLabelSize',12,'TitleSize',11.5,'PanelLetterSize',17, ...
    'Purple',[126 47 142]/255,'Gray',[116 120 127]/255, ...
    'Ink',[53 53 53]/255,'Reference',[200 200 200]/255, ...
    'SWIRLineWidth',2.5,'PhotoLineWidth',2.15,'AxisLineWidth',1.2, ...
    'ReferenceLineWidth',0.9,'PanelLetters',O.PanelLetters);
end

function f=newCanvas(S)
f=figure('Visible','off','Color','w','Units','inches', ...
    'Position',[1 1 S.WidthInches S.HeightInches],'Renderer','painters', ...
    'InvertHardcopy','off','PaperUnits','inches', ...
    'PaperPosition',[0 0 S.WidthInches S.HeightInches], ...
    'PaperSize',[S.WidthInches S.HeightInches],'PaperPositionMode','manual');
end

function f=drawROC(C,A,group,letter,S)
f=newCanvas(S);
ax=axes(f,'Units','normalized','Position',[0.205 0.165 0.725 0.75479452055]);
hold(ax,'on'); styleAxes(ax,S);
plot(ax,[0 1],[0 1],':','Color',S.Reference,'LineWidth',S.ReferenceLineWidth);
conditions=["Encoded_SWIR_historicalStretch","iPhone_RGB"];
colors=[S.Purple;S.Gray]; widths=[S.SWIRLineWidth,S.PhotoLineWidth];
values=zeros(2,1);
for k=1:2
    c=C(string(C.Group)==group&string(C.ConditionName)==conditions(k),:);
    [~,ix]=sort(numericColumn(c.PointOrder));c=c(ix,:);
    plot(ax,numericColumn(c.FPR),numericColumn(c.TPR),'Color',colors(k,:), ...
        'LineWidth',widths(k),'Clipping','off');
    a=A(string(A.Group)==group&string(A.ConditionName)==conditions(k),:);
    values(k)=numericColumn(a.AUC);
end
set(ax,'XLim',[0 1],'YLim',[0 1],'XTick',[0 0.5 1],'YTick',[0 0.5 1], ...
    'XTickLabel',{'0','0.5','1'},'YTickLabel',{'0','0.5','1'}, ...
    'XMinorTick','off','YMinorTick','off');
xlabel(ax,'False-positive rate','FontWeight','bold','FontSize',S.AxisLabelSize);
ylabel(ax,'Sensitivity','FontWeight','bold','FontSize',S.AxisLabelSize);
if group=="DPS",titleText='ITA < 10^{\circ} (n = 12, Darker)';
else,titleText='ITA \geq 10^{\circ} (n = 12, Lighter)';end
title(ax,titleText,'Interpreter','tex','FontSize',S.TitleSize,'FontWeight','bold');

% Compact in-panel legend, with the AUC values in a separate aligned column.
text(ax,0.93,0.245,'AUC','Units','normalized','HorizontalAlignment','right', ...
    'VerticalAlignment','middle','FontName',S.FontName,'FontSize',10.5, ...
    'FontWeight','bold','Color',S.Ink);
plot(ax,[0.785 0.93],[0.222 0.222],'Color',S.Ink,'LineWidth',0.7);
labels={'Encoded SWIR','Photography'}; yy=[0.164,0.077];
for k=1:2
    plot(ax,[0.245 0.31],[yy(k) yy(k)],'Color',colors(k,:),'LineWidth',2.5);
    text(ax,0.325,yy(k),labels{k},'Units','normalized','VerticalAlignment','middle', ...
        'FontName',S.FontName,'FontSize',10,'Interpreter','none','Color',S.Ink);
    text(ax,0.93,yy(k),sprintf('%.3f',values(k)),'Units','normalized', ...
        'HorizontalAlignment','right','VerticalAlignment','middle', ...
        'FontName',S.FontName,'FontSize',10,'Color',S.Ink);
end
panelLetter(f,letter,S);
end

function f=drawContrast(D,S)
f=newCanvas(S);
ax=axes(f,'Units','normalized','Position',[0.095 0.165 0.865 0.75479452055]);
hold(ax,'on');styleAxes(ax,S);
set(ax,'XLim',[-20 10],'YLim',[-0.12 1.6],'XTick',[-20 -10 0 10], ...
    'YTick',[],'YColor','none','XMinorTick','off');
xline(ax,0,':','Color',S.Reference,'LineWidth',S.ReferenceLineWidth);
labels={'$\overline{\Delta E}_{\mathrm{SWIR,darker}}-\overline{\Delta E}_{\mathrm{SWIR,lighter}}$', ...
    '$\overline{\Delta E}_{\mathrm{SWIR-photo,darker}}-\overline{\Delta E}_{\mathrm{SWIR-photo,lighter}}$'};
yy=[1.2,0.4];colors=[S.Purple;S.Gray];
for k=1:2
    e=D.DisplayEstimate(k);lo=D.DisplayCIL(k);hi=D.DisplayCIU(k);y=yy(k);
    plot(ax,[lo hi],[y y],'-','Color',colors(k,:),'LineWidth',1.8);
    plot(ax,[lo lo],[y-0.035 y+0.035],'-','Color',colors(k,:),'LineWidth',1.2);
    plot(ax,[hi hi],[y-0.035 y+0.035],'-','Color',colors(k,:),'LineWidth',1.2);
    plot(ax,e,y,'o','Color',colors(k,:),'MarkerFaceColor',colors(k,:), ...
        'MarkerSize',4.5,'LineWidth',1.2);
    text(ax,-19.2,y+0.17,labels{k},'FontName',S.FontName,'FontSize',10.1, ...
        'Interpreter','latex','Color',S.Ink,'VerticalAlignment','middle');
    numberLabel=strrep(sprintf('%.2f [%.2f, %.2f]',e,lo,hi),'-',char(8722));
    text(ax,-19.2,y-0.17,numberLabel, ...
        'FontName',S.FontName,'FontSize',S.FontSize,'Interpreter','none', ...
        'VerticalAlignment','middle','Color',S.Ink);
end
xlabel(ax,'Darker − lighter (\DeltaE)','Interpreter','tex', ...
    'FontWeight','bold','FontSize',S.AxisLabelSize);
panelLetter(f,'C',S);
end

function styleAxes(ax,S)
set(ax,'FontName',S.FontName,'FontSize',S.FontSize,'LineWidth',S.AxisLineWidth, ...
    'XColor',S.Ink,'YColor',S.Ink,'Box','off','TickDir','out','TickLength',[0.018 0.018], ...
    'XGrid','off','YGrid','off','Layer','bottom','Color','w');
end

function panelLetter(f,letter,S)
if S.PanelLetters
    annotation(f,'textbox',[0.035 0.91 0.10 0.075],'String',char(letter), ...
        'EdgeColor','none','Margin',0,'FontName',S.FontName, ...
        'FontSize',S.PanelLetterSize,'FontWeight','bold','Color',S.Ink);
end
end

function files=savePanel(f,out,base,resolution)
drawnow;
base=fullfile(out,string(base));
print(f,char(base+".png"),'-dpng',sprintf('-r%d',round(resolution)));
print(f,char(base+".pdf"),'-dpdf','-painters');
print(f,char(base+".svg"),'-dsvg','-painters');
savefig(f,char(base+".fig"));
files=base+[".png";".pdf";".svg";".fig"];
assert(all(isfile(files)),'s8:Export','One or more panel files were not written.');
end

function needColumns(T,names,label)
missing=names(~ismember(names,string(T.Properties.VariableNames)));
assert(isempty(missing),'s8:Columns','%s is missing columns: %s',label,strjoin(missing,', '));
end

function x=numericColumn(v)
if isnumeric(v)||islogical(v),x=double(v);else,x=str2double(string(v));end
x=x(:);
end

function writeJSON(path,value)
fid=fopen(char(path),'w','n','UTF-8');
assert(fid>=0,'s8:Write','Cannot write %s.',path);
c=onCleanup(@()fclose(fid));
fprintf(fid,'%s\n',jsonencode(value,'PrettyPrint',true));
clear c
end

function closeIfOpen(f)
if isgraphics(f),close(f);end
end
