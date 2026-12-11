function [S,C,D]=analysis_roc(Run,T,M)
%ANALYSIS_ROC Known-site, pre/five-minute ROC on explicitly paired support.
% All nine conditions and joint/coherent-marginal BD are retained. Primary
% endpoints are DeltaE and joint BD; marginal analyses are supplementary.
% AUC contrasts resample the SAME subject draw for both conditions/components.
subjects=string(Run.Subjects(:));[ok,mi]=ismember(subjects,M.Subject);assert(all(ok));
groups=M.Group(mi);readers=swir.measure_readers(Run.Config);conditions=swir.measure_conditions();
metrics=["DeltaE_CIE76","BhattacharyyaRGB","BD_R","BD_G","BD_B"];
groupNames=["All","DPS","LPS"];O=struct('Seed',Run.Config.Seed,'nBoot',Run.Config.BootstrapN);
planned=swir.analysis_contrasts();ss={};cc={};dd={};
for r=1:numel(readers)
    reader=readers(r);
    pre=nan(numel(subjects),numel(conditions),numel(metrics));post=pre;
    for c=1:numel(conditions)
        for e=1:numel(metrics)
            pre(:,c,e)=swir.analysis_vector(T,subjects,reader,conditions(c),metrics(e),'pre');
            post(:,c,e)=swir.analysis_vector(T,subjects,reader,conditions(c),metrics(e),'five_min');
        end
    end
    for g=1:numel(groupNames)
        group=groupNames(g);use=true(size(subjects));if group~="All",use=groups==group;end
        expected=nnz(use);
        for c=1:numel(conditions)
            for e=1:numel(metrics)
                a=pre(use,c,e);b=post(use,c,e);valid=isfinite(a)&isfinite(b);a=a(valid);b=b(valid);n=numel(a);
                z=summaryTemplate(reader,conditions(c),metrics(e),group,n,expected);
                [z.Status,z.Message,z.CompleteCohort]=swir.analysis_completeness(n,expected,Run,4);
                if n>=4
                    [z.AUC,boot]=swir.analysis_auc_bootstrap(a,b,O);ci=prctile(boot,[2.5 97.5]);
                    z.AUCCIL=ci(1);z.AUCCIU=ci(2);z.BootstrapCIL=ci(1);z.BootstrapCIU=ci(2);
                    z.BootstrapAUCIntervalDegenerate=ci(1)==ci(2);
                    threshold=[Inf;flipud(unique([a;b]));-Inf];
                    tpr=mean(b'>=threshold,2);fpr=mean(a'>=threshold,2);m=numel(threshold);
                    cc{end+1}=table(repmat(reader,m,1),repmat(conditions(c),m,1),repmat(metrics(e),m,1), ...
                        repmat(group,m,1),threshold,fpr,tpr,tpr,1-fpr,(1:m)', ...
                        'VariableNames',{'ReaderID','ConditionName','Metric','Group','Threshold','FPR','TPR','Sensitivity','Specificity','PointOrder'}); %#ok<AGROW>
                end
                ss{end+1}=struct2table(z); %#ok<AGROW>
            end
        end
        for j=1:height(planned)
            ca=find(conditions==planned.ConditionA(j));cb=find(conditions==planned.ConditionB(j));
            for e=1:2
                z=difference(pre(use,ca,e),post(use,ca,e),pre(use,cb,e),post(use,cb,e), ...
                    reader,group,planned.ContrastID(j),"planned_condition",conditions(ca),conditions(cb),metrics(e),metrics(e),expected,O,Run);
                dd{end+1}=struct2table(z); %#ok<AGROW>
            end
        end
        % Compare each coherent joint RGB BD with its own marginal fits.
        for c=2:numel(conditions)
            for e=3:5
                z=difference(pre(use,c,2),post(use,c,2),pre(use,c,e),post(use,c,e),reader,group, ...
                    "Joint_RGB_minus_"+metrics(e),"joint_vs_component",conditions(c),conditions(c), ...
                    metrics(2),metrics(e),expected,O,Run);
                dd{end+1}=struct2table(z); %#ok<AGROW>
            end
        end
    end
    % Groups are disjoint: retain within-subject pre/post pairs, but resample
    % independently within each pigmentation stratum for group differences.
    for c=1:numel(conditions)
        for e=1:numel(metrics)
            a0=pre(groups=="DPS",c,e);a1=post(groups=="DPS",c,e);
            b0=pre(groups=="LPS",c,e);b1=post(groups=="LPS",c,e);
            va=isfinite(a0)&isfinite(a1);vb=isfinite(b0)&isfinite(b1);
            z=differenceTemplate(reader,"DPS_minus_LPS","DPS_minus_LPS","between_pigmentation_groups", ...
                conditions(c),conditions(c),metrics(e),metrics(e),nnz(va)+nnz(vb),numel(a0)+numel(b0));
            z.GroupA="DPS";z.GroupB="LPS";z.NSubjectsA=nnz(va);z.NSubjectsB=nnz(vb);
            z.CIMethod="stratified participant-pair percentile bootstrap; independent groups";
            [z.Status,z.Message,z.CompleteCohort]=swir.analysis_completeness(z.NSubjects,z.ExpectedN,Run,8);
            if min(nnz(va),nnz(vb))>=4
                [z.AUCA,ba]=swir.analysis_auc_bootstrap(a0(va),a1(va),O);
                ob=O;ob.Seed=O.Seed+1;[z.AUCB,bb]=swir.analysis_auc_bootstrap(b0(vb),b1(vb),ob);
                z.AUCDifference=z.AUCA-z.AUCB;ci=prctile(ba-bb,[2.5 97.5]);z.CIL=ci(1);z.CIU=ci(2);
                z.BootstrapIntervalDegenerate=ci(1)==ci(2);
            else
                z.Status="unavailable";z.CompleteCohort=false;z.Message="At least four complete pre/post pairs per pigmentation group required.";
            end
            dd{end+1}=struct2table(z); %#ok<AGROW>
        end
    end
