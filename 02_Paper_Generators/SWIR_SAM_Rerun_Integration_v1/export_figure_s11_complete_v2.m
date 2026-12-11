function Report=export_figure_s11_complete_v2(projectRoot,runID,modelSource,varargin)
%EXPORT_FIGURE_S11_COMPLETE_V2 Compact S11 with four humans and four new models.
% modelSource is the completed scoring folder or its successful scorer report.
% The two model CSVs, scoring provenance and human lock are verified before plotting.
% A-C contain all eight methods; separate HumanOnly/ModelOnly blocks are also
% exported at identical physical row pitch. D adds SAM 2.1 unencoded-input
% gains as independent open diamonds. No interparticipant connections.
% This function does not perform segmentation or alter the locked cohort.

ip=inputParser;
addParameter(ip,'Resolution',600,@(x)isnumeric(x)&&isscalar(x)&&isfinite(x)&&x>=300);
addParameter(ip,'PanelLetters',true,@(x)islogical(x)&&isscalar(x));
addParameter(ip,'FontName','Arial',@(x)ischar(x)||(isstring(x)&&isscalar(x)));
parse(ip,varargin{:});O=ip.Results;
projectRoot=string(projectRoot);runID=string(runID);
if isstruct(modelSource)
    assert(isscalar(modelSource) && all(isfield(modelSource,{'PASS','RunID','OutputFolder'})) ...
        && isequal(modelSource.PASS,true),'s11sam:Scoring','A successful SAM scoring report is required.');
    assert(string(modelSource.RunID)==runID,'s11sam:RunID','SAM scores belong to a different run.');
    modelSource = modelSource.OutputFolder;
end
assert((ischar(modelSource) || (isstring(modelSource) && isscalar(modelSource))) ...
    && isfolder(modelSource),'s11sam:Scoring','Select the completed SAM scoring folder.');
