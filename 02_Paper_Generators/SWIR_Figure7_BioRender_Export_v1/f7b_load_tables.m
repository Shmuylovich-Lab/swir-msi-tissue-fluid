function G = f7b_load_tables(X)
%F7B_LOAD_TABLES Validate and select Figure 7 data from one verified lock.
%   G = f7b_load_tables(X), where X is returned by swir.figure_context for
%   Figure_07 with ita_diagnostics.csv, ita_fit_curves.csv, ita_regression.csv,
%   roc_curves.csv, and roc_summary.csv as required tables.
%
%   All displayed coordinates, fitted means, confidence bands, and AUCs are
%   read from the selected locked run. This helper does not fit a regression,
%   estimate an ROC, resample subjects, or read the historical Paper15 data.
%   Algebraic checks of saved values do not replace or change those values.
%
%   Output contract:
%     G.Points     Subject, ITA, SWIR_DeltaE, Photo_DeltaE (24 rows)
%     G.FitCurve   saved ITA/Fitted/HC3CIL/HC3CIU table (SWIR only)
%     G.FitStats   saved SWIR regression summary (one row)
%     G.DE         four saved ROC summaries, with SeriesID/DisplayLabel/CIL/CIU
%     G.DECurves   matching struct array with X, Y, and Source table
%     G.BDA        eight saved BD ROC summaries, with Series/Encoded/CIL/CIU
%     G.BDCurves   matching struct array with X, Y, and Source table
%   DE order: encoded SWIR, unencoded SWIR, unencoded VIS/NIR, photography.
%   BD order: unencoded Joint RGB/R/G/B, then encoded Joint RGB/R/G/B.
%   The component labels for encoded curves mean 850 minus that wavelength.

assert(isstruct(X)&&isscalar(X)&&all(isfield(X,{'Run','Tables','Lock'})), ...
    'swir:F7DataContext','Expected a verified Figure 7 lock context.');
Run=X.Run;runID=string(Run.ID);reader=string(Run.Config.PrimaryReader);
assert(isscalar(runID)&&strlength(runID)>0&&~ismissing(runID)&& ...
    string(X.Lock.RunID)==runID&&string(Run.Scope)=="cohort", ...
    'swir:F7DataRun','Figure 7 requires one complete-cohort lock.');
assert(isscalar(reader)&&reader=="reader01", ...
    'swir:F7DataReader','This Figure 7 export expects Reader 1 as the primary reader.');
ids=sort(string(Run.Subjects(:)));
assert(numel(ids)==24&&numel(unique(ids))==24&&all(~ismissing(ids)), ...
    'swir:F7DataCohort','Expected 24 distinct subjects in the selected run.');
required=["ita_diagnostics","ita_fit_curves","ita_regression","roc_curves","roc_summary"];
assert(all(isfield(X.Tables,cellstr(required))), ...
    'swir:F7DataTables','The Figure 7 context is missing required locked tables.');
for name=required
    assertRunTable(X.Tables.(name),runID,name);
end

subjectPath=fullfile(Run.LockedRoot,'subjects.csv');
swir.figure_verify_source(X,subjectPath);
M=swir.figure_subjects(X);
requireColumns(M,["Subject","ITA","Group"],"subjects");
assert(height(M)==24&&numel(unique(string(M.Subject)))==24&& ...
    isequal(sort(string(M.Subject)),ids)&&isnumeric(M.ITA)&&all(isfinite(M.ITA)), ...
    'swir:F7DataSubjects','Frozen subject metadata must identify all 24 subjects.');
derived=repmat("LPS",height(M),1);derived(M.ITA<10)="DPS";
assert(all(string(M.Group)==derived)&&nnz(derived=="DPS")==12&&nnz(derived=="LPS")==12, ...
    'swir:F7DataGroups','Expected the frozen 12 DPS / 12 LPS pigmentation groups.');
M=sortrows(M,{'ITA','Subject'});

final="Encoded_SWIR_historicalStretch";photo="iPhone_RGB";
D=X.Tables.ita_diagnostics;F=X.Tables.ita_fit_curves;R=X.Tables.ita_regression;
requireColumns(D,["ReaderID","ConditionName","Metric","Subject","ITA", ...
    "Observed","Fitted","Residual"],"ita_diagnostics");
requireColumns(F,["ReaderID","ConditionName","Metric","ITA","Fitted", ...
    "HC3CIL","HC3CIU"],"ita_fit_curves");
requireColumns(R,["ReaderID","ConditionName","Metric","N","ExpectedN","MissingN", ...
    "Status","CompleteCohort","Intercept","SlopePer10ITA","HC3CIL","HC3CIU"], ...
    "ita_regression");