end
S=vertcat(ss{:});D=vertcat(dd{:});
if isempty(cc)
    C=table(strings(0,1),strings(0,1),strings(0,1),strings(0,1),zeros(0,1),zeros(0,1),zeros(0,1),zeros(0,1),zeros(0,1),zeros(0,1), ...
        'VariableNames',{'ReaderID','ConditionName','Metric','Group','Threshold','FPR','TPR','Sensitivity','Specificity','PointOrder'});
else,C=vertcat(cc{:});end
end
function z=summaryTemplate(reader,condition,metric,group,n,expected)
z=struct('ReaderID',reader,'ConditionName',condition,'Metric',metric,'Group',group, ...
    'NSubjects',n,'N',n,'NPre',n,'NPost',n,'ExpectedN',expected,'MissingN',expected-n, ...
    'AUC',NaN,'AUCCIL',NaN,'AUCCIU',NaN,'BootstrapCIL',NaN,'BootstrapCIU',NaN, ...
    'BootstrapAUCIntervalDegenerate',false,'ScoreDirection',"higher is post; never flipped", ...
    'CIMethod',"participant-pair percentile bootstrap",'MeasurementSet',"matched_pre_five_min_support", ...
    'Status',"unavailable",'Message',"",'CompleteCohort',false);
end
function z=difference(a0,a1,b0,b1,reader,group,id,type,ca,cb,ma,mb,expected,O,Run)
valid=isfinite(a0)&isfinite(a1)&isfinite(b0)&isfinite(b1);n=nnz(valid);
z=differenceTemplate(reader,group,id,type,ca,cb,ma,mb,n,expected);
[z.Status,z.Message,z.CompleteCohort]=swir.analysis_completeness(n,expected,Run,4);
if n<4,return;end
% These two calls deliberately receive the same seed and ordered subject
% subset. Thus their complete bootstrap index matrices are identical.
[z.AUCA,ba]=swir.analysis_auc_bootstrap(a0(valid),a1(valid),O);
[z.AUCB,bb]=swir.analysis_auc_bootstrap(b0(valid),b1(valid),O);
z.AUCDifference=z.AUCA-z.AUCB;ci=prctile(ba-bb,[2.5 97.5]);
z.CIL=ci(1);z.CIU=ci(2);z.BootstrapIntervalDegenerate=ci(1)==ci(2);
end
function z=differenceTemplate(reader,group,id,type,ca,cb,ma,mb,n,expected)
z=struct('ReaderID',reader,'Group',group,'ContrastID',id,'ComparisonType',type, ...
    'ConditionA',ca,'ConditionB',cb,'MetricA',ma,'MetricB',mb,'GroupA',group,'GroupB',group, ...
    'NSubjects',n,'NSubjectsA',n,'NSubjectsB',n,'ExpectedN',expected,'MissingN',expected-n, ...
    'AUCA',NaN,'AUCB',NaN,'AUCDifference',NaN,'CIL',NaN,'CIU',NaN, ...
    'BootstrapIntervalDegenerate',false,'CIMethod',"same participant draws for both conditions/components", ...
    'Status',"unavailable",'Message',"",'CompleteCohort',false);
end
