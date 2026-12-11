function Report = export_figure_s12_classic_v1(projectRoot,runID,varargin)
%EXPORT_FIGURE_S12_CLASSIC_V1 Current diagnostics in the original S12 style.
%   R=export_figure_s12_classic_v1(projectRoot,runID) reads the two LOCKED
%   diagnostic tables. It does not refit the regression or change statistics.
%   Zero-argument use requires a separately supplied verified S12 snapshot.
%
% Outputs: combined A-C and individual A/B/C, each as 600-dpi PNG, vector PDF
% and SVG, and editable MATLAB FIG; participant data, Q-Q coordinates, hashes.
% Labels, panel proportions, fonts and plotting conventions match the older
% manuscript figure. Limits are calculated from CURRENT data, not the old art.
% Options: 'OutputFolder',""; 'Resolution',600; 'FontName','Arial';
%          'FontScale',1; 'MarkerArea',35; 'AxesLineWidth',1.2;
%          'ReferenceLineWidth',1.6; 'PanelLetters',true.
% Keep this directory outside SWIR_MSI_Project/code to retain the run hash.
if nargin<1,projectRoot="";end
if nargin<2,runID="pure_v1_20261206_040628_b716861c";end
ip=inputParser;
textscalar=@(x)ischar(x)||(isstring(x)&&isscalar(x));
positive=@(x)isnumeric(x)&&isscalar(x)&&isfinite(x)&&x>0;
addParameter(ip,'OutputFolder',"",textscalar);
addParameter(ip,'Resolution',600,@(x)positive(x)&&x>=300&&x==fix(x));
addParameter(ip,'FontName','Arial',textscalar);
addParameter(ip,'FontScale',1,positive);
addParameter(ip,'MarkerArea',35,positive);
addParameter(ip,'AxesLineWidth',1.2,positive);
addParameter(ip,'ReferenceLineWidth',1.6,positive);
addParameter(ip,'PanelLetters',true,@(x)islogical(x)&&isscalar(x));
parse(ip,varargin{:});O=ip.Results;
base=string(fileparts(mfilename('fullpath')));runID=string(runID);
assert(isscalar(runID)&&strlength(runID)>0,'s12:RunID','Specify one run ID.');

% 1. Load the already-computed primary-reader values and saved fitted values.
if strlength(string(projectRoot))==0
    [D,P]=bundledDiagnostics(base,runID);
    parent=fullfile(base,'exports');
else
    [D,P,parent]=lockedDiagnostics(projectRoot,runID);
end
D=validateDiagnostics(D,runID);
Q=qqCoordinates(D);
S=struct('WidthInches',12,'HeightInches',4.13, ...
    'AxesPositions',[.079 .225 .235 .58;.415 .225 .235 .58;.750 .225 .235 .58], ...
    'FontName',char(O.FontName),'TickSize',13*O.FontScale, ...
    'LabelSize',14*O.FontScale,'TitleSize',16*O.FontScale, ...
    'PanelLetterSize',19*O.FontScale,'MarkerArea',O.MarkerArea, ...
    'AxesLineWidth',O.AxesLineWidth,'ReferenceLineWidth',O.ReferenceLineWidth, ...
    'Purple',[120 57 149]/255,'Reference',[117 128 140]/255, ...
    'Grid',[231 234 238]/255,'PanelLetters',O.PanelLetters);

% 2. Export full-precision numeric sources alongside the plots.
out=swir_presentation_io_v1('newfolder',parent,'Figure_S12_classic_v1',O.OutputFolder);
sourceOut=fullfile(out,'source_data');mkdir(char(sourceOut));
writetable(D,fullfile(sourceOut,'Figure_S12_participant_diagnostics.csv'));
writetable(Q,fullfile(sourceOut,'Figure_S12_QQ_coordinates.csv'));

