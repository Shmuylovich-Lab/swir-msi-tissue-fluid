function [D,A,I,G,diagnostics,fitCurves,gainDiagnostics]=analysis_basics(Run,T,M)
%ANALYSIS_BASICS Subject-level descriptions, paired effects and pigmentation.
% Uses the preserved p15_math for paired t, percentile bootstrap, HC3, Welch,
% Spearman and Holm. Pixel counts never enter the inferential sample size.
readers=swir.measure_readers(Run.Config);conditions=swir.measure_conditions();
metrics=["DeltaE_CIE76","BhattacharyyaRGB"];
subjects=string(Run.Subjects(:));nExpected=numel(subjects);
[found,mi]=ismember(subjects,M.Subject);assert(all(found),'swir:Metadata','A configured subject lacks metadata.');
ita=M.ITA(mi);group=M.Group(mi);
O=struct('Seed',Run.Config.Seed,'nBoot',Run.Config.BootstrapN);
planned=swir.analysis_contrasts();dd={};aa={};ii={};gg={};di={};fc={};gd={};
for r=1:numel(readers)
    reader=readers(r);role="reader replication";
    if reader==string(Run.Config.PrimaryReader),role="primary reader";end
    if ~ismember(reader,string(Run.Config.Readers)),role="supplied model mask analysis";end
    for c=1:numel(conditions)
        condition=conditions(c);
        for e=1:numel(metrics)
            metric=metrics(e);y=swir.analysis_vector(T,subjects,reader,condition,metric);
            z=p15_math('describe',y,O);z.ReaderID=reader;z.ConditionName=condition;z.Metric=metric;
            z.PrimaryStatistic="mean";z.Estimate=z.Mean;z.CIL=z.MeanCIL;z.CIU=z.MeanCIU;
            if metric=="BhattacharyyaRGB"
                z.PrimaryStatistic="median";z.Estimate=z.Median;z.CIL=z.MedianCIL;z.CIU=z.MedianCIU;
            end
            z.InferenceRole=role;z.ExpectedN=nExpected;z.MissingN=nExpected-z.N;
            [z.Status,z.Message,z.CompleteCohort]=swir.analysis_completeness(z.N,nExpected,Run);
            dd{end+1}=struct2table(z); %#ok<AGROW>
            h=p15_math('slope',ita,y,O);h.ReaderID=reader;h.ConditionName=condition;h.Metric=metric;
            h.InferenceRole=role;h.Intercept=NaN;h.ExpectedN=nExpected;h.MissingN=nExpected-h.N;
            h.HC3SE=NaN;h.DF=h.N-2;h.FitMeanITA=NaN;
            [h.Status,h.Message,h.CompleteCohort]=swir.analysis_completeness(h.N,nExpected,Run,4);
            [dt,ft,model]=regressionDisplay(subjects,ita,y,reader,condition,metric);
            if ~isempty(model)
                h.Intercept=model.Intercept;h.HC3SE=model.SlopeSE;h.FitMeanITA=model.MeanITA;
            else
                h.Status="unavailable";h.Message="At least four finite subjects and two distinct ITA values are required.";h.CompleteCohort=false;
            end
            ii{end+1}=struct2table(h);di{end+1}=dt;fc{end+1}=ft; %#ok<AGROW>
            gg{end+1}=groupRow(y,group,reader,condition,metric,"condition",role,O,Run); %#ok<AGROW>
        end
        % Marginal BD descriptions use the coherent joint-fit marginals; they
        % are not refitted independently or entered into the eight-test family.
        for metric=["BD_R","BD_G","BD_B"]
            y=swir.analysis_vector(T,subjects,reader,condition,metric);
            z=p15_math('describe',y,O);z.ReaderID=reader;z.ConditionName=condition;z.Metric=metric;
            z.PrimaryStatistic="median";z.Estimate=z.Median;z.CIL=z.MedianCIL;z.CIU=z.MedianCIU;
            z.InferenceRole=role;z.ExpectedN=nExpected;z.MissingN=nExpected-z.N;
            [z.Status,z.Message,z.CompleteCohort]=swir.analysis_completeness(z.N,nExpected,Run);
            dd{end+1}=struct2table(z); %#ok<AGROW>
        end
    end
    for e=1:numel(metrics)
        metric=metrics(e);arows={};
        for j=1:height(planned)
            a=swir.analysis_vector(T,subjects,reader,planned.ConditionA(j),metric);
            b=swir.analysis_vector(T,subjects,reader,planned.ConditionB(j),metric);
            z=p15_math('paired',a,b,O);z.ReaderID=reader;z.Metric=metric;
            z.ContrastID=planned.ContrastID(j);z.ConditionA=planned.ConditionA(j);z.ConditionB=planned.ConditionB(j);
            z.Direction="A minus B";z.InferenceRole=role;z.ExpectedN=nExpected;z.MissingN=nExpected-z.N;
            z.HolmFamilySize=height(planned);z.MultiplicityFamily=reader+"|"+metric+"|eight_planned_contrasts";
            [z.Status,z.Message,z.CompleteCohort]=swir.analysis_completeness(z.N,nExpected,Run);
            arows{end+1}=struct2table(z); %#ok<AGROW>
            if j==1
                gain=a-b;
                gd{end+1}=table(repmat(reader,nExpected,1),subjects,repmat(metric,nExpected,1), ...
                    repmat(planned.ConditionA(j),nExpected,1),repmat(planned.ConditionB(j),nExpected,1),gain, ...
                    'VariableNames',{'ReaderID','Subject','Metric','ConditionA','ConditionB','Gain'}); %#ok<AGROW>
                gg{end+1}=groupRow(gain,group,reader,"Encoded_SWIR_historicalStretch_minus_iPhone_RGB",metric,"SWIR_photo_gain",role,O,Run); %#ok<AGROW>
            end
        end
        arows=vertcat(arows{:});
        arows.HolmPairedT_P=p15_math('holm',arows.PairedT_P);
        arows.HolmSignedRank_P=p15_math('holm',arows.SignedRank_P);
        aa{end+1}=arows; %#ok<AGROW>
    end