scoreFolder = string(modelSource);
addpath(char(projectRoot),'-begin');projectRoot=startup_swir(projectRoot);
files=["paired_ablation.csv","ita_regression.csv","mask_overlap_summary.csv","nominal_measurements.csv"];
X=swir.figure_context(projectRoot,runID,'Figure_S11',files);
assert(string(X.Run.ID)==runID,'s11sam:RunID','Loaded a different human run.');
humanIDs=string(compose('reader%02d',(1:4)'));
assert(isequal(string(X.Run.Config.Readers(:)),humanIDs),'s11sam:Readers','Expected four human readers.');
[H,HD,HA,HB,HC,Subjects]=prepareData(X,humanIDs);
modelIDs=["sam_v2_one_click_box_raw";"sam_v2_one_click_box_encoded"; ...
    "medsam_one_click_box_raw";"medsam_one_click_box_encoded"];
lockHash = swir.hash_file(fullfile(X.Run.LockedRoot,'LOCK.json'));
[M,MD,modelInputs] = readScoredTables(scoreFolder,runID,lockHash);
need(M,string(H.Properties.VariableNames),'model_summary');
need(MD,string(HD.Properties.VariableNames),'model_participant_gain');
[yes,ix]=ismember(modelIDs,string(M.Method));
assert(height(M)==4&&all(yes)&&numel(unique(ix))==4,'s11sam:Models','Expected exactly four declared configurations.');
M=M(ix,H.Properties.VariableNames);MD=MD(:,HD.Properties.VariableNames);
for field=["Method","Label","Kind","GainCIMethod","DiceIntervalMethod","SourceRunID"]
    M.(field)=string(M.(field));
end
for field=["Subject","Group","Method","Label","SourceRunID"]
    MD.(field)=string(MD.(field));
end
for field=["N","Gain","GainLo","GainHi","Slope","SlopeLo","SlopeHi", ...
        "DiceWheal","DiceWhealLo","DiceWhealHi","DiceBackground","DiceBackgroundLo","DiceBackgroundHi"]
    M.(field)=numeric(M.(field));
end
for field=["ParticipantOrder","ITA","SWIRDeltaE","PhotoDeltaE","Gain","HumanMin","HumanMax"]
    MD.(field)=numeric(MD.(field));
end
assert(all(M.Kind=="Model")&&all(M.N==24)&&all(M.SourceRunID==runID), ...
    's11sam:Models','All four current model estimates must include 24 participants.');
for prefix=["Gain","Slope","DiceWheal","DiceBackground"]
    mid=M.(prefix);low=M.(prefix+"Lo");high=M.(prefix+"Hi");
    assert(all(isfinite([mid;low;high]))&&all(low<=high), ...
        's11sam:Interval','Model estimates or interval bounds are invalid.');
    if startsWith(prefix,"Dice")
        assert(all([mid;low;high]>=0&[mid;low;high]<=1), ...
            's11sam:Dice','Dice estimates and quartiles must lie in [0,1].');
    end
end
assert(height(MD)==96&&all(MD.SourceRunID==runID),'s11sam:Participants','Expected 96 model participant rows from this run.');
R1=sortrows(HD(HD.Method=="reader01",:),'ParticipantOrder');
for k=1:4
    take=MD.Method==modelIDs(k);q=sortrows(MD(take,:),'ParticipantOrder');
    assert(height(q)==24&&isequal(q.Subject,R1.Subject)&&isequal(q.ParticipantOrder,(1:24)'), ...
        's11sam:Participants','Model participant identities/order differ from the human cohort.');
    assert(all(abs(q.ITA-R1.ITA)<1e-10)&&all(q.Group==R1.Group),'s11sam:ITA','ITA or group differs.');
    assert(all(isfinite(q.Gain))&&all(abs(q.Gain-(q.SWIRDeltaE-q.PhotoDeltaE))<1e-10), ...
        's11sam:Gain','Invalid within-participant model gains.');
    assert(abs(mean(q.Gain)-M.Gain(k))<1e-9,'s11sam:Gain','Model mean differs from its participant scores.');
    at=find(take);[~,j]=ismember(MD.Subject(at),R1.Subject);
    MD.HumanMin(at)=R1.HumanMin(j);MD.HumanMax(at)=R1.HumanMax(j);
end
Q=[H;M];D=[HD;MD];S=style(O);
S.ModelInD=[100 100 100]/255;
token=erase(string(char(java.util.UUID.randomUUID())),'-');
out=fullfile(scoreFolder,"Figure_S11_complete_"+extractBefore(token,9));
assert(~isfolder(out),'s11sam:Output','New figure output folder already exists.');mkdir(char(out));
sourceOut=fullfile(out,'source_data');mkdir(char(sourceOut));
writetable(Q,fullfile(sourceOut,'Figure_S11_summary.csv'));
writetable(D,fullfile(sourceOut,'Figure_S11_participant_gain.csv'));
writetable(HA,fullfile(sourceOut,'human_paired_ablation_selected.csv'));
writetable(HB,fullfile(sourceOut,'human_ita_regression_selected.csv'));
writetable(HC,fullfile(sourceOut,'human_mask_overlap_summary_selected.csv'));
writetable(Subjects,fullfile(sourceOut,'subjects_ITA_order.csv'));
Legend=legendRegistryComplete(S);writetable(Legend,fullfile(sourceOut,'legend_registry.csv'));
exports=strings(0,1);
for view=["combined","human","model"]
    target=out;suffix="";
    if view=="human",target=fullfile(out,'HumanOnly');suffix="_Human";end
    if view=="model",target=fullfile(out,'ModelOnly');suffix="_Model";end
    if ~isfolder(target),mkdir(char(target));end
    for panel=1:3
        f=drawUpperComplete(Q,panel,view,S);guard=onCleanup(@()closeIfOpen(f));
        stem="Figure_S11"+string(char('A'+panel-1))+suffix;
        exports=[exports;savePanel(f,target,stem,O.Resolution)]; %#ok<AGROW>
        clear guard
    end
end
f=drawDComplete(D,S);guard=onCleanup(@()closeIfOpen(f));
exports=[exports;savePanel(f,out,'Figure_S11D',O.Resolution)];clear guard
code=string(mfilename('fullpath'))+".m";
P=struct('Exporter','export_figure_s11_complete_v2','RunID',runID, ...
    'LockedRoot',string(X.Run.LockedRoot),'LockSHA256',lockHash, ...
    'ModelScoringProvenanceFile',modelInputs.ProvenanceFile,'ModelScoringProvenanceSHA256',modelInputs.ProvenanceHash, ...
    'ModelSummaryFile',modelInputs.SummaryFile,'ModelSummarySHA256',modelInputs.SummaryHash, ...
    'ModelParticipantFile',modelInputs.ParticipantFile,'ModelParticipantSHA256',modelInputs.ParticipantHash, ...
    'CodeSHA256',swir.hash_file(code),'SourceFiles',X.SourceFiles,'SourceSHA256',X.SourceHashes, ...
    'ModelIDs',modelIDs,'HumanIDs',humanIDs,'NPerMethod',24, ...
    'RowPitchInches',.36,'AxesWidthInches',2.312,'GridLayer','behind data', ...
    'PanelA','Mean paired final-SWIR minus photography DeltaE, participant-bootstrap 95% CI', ...
    'PanelB','Final-SWIR DeltaE slope per 10 degrees ITA, HC3 95% CI', ...
    'PanelC','Median Dice versus Reader 1 with interquartile range', ...
    'PanelDModel','sam_v2_one_click_box_raw','PanelDRange','Human minimum-to-maximum within participant', ...
    'BetweenParticipantConnections',false,'SAMStatus','New masks scored against the declared locked run', ...
    'ModelInputLabels','Encoded/unencoded identifies segmentation input; all SWIR scores use the final encoded display-stretched composite', ...
    'InferenceProvenance','Masks alone do not establish source image stretch, prompts or checkpoint hashes', ...
    'OutputFiles',exports);
writeJSON(fullfile(out,'provenance.json'),P);
Path=exports;SHA256=strings(size(Path));for k=1:numel(Path),SHA256(k)=swir.hash_file(Path(k));end
writetable(table(Path,SHA256),fullfile(out,'exported_file_hashes.csv'));
Report=struct('OutputFolder',out,'RunID',runID,'Summary',Q,'ParticipantGain',D, ...
    'Files',exports,'Legend',Legend,'PASS',true);
fprintf('\nComplete S11 exported: 4 human readers + 4 model configurations\n%s\n',char(out));
end

function [summary,participants,inputs] = readScoredTables(folder,runID,lockHash)
manifest = swir.read_table(fullfile(folder,'output_file_hashes.csv'));
need(manifest,["Path","SHA256"],'output_file_hashes.csv');
names = ["provenance.json","model_summary.csv","model_participant_gain.csv"];
paths = fullfile(folder,names);
hashes = strings(size(names));
for k = 1:numel(names)
    match = string(manifest.Path)==names(k);
    assert(nnz(match)==1,'s11sam:ModelManifest','Expected one scoring manifest entry for %s.',names(k));
    hashes(k) = swir.hash_file(paths(k));
    assert(hashes(k)==string(manifest.SHA256(match)), ...
        's11sam:ModelHash','File differs from the scoring manifest: %s.',names(k));
end
scoring = swir.read_json(paths(1));
assert(all(isfield(scoring,{'Status','PASS','SourceRunID','LockSHA256'})) ...
    && isequal(scoring.PASS,true) && string(scoring.Status)=="complete", ...
    's11sam:Scoring','This folder must contain a completed SAM scoring run.');
assert(string(scoring.SourceRunID)==runID && string(scoring.LockSHA256)==lockHash, ...
    's11sam:ModelLock','Model scores belong to a different human run or lock.');
summary = swir.read_table(paths(2));
participants = swir.read_table(paths(3));
inputs = struct('ProvenanceFile',paths(1),'ProvenanceHash',hashes(1), ...
    'SummaryFile',paths(2),'SummaryHash',hashes(2), ...
    'ParticipantFile',paths(3),'ParticipantHash',hashes(3));
end

function [Q,D,A,B,C,M]=prepareData(X,ids)
final="Encoded_SWIR_historicalStretch";photo="iPhone_RGB";metric="DeltaE_CIE76";
M=swir.figure_subjects(X);
expected=string(compose('subj_%02d',(7:30)'));
assert(height(M)==24&&isequal(sort(string(M.Subject)),expected),'s11:Subjects', ...
    'Expected all 24 subjects, subj_07 through subj_30.');
assert(all(isfinite(numeric(M.ITA)))&&nnz(numeric(M.ITA)<10)==12 ...
    &&nnz(numeric(M.ITA)>=10)==12,'s11:Groups','Expected 12 participants per ITA group.');
M.ParticipantOrder=(1:24)';
M.PlotGroup=repmat("Lighter",24,1);M.PlotGroup(numeric(M.ITA)<10)="Darker";
N=X.Tables.nominal_measurements;
need(N,["Subject","ReaderID","SourceKind","Timepoint","ConditionName","DeltaE_CIE76", ...
    "MeanColorComputable","RevisionID"],'nominal_measurements');
N=N(string(N.Timepoint)=="five_min"&ismember(string(N.ReaderID),ids) ...
    &ismember(string(N.ConditionName),[final photo]),:);
assert(height(N)==192&&all(string(N.SourceKind)=="human"),'s11:Nominal', ...
    'Expected 24 x 4 x 2 human nominal five-minute scores.');
assert(all(truth(N.MeanColorComputable))&&all(isfinite(numeric(N.DeltaE_CIE76))), ...
    's11:Nominal','All selected nominal DeltaE scores must be computable.');

A=X.Tables.paired_ablation;
need(A,["ReaderID","Metric","ConditionA","ConditionB","N","Status", ...
    "MeanDifference","BootstrapMeanCIL","BootstrapMeanCIU"],'paired_ablation');
A=A(ismember(string(A.ReaderID),ids)&string(A.Metric)==metric ...
    &string(A.ConditionA)==final&string(A.ConditionB)==photo,:);
A=orderReaders(A,ids,'paired gain');
B=X.Tables.ita_regression;
need(B,["ReaderID","Metric","ConditionName","N","Status", ...
    "SlopePer10ITA","HC3CIL","HC3CIU"],'ita_regression');
B=B(ismember(string(B.ReaderID),ids)&string(B.Metric)==metric&string(B.ConditionName)==final,:);
B=orderReaders(B,ids,'ITA slope');
C=X.Tables.mask_overlap_summary;
need(C,["ReaderA","ReaderB","N","Status","MedianLesionDice","LesionDiceQ1", ...
    "LesionDiceQ3","MedianBackgroundDice","BackgroundDiceQ1","BackgroundDiceQ3"], ...
    'mask_overlap_summary');
use=(string(C.ReaderA)=="reader01"&ismember(string(C.ReaderB),ids(2:4))) ...
    |(string(C.ReaderB)=="reader01"&ismember(string(C.ReaderA),ids(2:4)));
C=C(use,:);
assert(height(C)==3&&all(numeric(C.N)==24)&&all(string(C.Status)=="complete"), ...
    's11:Dice','Expected complete 24-participant Dice summaries for Readers 2-4 vs Reader 1.');
assert(all(numeric(A.N)==24)&&all(string(A.Status)=="complete") ...
    &&all(numeric(B.N)==24)&&all(string(B.Status)=="complete"), ...
    's11:Complete','Gain/slope summaries must include 24 participants per reader.');

Method=ids;Label=string(compose('Reader %d',(1:4)'));Kind=repmat("Human",4,1);n=repmat(24,4,1);
Gain=numeric(A.MeanDifference);GainLo=numeric(A.BootstrapMeanCIL);GainHi=numeric(A.BootstrapMeanCIU);
Slope=numeric(B.SlopePer10ITA);SlopeLo=numeric(B.HC3CIL);SlopeHi=numeric(B.HC3CIU);
DiceWheal=nan(4,1);DiceWhealLo=DiceWheal;DiceWhealHi=DiceWheal;
DiceBackground=DiceWheal;DiceBackgroundLo=DiceWheal;DiceBackgroundHi=DiceWheal;
for r=2:4
    q=C((string(C.ReaderA)==ids(r)&string(C.ReaderB)==ids(1)) ...
        |(string(C.ReaderB)==ids(r)&string(C.ReaderA)==ids(1)),:);
    assert(height(q)==1,'s11:Dice','Missing or duplicate Reader 1 comparison.');
    DiceWheal(r)=numeric(q.MedianLesionDice);DiceWhealLo(r)=numeric(q.LesionDiceQ1);DiceWhealHi(r)=numeric(q.LesionDiceQ3);
    DiceBackground(r)=numeric(q.MedianBackgroundDice);DiceBackgroundLo(r)=numeric(q.BackgroundDiceQ1);DiceBackgroundHi(r)=numeric(q.BackgroundDiceQ3);
end
assertIntervals(Gain,GainLo,GainHi,'gain');assertIntervals(Slope,SlopeLo,SlopeHi,'slope');
assertIntervals(DiceWheal(2:4),DiceWhealLo(2:4),DiceWhealHi(2:4),'wheal Dice');
assertIntervals(DiceBackground(2:4),DiceBackgroundLo(2:4),DiceBackgroundHi(2:4),'background Dice');
allDice=[DiceWheal(2:4);DiceWhealLo(2:4);DiceWhealHi(2:4); ...
    DiceBackground(2:4);DiceBackgroundLo(2:4);DiceBackgroundHi(2:4)];
assert(all(allDice>=0&allDice<=1),'s11:Dice','Dice values must be within [0,1].');
Q=table(Method,Label,Kind,n,Gain,GainLo,GainHi,Slope,SlopeLo,SlopeHi, ...
    DiceWheal,DiceWhealLo,DiceWhealHi,DiceBackground,DiceBackgroundLo,DiceBackgroundHi, ...
    'VariableNames',{'Method','Label','Kind','N','Gain','GainLo','GainHi','Slope','SlopeLo','SlopeHi', ...
    'DiceWheal','DiceWhealLo','DiceWhealHi','DiceBackground','DiceBackgroundLo','DiceBackgroundHi'});
Q.GainCIMethod=repmat("participant-bootstrap 95% CI",4,1);
Q.DiceIntervalMethod=repmat("median and interquartile range",4,1);
Q.SourceRunID=repmat(string(X.Run.ID),4,1);

swirValues=nan(24,4);photoValues=swirValues;
for r=1:4
    for j=1:24
        a=N(string(N.ReaderID)==ids(r)&string(N.Subject)==string(M.Subject(j))&string(N.ConditionName)==final,:);
        b=N(string(N.ReaderID)==ids(r)&string(N.Subject)==string(M.Subject(j))&string(N.ConditionName)==photo,:);
        assert(height(a)==1&&height(b)==1,'s11:Scores','Missing or duplicate nominal score.');
        assert(string(a.RevisionID)==string(b.RevisionID),'s11:Revision','Within-participant conditions use different ROI revisions.');
        swirValues(j,r)=numeric(a.DeltaE_CIE76);photoValues(j,r)=numeric(b.DeltaE_CIE76);
    end
end
gain=swirValues-photoValues;
assert(all(abs(mean(gain,1)'-Gain)<=1e-9),'s11:Parity','Participant gains disagree with locked cohort means.');
humanMin=min(gain,[],2);humanMax=max(gain,[],2);
parts=cell(4,1);
for r=1:4
    parts{r}=table(M.ParticipantOrder,string(M.Subject),numeric(M.ITA),M.PlotGroup, ...
        repmat(ids(r),24,1),repmat(Label(r),24,1),swirValues(:,r),photoValues(:,r),gain(:,r),humanMin,humanMax, ...
        'VariableNames',{'ParticipantOrder','Subject','ITA','Group','Method','Label', ...
        'SWIRDeltaE','PhotoDeltaE','Gain','HumanMin','HumanMax'});
end
D=vertcat(parts{:});D.SourceRunID=repmat(string(X.Run.ID),height(D),1);
end

function A=orderReaders(A,ids,label)
assert(height(A)==4&&numel(unique(string(A.ReaderID)))==4,'s11:Summary', ...
    'Expected exactly one %s summary per human reader.',label);
[yes,at]=ismember(ids,string(A.ReaderID));assert(all(yes),'s11:Summary','Reader missing.');A=A(at,:);
end

function S=style(O)
S=struct('Font',char(O.FontName),'FontSize',11.5,'LabelSize',12.5,'PanelSize',17, ...
    'Human',[126 47 142]/255,'HumanFill',[243 240 248]/255, ...
    'SAM',[32 93 133]/255,'SAMFill',[238 244 248]/255, ...
    'Wheal',[0 131 115]/255,'Background',[181 111 22]/255, ...
    'Reader',[42 127 176;181 111 22;22 131 107;167 91 143]/255, ...
    'Range',[144 144 144]/255,'Ink',[35 48 67]/255,'Grid',[231 234 238]/255, ...
    'ReaderMarker',{{'o','^','s','+'}},'AxisWidth',1.15,'IntervalWidth',1.6, ...
    'MarkerSize',7.5,'ReaderMarkerSize',7.0,'PanelLetters',O.PanelLetters);
end

function f=drawUpperComplete(Q,panel,view,S)
rowPitch=.36;axesWidth=2.312;bottomMargin=.56;topMargin=.26;
if view=="combined"
    T=Q;rows=[1:4 6:9];yl=[.4 9.6];width=4.4;left=1.952;
elseif view=="human"
    T=Q(Q.Kind=="Human",:);rows=1:4;yl=[.5 4.5];width=3.4;left=.952;
else
    T=Q(Q.Kind=="Model",:);rows=1:4;yl=[.5 4.5];width=4.4;left=1.952;
end
axesHeight=diff(yl)*rowPitch;height=bottomMargin+axesHeight+topMargin;
pos=[left/width bottomMargin/height axesWidth/width axesHeight/height];
if panel==1
    limits=includeLimits([Q.GainLo;Q.GainHi;Q.Gain],[0 50],10);ticks=limits(1):10:limits(2);
    xname='SWIR - photography \DeltaE';
elseif panel==2
    extent=max(3,ceil(max(abs([Q.Slope;Q.SlopeLo;Q.SlopeHi]))));limits=[-extent extent];
    if extent==3,ticks=[-2 0 2];else,ticks=[-extent 0 extent];end
    xname='SWIR \DeltaE per 10^{\circ} ITA';
else
    limits=[0 1];ticks=0:.25:1;xname='Dice vs Reader 1';
end
f=newFigure(width,height);
ax=axes(f,'Units','normalized','Position',pos,'YDir','reverse','YLim',yl, ...
    'XLim',limits,'XTick',ticks,'YTick',rows,'YTickLabel',cellstr(string(T.Label)), ...
    'TickDir','out','Box','off','LineWidth',S.AxisWidth,'FontName',S.Font, ...
    'FontSize',S.FontSize,'XColor',S.Ink,'YColor',S.Ink, ...
    'XGrid','off','YGrid','off','Layer','bottom','SortMethod','childorder');hold(ax,'on');
ax.TickLength=[.012 .012];
if view=="combined"
    patch(ax,limits([1 2 2 1]),[.5 .5 4.5 4.5],S.HumanFill,'EdgeColor','none');
    patch(ax,limits([1 2 2 1]),[5.5 5.5 9.5 9.5],S.SAMFill,'EdgeColor','none');
else
    fill=S.HumanFill;if view=="model",fill=S.SAMFill;end
    patch(ax,limits([1 2 2 1]),yl([1 1 2 2]),fill,'EdgeColor','none');
end
for x=ticks,line(ax,[x x],yl,'Color',S.Grid,'LineWidth',.65);end
if panel==2,line(ax,[0 0],yl,'LineStyle','--','Color',S.Range,'LineWidth',1.1);end
for r=1:heightTable(T)
    y=rows(r);color=S.Human;marker='o';
    if string(T.Kind(r))=="Model",color=S.SAM;marker='s';end
    if panel==1
        interval(ax,y,T.Gain(r),T.GainLo(r),T.GainHi(r),color,marker,S);
    elseif panel==2
        interval(ax,y,T.Slope(r),T.SlopeLo(r),T.SlopeHi(r),color,marker,S);
    elseif string(T.Method(r))=="reader01"
        text(ax,.5,y,'Reference mask','FontName',S.Font,'FontSize',10.5, ...
            'Color',S.Ink,'HorizontalAlignment','center','VerticalAlignment','middle');
    else
        interval(ax,y-.20,T.DiceWheal(r),T.DiceWhealLo(r),T.DiceWhealHi(r),S.Wheal,'o',S);
        interval(ax,y+.20,T.DiceBackground(r),T.DiceBackgroundLo(r),T.DiceBackgroundHi(r),S.Background,'d',S);
    end
end
xlabel(ax,xname,'FontName',S.Font,'FontSize',S.LabelSize,'FontWeight','bold');
if panel==3,ax.XTickLabel={'0','0.25','0.5','0.75','1'};end
if S.PanelLetters
    annotation(f,'textbox',[.085/width (height-.34)/height .30/width .30/height], ...
        'String',char('A'+panel-1),'EdgeColor','none','Margin',0,'FontName',S.Font, ...
        'FontSize',S.PanelSize,'FontWeight','bold','Color',S.Ink);
end
end

function f=drawDComplete(D,S)
T=sortrows(D(D.Method=="reader01",:),'ParticipantOrder');
Z=sortrows(D(D.Method=="sam_v2_one_click_box_raw",:),'ParticipantOrder');
assert(height(T)==24&&height(Z)==24&&isequal(T.Subject,Z.Subject),'s11sam:D','Expected all 24 model and human subjects.');
f=newFigure(9.5,3.2);bounds=includeLimits([T.HumanMin;T.HumanMax;Z.Gain],[-5 90],20);
lo=bounds(1);hi=bounds(2);
ax=axes(f,'Units','normalized','Position',[.08 .27 .90 .64], ...
    'XLim',[.38 24.62],'YLim',bounds,'XTick',1:24,'YTick',ceil(lo/20)*20:20:floor(hi/20)*20, ...
    'FontName',S.Font,'FontSize',S.FontSize,'TickDir','out','Box','off', ...
    'LineWidth',S.AxisWidth,'XColor',S.Ink,'YColor',S.Ink, ...
    'XGrid','off','YGrid','on','GridColor',S.Grid,'GridAlpha',1, ...
    'Layer','bottom','SortMethod','childorder');hold(ax,'on');
line(ax,[.38 24.62],[0 0],'LineStyle','--','Color',S.Range,'LineWidth',1.0);
line(ax,[12.5 12.5],[lo hi],'LineStyle','--','Color',S.Range,'LineWidth',1.0);
for j=1:24,line(ax,[j j],[T.HumanMin(j) T.HumanMax(j)],'Color',S.Range,'LineWidth',2.1);end
ids=[string(compose('reader%02d',(1:4)'));"sam_v2_one_click_box_raw"];
offsets=[-.30 -.15 0 .15 .30];
for r=1:5
    q=sortrows(D(D.Method==ids(r),:),'ParticipantOrder');
    assert(height(q)==24&&isequal(q.Subject,T.Subject),'s11sam:D','Invalid participant mapping.');
    if r<=4
        color=S.Reader(r,:);marker=S.ReaderMarker{r};face=color;width=1.2;
        if r==4,width=2;end
    else
        color=S.ModelInD;marker='d';face='w';width=1.2;
    end
    plot(ax,q.ParticipantOrder+offsets(r),q.Gain,'LineStyle','none', ...
        'Marker',marker,'MarkerSize',S.ReaderMarkerSize,'MarkerEdgeColor',color, ...
        'MarkerFaceColor',face,'LineWidth',width);
end
ax.XTickLabel=cellstr(replace(string(compose('%+.1f',T.ITA)),'-','−'));xtickangle(ax,55);
xlabel(ax,'Participants ordered by individual typology angle (ITA, ^{\circ})', ...
    'FontSize',S.LabelSize,'FontName',S.Font,'FontWeight','bold');
ylabel(ax,'SWIR - photography \DeltaE','FontSize',S.LabelSize,'FontName',S.Font,'FontWeight','bold');
text(ax,6.5,hi+.07*(hi-lo),'Darker cohort (ITA < 10^{\circ})', ...
    'FontName',S.Font,'FontSize',12,'HorizontalAlignment','center','Clipping','off');
text(ax,18.5,hi+.07*(hi-lo),'Lighter cohort (ITA \geq 10^{\circ})', ...
    'FontName',S.Font,'FontSize',12,'HorizontalAlignment','center','Clipping','off');
if S.PanelLetters
    annotation(f,'textbox',[.012 .90 .05 .08],'String','D','EdgeColor','none','Margin',0, ...
        'FontName',S.Font,'FontSize',S.PanelSize,'FontWeight','bold','Color',S.Ink);
end
end

function L=includeLimits(values,base,step)
assert(all(isfinite(values)),'s11sam:PlotValues','A plotted value is not finite.');
L=base;
if min(values)<L(1),L(1)=floor(min(values)/step)*step;end
if max(values)>L(2),L(2)=ceil(max(values)/step)*step;end
end

function n=heightTable(T)
% Avoid collision with the local physical figure-height variable.
n=size(T,1);
end

function R=legendRegistryComplete(S)
Panel=["A/B";"A/B";"C";"C";repmat("D",6,1)];
Meaning=["Human reader";"Prompt-guided model";"Wheal mask";"Background mask"; ...
    "Reader 1";"Reader 2";"Reader 3";"Reader 4";"SAM 2.1 (unencoded)";"Four-reader range"];
Marker=["circle";"square";"circle";"diamond";"circle";"triangle";"square";"plus";"open diamond";"vertical line"];
RGB=[S.Human;S.SAM;S.Wheal;S.Background;S.Reader;S.ModelInD;S.Range];
ColorHex=strings(10,1);for k=1:10,ColorHex(k)="#"+string(upper(reshape(dec2hex(round(RGB(k,:)*255),2).',1,[])));end
R=table(Panel,Meaning,Marker,ColorHex);
end

function f=newFigure(width,height)
f=figure('Visible','off','Color','w','Units','inches','Position',[.2 .2 width height], ...
    'InvertHardcopy','off','PaperUnits','inches','PaperPosition',[0 0 width height], ...
    'PaperSize',[width height],'Renderer','painters');
end

function interval(ax,y,point,lower,upper,color,marker,S)
line(ax,[lower upper],[y y],'Color',color,'LineWidth',S.IntervalWidth);
line(ax,[lower lower],y+[-.10 .10],'Color',color,'LineWidth',S.IntervalWidth);
line(ax,[upper upper],y+[-.10 .10],'Color',color,'LineWidth',S.IntervalWidth);
plot(ax,point,y,'LineStyle','none','Marker',marker,'MarkerSize',S.MarkerSize, ...
    'MarkerFaceColor',color,'MarkerEdgeColor',color,'LineWidth',1.0);
end

function files=savePanel(f,out,base,resolution)
drawnow;base=fullfile(out,string(base));
print(f,char(base+".png"),'-dpng',sprintf('-r%d',round(resolution)));
print(f,char(base+".pdf"),'-dpdf','-painters');
print(f,char(base+".svg"),'-dsvg','-painters');
savefig(f,char(base+".fig"));files=base+[".png";".pdf";".svg";".fig"];
assert(all(isfile(files)),'s11:Export','An output file was not written.');
end

function need(T,names,label)
missing=names(~ismember(names,string(T.Properties.VariableNames)));
assert(isempty(missing),'s11:Columns','%s lacks %s.',label,char(strjoin(missing,', ')));
end

function x=numeric(v)
if isnumeric(v)||islogical(v),x=double(v);else,x=str2double(string(v));end
x=x(:);
end

function x=truth(v)
if islogical(v),x=v;elseif isnumeric(v),x=v==1;else,x=ismember(lower(string(v)),["true","1"]);end
x=x(:);
end

function assertIntervals(mid,lo,hi,label)
assert(all(isfinite([mid;lo;hi]))&&all(lo<=mid+1e-10)&&all(mid<=hi+1e-10), ...
    's11:Interval','Invalid %s intervals.',label);
end

function writeJSON(path,value)
fid=fopen(char(path),'w','n','UTF-8');assert(fid>=0,'s11:Write','Cannot write %s.',char(path));
guard=onCleanup(@()fclose(fid));fprintf(fid,'%s\n',jsonencode(value,'PrettyPrint',true));clear guard
end

function closeIfOpen(f)
if isgraphics(f),close(f);end
end