% 3. Combined manuscript layout and clean individual panels.
files=strings(0,1);
f=newFigure(S.WidthInches,S.HeightInches);cl=onCleanup(@()closeIfOpen(f));
for k=1:3,drawPanel(f,k,S.AxesPositions(k,:),D,Q,S);end
files=[files;saveOutputs(f,out,'Figure_S12',O.Resolution)]; %#ok<AGROW>
clear cl
for k=1:3
    % Preserve the old axes physical dimensions and adequate label margins.
    f=newFigure(4.0,4.13);cl=onCleanup(@()closeIfOpen(f));
    drawPanel(f,k,[.237 .225 .705 .58],D,Q,S);
    files=[files;saveOutputs(f,out,"Figure_S12"+string(char('A'+k-1)),O.Resolution)]; %#ok<AGROW>
    clear cl
end

% 4. Record data lineage separately from the publication panels.
P.Exporter="export_figure_s12_classic_v1";P.RunID=runID;
P.ReaderID="reader01";P.NParticipants=height(D);P.Style=S;
P.QQPlottingPositions="p=(rank-0.5)/n; z=sqrt(2)*erfinv(2*p-1)";
P.QQReference="Sample mean + sample standard deviation times z";
P.RegressionPolicy="Use saved fitted values and residuals; no regression refit";
P.GridPolicy="Y grid and zero/reference lines behind opaque data markers";
P.ResolutionDPI=O.Resolution;P.FigureFiles=files;
P.CodeSHA256=swir_presentation_io_v1('sha256',string(mfilename('fullpath'))+".m");
P.CreatedUTC=string(datetime('now','TimeZone','UTC','Format',"yyyy-MM-dd'T'HH:mm:ss'Z'"));
swir_presentation_io_v1('json',fullfile(out,'provenance.json'),P);
Report=struct('Status',"complete",'RunID',runID,'OutputFolder',out,'Files',files, ...
    'DataMode',P.DataMode,'NParticipants',height(D));
fprintf('\nS12 complete: %d participants; %s\n',height(D),char(out));
end

function [D,P]=bundledDiagnostics(base,runID)
root=fullfile(base,'source_data','s12');
manifestPath=fullfile(root,'bundle_manifest.json');
assert(isfile(manifestPath),'s12:Bundle','For the code-only release, supply projectRoot and runID for the locked diagnostics.');
M=jsondecode(fileread(char(manifestPath)));
assert(string(M.CurrentRunID)==runID,'s12:RunID','The included data belong to %s.',char(string(M.CurrentRunID)));
for k=1:numel(M.Files)
    entry=M.Files(k);path=fullfile(root,string(entry.File));
    assert(swir_presentation_io_v1('sha256',path)==string(entry.SHA256), ...
        's12:SourceHash','Source file differs from the supplied manifest: %s',char(path));
end
D=swir_presentation_io_v1('read',fullfile(root,'S12_current_reader01_diagnostics.csv'));
P=struct('DataMode',"bundled_verified_current_diagnostics",'SourceManifest',M, ...
    'ManifestSHA256',swir_presentation_io_v1('sha256',manifestPath));
end

function [D,P,parent]=lockedDiagnostics(projectRoot,runID)
projectRoot=string(projectRoot);
assert(isfile(fullfile(projectRoot,'startup_swir.m')),'s12:Project', ...
    'Select SWIR_MSI_Project, containing startup_swir.m.');
addpath(char(projectRoot),'-begin');projectRoot=startup_swir(projectRoot);
X=swir.figure_context(projectRoot,runID,'Figure_S12', ...
    ["paired_gain_diagnostics.csv","ita_diagnostics.csv"]);
