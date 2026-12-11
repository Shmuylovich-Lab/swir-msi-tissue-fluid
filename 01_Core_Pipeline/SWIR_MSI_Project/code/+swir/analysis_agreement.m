function [I,B,P,M]=analysis_agreement(Run,T,Olap)
%ANALYSIS_AGREEMENT Four-reader absolute-agreement ICC and descriptive agreement.
% Bootstrap clusters are participant rows, retaining all four reader columns.
% Model masks are never inserted into the fixed four-human-reader ICC.
readers=string(Run.Config.Readers(:));subjects=string(Run.Subjects(:));
conditions=swir.measure_conditions();metrics=["DeltaE_CIE76","BhattacharyyaRGB"];
opts=struct('Seed',Run.Config.Seed,'nBoot',Run.Config.BootstrapN);ii={};bb={};pp={};mm={};
for c=1:numel(conditions)
    for e=1:numel(metrics)
        Y=nan(numel(subjects),numel(readers));
        for r=1:numel(readers),Y(:,r)=swir.analysis_vector(T,subjects,readers(r),conditions(c),metrics(e));end
        z=p15_math('icc',Y,opts);z.ConditionName=conditions(c);z.Metric=metrics(e);
        z.ExpectedN=numel(subjects);z.MissingN=z.ExpectedN-z.NSubjects;
        z.ReaderIDs=strjoin(readers,';');z.ICCDefinition="two-way absolute agreement single measure ICC(A,1)";
        z.CIMethod="participant-row percentile bootstrap; fixed reader columns";
        z.PrimarySelection=ismember(conditions(c),["iPhone_RGB","Encoded_SWIR_historicalStretch"]);
        [z.Status,z.Message,z.CompleteCohort]=swir.analysis_completeness(z.NSubjects,z.ExpectedN,Run,3);
        if numel(readers)~=4 || ~isfinite(z.ICC_A1)
            z.Status="unavailable";z.Message="Primary agreement requires four configured human readers and a finite ICC estimate.";z.CompleteCohort=false;
        end
        ii{end+1}=struct2table(z); %#ok<AGROW>
        for a=1:numel(readers)-1
            for b=a+1:numel(readers)
                use=isfinite(Y(:,a))&isfinite(Y(:,b));d=Y(use,a)-Y(use,b);m=(Y(use,a)+Y(use,b))/2;n=nnz(use);
                row=struct('ConditionName',conditions(c),'Metric',metrics(e),'ReaderA',readers(a),'ReaderB',readers(b), ...
                    'N',n,'ExpectedN',numel(subjects),'Bias',NaN,'BiasCIL',NaN,'BiasCIU',NaN, ...
                    'SDDifference',NaN,'LoALower',NaN,'LoAUpper',NaN,'Direction',"ReaderA minus ReaderB", ...
                    'Status',"unavailable",'Message',"",'CompleteCohort',false);
                if n>=2
                    pd=p15_math('paired',Y(:,a),Y(:,b),opts);row.Bias=pd.MeanDifference;
                    row.BiasCIL=pd.MeanCIL;row.BiasCIU=pd.MeanCIU;row.SDDifference=pd.SDDifference;
                    row.LoALower=row.Bias-1.96*row.SDDifference;row.LoAUpper=row.Bias+1.96*row.SDDifference;
                end
                [row.Status,row.Message,row.CompleteCohort]=swir.analysis_completeness(n,numel(subjects),Run);
                bb{end+1}=struct2table(row); %#ok<AGROW>
                pp{end+1}=table(subjects(use),repmat(conditions(c),n,1),repmat(metrics(e),n,1),repmat(readers(a),n,1), ...
                    repmat(readers(b),n,1),Y(use,a),Y(use,b),m,d, ...
                    'VariableNames',{'Subject','ConditionName','Metric','ReaderA','ReaderB','ValueA','ValueB','Mean','Difference'}); %#ok<AGROW>
            end
        end
    end
end
if ~isempty(Olap)
    keys=unique(Olap(:,{'ReaderA','ReaderB'}),'rows','stable');
    for j=1:height(keys)
        t=Olap(Olap.ReaderA==keys.ReaderA(j)&Olap.ReaderB==keys.ReaderB(j),:);
        a=t.LesionDice(isfinite(t.LesionDice));b=t.BackgroundDice(isfinite(t.BackgroundDice));
        z=struct('ReaderA',keys.ReaderA(j),'ReaderB',keys.ReaderB(j),'N',nnz(isfinite(t.LesionDice)&isfinite(t.BackgroundDice)), ...
            'ExpectedN',numel(subjects),'MedianLesionDice',NaN,'LesionDiceQ1',NaN,'LesionDiceQ3',NaN, ...
            'MedianBackgroundDice',NaN,'BackgroundDiceQ1',NaN,'BackgroundDiceQ3',NaN, ...
            'Status',"unavailable",'Message',"",'CompleteCohort',false);
        if ~isempty(a),q=prctile(a,[25 50 75]);z.LesionDiceQ1=q(1);z.MedianLesionDice=q(2);z.LesionDiceQ3=q(3);end
        if ~isempty(b),q=prctile(b,[25 50 75]);z.BackgroundDiceQ1=q(1);z.MedianBackgroundDice=q(2);z.BackgroundDiceQ3=q(3);end
        [z.Status,z.Message,z.CompleteCohort]=swir.analysis_completeness(z.N,z.ExpectedN,Run,1);
        mm{end+1}=struct2table(z); %#ok<AGROW>
    end
end
I=vertcat(ii{:});B=vertcat(bb{:});P=vertcat(pp{:});
if isempty(mm)
    M=table(strings(0,1),strings(0,1),zeros(0,1),'VariableNames',{'ReaderA','ReaderB','N'});
else,M=vertcat(mm{:});end
end