observations=cell(2,1);fits=cell(2,1);conditions=[final;photo];
for j=1:2
    condition=conditions(j);
    q=D(string(D.ReaderID)==reader & string(D.ConditionName)==condition & ...
        string(D.Metric)=="DeltaE_CIE76",:);
    assert(height(q)==24&&numel(unique(string(q.Subject)))==24&& ...
        isequal(sort(string(q.Subject)),ids), ...
        'swir:F7DataPoints','Expected one %s ITA point per subject.',condition);
    [found,order]=ismember(string(M.Subject),string(q.Subject));
    assert(all(found),'swir:F7DataPoints','Subject identities do not match frozen metadata.');
    q=q(order,:);
    assertNumericFinite(q,["ITA","Observed","Fitted","Residual"],"ITA observations");
    closeValues(q.ITA,M.ITA,"observation ITA versus frozen subject metadata");
    closeValues(q.Observed-q.Fitted,q.Residual,"saved regression residuals");
    assert(all(q.Observed>=0),'swir:F7DataPoints','Displayed DeltaE cannot be negative.');

    a=R(string(R.ReaderID)==reader & string(R.ConditionName)==condition & ...
        string(R.Metric)=="DeltaE_CIE76",:);
    assert(height(a)==1,'swir:F7DataFit','Expected one saved regression row for %s.',condition);
    assertComplete(a,24,"ITA regression: "+condition);
    assertNumericFinite(a,["Intercept","SlopePer10ITA","HC3CIL","HC3CIU"],"ITA regression");
    assert(a.HC3CIL<=a.SlopePer10ITA&&a.SlopePer10ITA<=a.HC3CIU, ...
        'swir:F7DataFit','Invalid saved slope interval.');
    closeValues(q.Fitted,a.Intercept+a.SlopePer10ITA*q.ITA/10, ...
        "saved fitted observations versus saved line coefficients");
    observations{j}=q;fits{j}=a;
end
q=F(string(F.ReaderID)==reader & string(F.ConditionName)==final & ...
    string(F.Metric)=="DeltaE_CIE76",:);
q=sortrows(q,'ITA');
assert(height(q)>=2,'swir:F7DataFit','Saved SWIR fitted-mean curve is missing.');
assertNumericFinite(q,["ITA","Fitted","HC3CIL","HC3CIU"],"ITA fitted curve");
assert(all(diff(q.ITA)>0)&&all(q.HC3CIL<=q.Fitted)&&all(q.Fitted<=q.HC3CIU), ...
    'swir:F7DataFit','Saved fit grid or pointwise confidence band is invalid.');
closeValues(q.ITA([1 end]),[min(M.ITA);max(M.ITA)],"saved fit grid coverage");
a=fits{1};
closeValues(q.Fitted,a.Intercept+a.SlopePer10ITA*q.ITA/10, ...
    "saved fitted curve versus saved line coefficients");

G=struct();
G.RunID=runID;G.ReaderID=reader;G.N=24;G.Subjects=M;
G.MeasurementTimepoint="five_min";
G.ROCNegativeTimepoint="pre";G.ROCPositiveTimepoint="five_min";
G.Points=table(string(M.Subject),M.ITA,observations{1}.Observed,observations{2}.Observed, ...
    'VariableNames',{'Subject','ITA','SWIR_DeltaE','Photo_DeltaE'});
G.FitCurve=q;G.FitStats=fits{1};G.PhotoFitStats=fits{2};
G.ITAObservations=vertcat(observations{:});

A=X.Tables.roc_summary;C=X.Tables.roc_curves;
requireColumns(A,["ReaderID","ConditionName","Metric","Group","NSubjects","N", ...
    "NPre","NPost","ExpectedN","MissingN","AUC","AUCCIL","AUCCIU", ...
    "ScoreDirection","MeasurementSet","Status","CompleteCohort"],"roc_summary");
requireColumns(C,["ReaderID","ConditionName","Metric","Group","PointOrder","FPR","TPR"], ...
    "roc_curves");
deConditions=[final;"Raw_SWIR_historicalStretch";"Raw_VISNIR_historicalStretch";photo];
deIDs=["de_enc";"de_raw";"de_vis";"de_photo"];
deLabels=["Encoded SWIR";"Unencoded SWIR";"Unencoded VIS/NIR";"Photography"];
deRows=cell(4,1);curves=repmat(struct('X',[],'Y',[],'Source',table()),4,1);
for j=1:4
    [a,curves(j)]=selectROC(A,C,reader,deConditions(j),"DeltaE_CIE76");
    a.SeriesID=deIDs(j);a.DisplayLabel=deLabels(j);
    deRows{j}=a;
end
G.DE=vertcat(deRows{:});G.DECurves=curves;

bdConditions=["Raw_SWIR_historicalStretch";final];
metrics=["BhattacharyyaRGB";"BD_R";"BD_G";"BD_B"];
series=["Joint RGB";"1200 nm";"1300 nm";"1600 nm"];
bdRows=cell(8,1);curves=repmat(struct('X',[],'Y',[],'Source',table()),8,1);
for e=1:2
    for j=1:4
        k=(e-1)*4+j;
        [a,curves(k)]=selectROC(A,C,reader,bdConditions(e),metrics(j));
        a.Series=series(j);a.Encoded=e==2;
        label=series(j);
        if e==2&&j>1,label="850 - "+erase(series(j)," nm")+" nm";end
        prefix="Unencoded ";if e==2,prefix="Encoded ";end
        a.DisplayLabel=prefix+label;
        bdRows{k}=a;
    end