end
D=vertcat(dd{:});A=vertcat(aa{:});I=vertcat(ii{:});G=vertcat(gg{:});
diagnostics=vertcat(di{:});fitCurves=vertcat(fc{:});gainDiagnostics=vertcat(gd{:});
end
function T=groupRow(y,group,reader,condition,metric,outcome,role,O,Run)
% The original Paper15 engine used LPS minus DPS. The Direction column makes
% the sign explicit; a manuscript DPS-minus-LPS display must reverse bounds.
a=y(group=="LPS");b=y(group=="DPS");z=p15_math('welch',a,b,O);
z.ReaderID=reader;z.ConditionName=condition;z.Metric=metric;z.Outcome=outcome;
z.Direction="LPS minus DPS";z.GroupA="LPS";z.GroupB="DPS";z.InferenceRole=role;
z.ExpectedN_A=numel(a);z.ExpectedN_B=numel(b);z.MeanA=mean(a,'omitnan');z.MeanB=mean(b,'omitnan');
z.MedianA=median(a,'omitnan');z.MedianB=median(b,'omitnan');
[z.Status,z.Message,z.CompleteCohort]=swir.analysis_completeness(z.N_A+z.N_B,numel(y),Run,4);
if min(z.N_A,z.N_B)<2,z.Status="unavailable";z.Message="Welch requires at least two subjects in each group.";z.CompleteCohort=false;end
T=struct2table(z);
end
function [D,F,model]=regressionDisplay(subjects,ita,y,reader,condition,metric)
% Save plot values and pointwise HC3 mean-response intervals at analysis time.
% Figures consume these tables and do not refit models from locked results.
nAll=numel(y);fitted=nan(nAll,1);residual=fitted;model=[];
F=table(strings(0,1),strings(0,1),strings(0,1),zeros(0,1),zeros(0,1),zeros(0,1),zeros(0,1), ...
    'VariableNames',{'ReaderID','ConditionName','Metric','ITA','Fitted','HC3CIL','HC3CIU'});
use=isfinite(ita)&isfinite(y);x=ita(use)/10;yy=y(use);n=numel(x);
if n>=4 && numel(unique(x))>=2
    xc=mean(x);X=[ones(n,1),x-xc];beta=X\yy;err=yy-X*beta;
    Q=pinv(X'*X);h=sum((X*Q).*X,2);
    V=Q*(X'*(X.*(err./max(1-h,eps)).^2))*Q;
    fitted(use)=X*beta;residual(use)=err;
    grid=linspace(min(ita(use)),max(ita(use)),101)';XX=[ones(size(grid)),grid/10-xc];
    fit=XX*beta;se=sqrt(max(sum((XX*V).*XX,2),0));q=tinv(.975,n-2);
    F=table(repmat(reader,numel(grid),1),repmat(condition,numel(grid),1), ...
        repmat(metric,numel(grid),1),grid,fit,fit-q*se,fit+q*se, ...
        'VariableNames',{'ReaderID','ConditionName','Metric','ITA','Fitted','HC3CIL','HC3CIU'});
    model=struct('Intercept',beta(1)-beta(2)*xc,'SlopeSE',sqrt(max(V(2,2),0)),'MeanITA',10*xc);
end
D=table(repmat(reader,nAll,1),repmat(condition,nAll,1),repmat(metric,nAll,1), ...
    subjects,ita,y,fitted,residual,'VariableNames', ...
    {'ReaderID','ConditionName','Metric','Subject','ITA','Observed','Fitted','Residual'});
end