assert(string(X.Run.Config.PrimaryReader)=="reader01",'s12:Reader','S12 is defined for reader01.');
G=X.Tables.paired_gain_diagnostics;T=X.Tables.ita_diagnostics;
need(G,["RunID","ReaderID","Subject","Metric","ConditionA","ConditionB","Gain"]);
need(T,["RunID","ReaderID","Subject","Metric","ConditionName","ITA","Observed","Fitted","Residual"]);
G=G(string(G.ReaderID)=="reader01"&string(G.Metric)=="DeltaE_CIE76"& ...
    string(G.ConditionA)=="Encoded_SWIR_historicalStretch"&string(G.ConditionB)=="iPhone_RGB",:);
T=T(string(T.ReaderID)=="reader01"&string(T.Metric)=="DeltaE_CIE76"& ...
    string(T.ConditionName)=="Encoded_SWIR_historicalStretch",:);
subjects=compose("subj_%02d",(7:30)');G=ordered(G,subjects);T=ordered(T,subjects);
assert(all(string(G.RunID)==runID)&all(string(T.RunID)==runID),'s12:RunID','Diagnostic source run mismatch.');
Subject=subjects;ITA=num(T.ITA);ReaderID=repmat("reader01",24,1);
SWIRDeltaE=num(T.Observed);Gain=num(G.Gain);PhotoDeltaE=SWIRDeltaE-Gain;
SourceRunID=repmat(runID,24,1);Fitted=num(T.Fitted);Residual=num(T.Residual);
D=table(Subject,ITA,ReaderID,SWIRDeltaE,PhotoDeltaE,Gain,SourceRunID,Fitted,Residual);
P=struct('DataMode',"locked_project_tables",'LockedRoot',string(X.Run.LockedRoot), ...
    'SourceFiles',X.SourceFiles,'SourceSHA256',X.SourceHashes, ...
    'LockSHA256',swir_presentation_io_v1('sha256',fullfile(X.Run.LockedRoot,'LOCK.json')));
parent=string(X.Run.FigureRoot);
end

function D=validateDiagnostics(D,runID)
need(D,["Subject","ITA","ReaderID","SWIRDeltaE","PhotoDeltaE","Gain","SourceRunID","Fitted","Residual"]);
D=ordered(D,compose("subj_%02d",(7:30)'));
assert(all(string(D.ReaderID)=="reader01")&&all(string(D.SourceRunID)==runID), ...
    's12:Identity','Expected current run primary-reader diagnostics.');
for name=["ITA","SWIRDeltaE","PhotoDeltaE","Gain","Fitted","Residual"]
    D.(name)=num(D.(name));assert(all(isfinite(D.(name))),'s12:Numeric','Nonfinite %s values.',char(name));
end
assert(max(abs(D.Gain-(D.SWIRDeltaE-D.PhotoDeltaE)))<1e-9,'s12:Gain','Gain does not equal SWIR minus photograph.');
assert(max(abs(D.Residual-(D.SWIRDeltaE-D.Fitted)))<1e-9,'s12:Residual','Residual does not equal observed minus fitted.');
end

function T=ordered(T,subjects)
keys=string(T.Subject);[ok,idx]=ismember(subjects,keys);
assert(height(T)==24&&numel(unique(keys))==24&&all(ok),'s12:Cohort', ...
    'Expected exactly one row for each of subjects 07-30; missing values are not dropped.');
T=T(idx,:);
end

function Q=qqCoordinates(D)
n=height(D);Probability=((1:n)'-0.5)/n;NormalQuantile=sqrt(2)*erfinv(2*Probability-1);
[GainOrdered,gi]=sort(D.Gain);[ResidualOrdered,ri]=sort(D.Residual);
GainSubject=string(D.Subject(gi));ResidualSubject=string(D.Subject(ri));
GainReference=mean(D.Gain)+std(D.Gain,0)*NormalQuantile;
ResidualReference=mean(D.Residual)+std(D.Residual,0)*NormalQuantile;
Q=table(Probability,NormalQuantile,GainSubject,GainOrdered,GainReference, ...
    ResidualSubject,ResidualOrdered,ResidualReference);
end

function f=newFigure(w,h)
f=figure('Visible','off','Color','w','Units','inches','Position',[1 1 w h], ...
    'InvertHardcopy','off','Renderer','painters','PaperUnits','inches', ...
    'PaperPosition',[0 0 w h],'PaperSize',[w h],'PaperPositionMode','manual');
end

function drawPanel(f,k,position,D,Q,S)
titles=["SWIR − photo gain","SWIR–ITA residuals","Residuals vs fitted"];
xlabels=["Normal quantile","Normal quantile","Fitted SWIR ΔE"];
ylabels=["Paired difference (ΔE)","SWIR residual (ΔE)","SWIR residual (ΔE)"];
if k==1,x=Q.NormalQuantile;y=Q.GainOrdered;reference=Q.GainReference;
elseif k==2,x=Q.NormalQuantile;y=Q.ResidualOrdered;reference=Q.ResidualReference;
else,x=D.Fitted;y=D.Residual;reference=zeros(height(D),1);end
ax=axes(f,'Units','normalized','Position',position,'FontName',S.FontName, ...
    'FontSize',S.TickSize,'Box','off','TickDir','out','LineWidth',S.AxesLineWidth, ...
    'XGrid','off','YGrid','on','GridColor',S.Grid,'GridAlpha',1, ...
    'XMinorGrid','off','YMinorGrid','off','Layer','bottom','Color','w');
hold(ax,'on');
if k<3
    xlim(ax,[-2.25 2.25]);xticks(ax,-2:2);
    plot(ax,x,reference,':','Color',S.Reference,'LineWidth',S.ReferenceLineWidth);
else
    bounds=paddedLimits(x,.05);xlim(ax,bounds);
    plot(ax,bounds,[0 0],':','Color',S.Reference,'LineWidth',S.ReferenceLineWidth);
end
ylim(ax,paddedLimits([y;reference],.055));
yl=ylim(ax);yticks(ax,(ceil(yl(1)/10)*10):10:(floor(yl(2)/10)*10));
scatter(ax,x,y,S.MarkerArea,S.Purple,'filled','MarkerEdgeColor','w','LineWidth',.5);
xlabel(ax,xlabels(k),'FontSize',S.LabelSize,'FontName',S.FontName,'Interpreter','none');
ylabel(ax,ylabels(k),'FontSize',S.LabelSize,'FontName',S.FontName,'Interpreter','none');
title(ax,titles(k),'FontSize',S.TitleSize,'FontName',S.FontName,'FontWeight','bold','Interpreter','none');
if S.PanelLetters
    text(ax,-.22,1.14,char('A'+k-1),'Units','normalized','FontSize',S.PanelLetterSize, ...
        'FontName',S.FontName,'FontWeight','bold','Clipping','off','Interpreter','none');
end
end

function bounds=paddedLimits(v,fraction)
lo=min(v);hi=max(v);padding=fraction*(hi-lo);
if padding==0,padding=fraction*max(1,abs(lo));end
bounds=[lo-padding hi+padding];
end

function paths=saveOutputs(f,out,name,dpi)
base=fullfile(out,string(name));paths=base+[".png";".pdf";".svg";".fig"];
drawnow;
exportgraphics(f,char(paths(1)),'Resolution',dpi,'BackgroundColor','white');
exportgraphics(f,char(paths(2)),'ContentType','vector','BackgroundColor','white');
% print -dsvg is supported by MATLAB R2023b; SVG exportgraphics is newer.
print(f,char(paths(3)),'-dsvg','-painters');
savefig(f,char(paths(4)));
end

function need(T,names)
missing=setdiff(names,string(T.Properties.VariableNames));
assert(isempty(missing),'s12:Columns','Missing columns: %s',char(strjoin(missing,', ')));
end
function x=num(v),x=swir_presentation_io_v1('number',v);end
function closeIfOpen(f),if isgraphics(f),close(f);end,end