end
G.BDA=vertcat(bdRows{:});G.BDCurves=curves;
G.StatisticsRecomputed=false;
end

function assertRunTable(T,runID,label)
assert(istable(T),'swir:F7DataTable','%s must be a locked table.',label);
requireColumns(T,"RunID",label);
assert(~isempty(T)&&all(string(T.RunID)==runID), ...
    'swir:F7DataRun','%s is empty or contains a different RunID.',label);
end

function requireColumns(T,names,label)
assert(istable(T),'swir:F7DataTable','Expected table: %s.',label);
names=string(names);
missing=names(~ismember(names,string(T.Properties.VariableNames)));
assert(isempty(missing),'swir:F7DataSchema','%s is missing columns: %s.', ...
    label,strjoin(missing,', '));
end

function assertNumericFinite(T,names,label)
for name=reshape(string(names),1,[])
    v=T.(name);
    assert(isnumeric(v)&&isreal(v)&&size(v,2)==1&&all(isfinite(v)), ...
        'swir:F7DataValues','%s / %s must contain finite numeric scalars.',label,name);
end
end

function assertComplete(a,n,label)
assert(height(a)==1&&isnumeric(a.N)&&isnumeric(a.ExpectedN)&&isnumeric(a.MissingN)&& ...
    a.N==n&&a.ExpectedN==n&&a.MissingN==0&&string(a.Status)=="complete"&&scalarTrue(a.CompleteCohort), ...
    'swir:F7DataCohort','Incomplete cohort summary: %s.',label);
end

function yes=scalarTrue(v)
if islogical(v)||isnumeric(v)
    yes=isscalar(v)&&isfinite(double(v))&&double(v)==1;
else
    s=lower(strtrim(string(v)));yes=isscalar(s)&&~ismissing(s)&&any(s==["true","1"]);
end
end

function closeValues(actual,expected,label)
assert(isnumeric(actual)&&isnumeric(expected)&&isequal(size(actual),size(expected))&& ...
    all(isfinite(actual(:)))&&all(isfinite(expected(:))), ...
    'swir:F7DataIdentity','Saved value shape/type mismatch: %s.',label);
scale=max(1,max(abs(expected(:))));
assert(max(abs(actual(:)-expected(:)))<=1e-9*scale, ...
    'swir:F7DataIdentity','Saved values disagree: %s.',label);
end

function [a,curve]=selectROC(A,C,reader,condition,metric)
q=string(A.ReaderID)==reader & string(A.Group)=="All" & ...
    string(A.ConditionName)==condition & string(A.Metric)==metric;
a=A(q,:);
assert(height(a)==1,'swir:F7DataROC','Expected one saved All-subject ROC: %s / %s.',condition,metric);
assertComplete(a,24,"ROC: "+condition+" / "+metric);
assertNumericFinite(a,["NSubjects","NPre","NPost","AUC","AUCCIL","AUCCIU"],"ROC summary");
assert(a.NSubjects==24&&a.NPre==24&&a.NPost==24&&a.AUC>=0&&a.AUC<=1&& ...
    a.AUCCIL>=0&&a.AUCCIU<=1&&a.AUCCIL<=a.AUCCIU, ...
    'swir:F7DataROC','Invalid saved ROC denominator/estimate/interval.');
assert(string(a.ScoreDirection)=="higher is post; never flipped"&& ...
    string(a.MeasurementSet)=="matched_pre_five_min_support", ...
    'swir:F7DataROC','Unexpected ROC direction or measurement set.');
q=string(C.ReaderID)==reader & string(C.Group)=="All" & ...
    string(C.ConditionName)==condition & string(C.Metric)==metric;
points=sortrows(C(q,:),'PointOrder');
assert(height(points)>=2,'swir:F7DataROC','Saved ROC coordinates are missing.');
assertNumericFinite(points,["PointOrder","FPR","TPR"],"ROC coordinates");
assert(isequal(points.PointOrder,(1:height(points))')&& ...
    all(points.FPR>=0&points.FPR<=1)&&all(points.TPR>=0&points.TPR<=1)&& ...
    all(diff(points.FPR)>=0)&&all(diff(points.TPR)>=0), ...
    'swir:F7DataROC','Saved ROC coordinates are unordered, duplicated, or out of range.');
closeValues([points.FPR(1);points.TPR(1);points.FPR(end);points.TPR(end)], ...
    [0;0;1;1],"ROC endpoints");
closeValues(trapz(points.FPR,points.TPR),a.AUC,"saved ROC integration versus saved AUC");
if ismember('Sensitivity',points.Properties.VariableNames)
    closeValues(points.Sensitivity,points.TPR,"ROC sensitivity alias");
end
if ismember('Specificity',points.Properties.VariableNames)
    closeValues(points.Specificity,1-points.FPR,"ROC specificity alias");
end
a.CIL=a.AUCCIL;a.CIU=a.AUCCIU;
curve=struct('X',points.FPR,'Y',points.TPR,'Source',points);
end
