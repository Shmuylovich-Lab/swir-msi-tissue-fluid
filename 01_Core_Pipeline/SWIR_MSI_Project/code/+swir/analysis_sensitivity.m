function [T,S,R]=analysis_sensitivity(Run,V)
%ANALYSIS_SENSITIVITY Frozen-policy final-SWIR minus photograph sensitivity.
% Policy ranges are robustness summaries, not confidence intervals. Bootstrap
% intervals in T resample subjects within a FIXED policy, not policy variants.
readers=swir.measure_readers(Run.Config);subjects=string(Run.Subjects(:));
metrics=["DeltaE_CIE76","BhattacharyyaRGB"];ca="Encoded_SWIR_historicalStretch";cb="iPhone_RGB";
opts=struct('Seed',Run.Config.Seed,'nBoot',Run.Config.BootstrapN);tt={};ss={};rr={};
for r=1:numel(readers)
    reader=readers(r);variants=unique(V.VariantID(V.ReaderID==reader),'stable');
    for e=1:numel(metrics)
        gains=nan(numel(subjects),numel(variants));
        means=nan(numel(variants),1);completePolicies=false(numel(variants),1);
        for v=1:numel(variants)
            a=swir.analysis_vector(V,subjects,reader,ca,metrics(e),'five_min',variants(v));
            b=swir.analysis_vector(V,subjects,reader,cb,metrics(e),'five_min',variants(v));
            gains(:,v)=a-b;z=p15_math('paired',a,b,opts);means(v)=z.MeanDifference;
            z.ReaderID=reader;z.VariantID=variants(v);z.Metric=metrics(e);z.ConditionA=ca;z.ConditionB=cb;
            z.ExpectedN=numel(subjects);z.MissingN=z.ExpectedN-z.N;
            z.LesionPolicyID="";z.BackgroundPolicyID="";z.LesionOffsetFraction=NaN;z.GapFraction=NaN;z.WidthFraction=NaN;z.AngleDeg=NaN;
            ix=find(V.ReaderID==reader&V.VariantID==variants(v),1);
            for f=["LesionPolicyID","BackgroundPolicyID","LesionOffsetFraction","GapFraction","WidthFraction","AngleDeg"]
                if ismember(f,string(V.Properties.VariableNames))&&~isempty(ix),z.(f)=V.(f)(ix);end
            end
            z.CIMethod="subject-pair percentile bootstrap within fixed ROI policy";
            [z.Status,z.Message,z.CompleteCohort]=swir.analysis_completeness(z.N,z.ExpectedN,Run);
            completePolicies(v)=z.N==z.ExpectedN;
            tt{end+1}=struct2table(z); %#ok<AGROW>
        end
        for s=1:numel(subjects)
            a=gains(s,:);finite=isfinite(a);x=a(finite);
            z=struct('ReaderID',reader,'Subject',subjects(s),'Metric',metrics(e),'ConditionA',ca,'ConditionB',cb, ...
                'PoliciesAvailable',numel(variants),'PoliciesComputable',nnz(finite),'MinimumGain',NaN,'MaximumGain',NaN, ...
                'MedianGain',NaN,'PositiveFraction',NaN,'NegativeFraction',NaN,'TieFraction',NaN, ...
                'SummaryType',"within-subject policy range; not a confidence interval");
            if ~isempty(x)
                z.MinimumGain=min(x);z.MaximumGain=max(x);z.MedianGain=median(x);
                z.PositiveFraction=mean(x>0);z.NegativeFraction=mean(x<0);z.TieFraction=mean(x==0);
            end
            ss{end+1}=struct2table(z); %#ok<AGROW>
        end
        x=means(isfinite(means));z=struct('ReaderID',reader,'Metric',metrics(e), ...
            'ConditionA',ca,'ConditionB',cb,'PoliciesAvailable',numel(variants),'PoliciesWithCompleteSubjects',nnz(completePolicies), ...
            'PoliciesWithFiniteEstimate',numel(x),'MinimumMeanGain',NaN,'MaximumMeanGain',NaN,'PositiveMeanGainFraction',NaN, ...
            'SummaryType',"across-policy range of cohort mean gains; not a confidence interval");
        if ~isempty(x),z.MinimumMeanGain=min(x);z.MaximumMeanGain=max(x);z.PositiveMeanGainFraction=mean(x>0);end
        rr{end+1}=struct2table(z); %#ok<AGROW>
    end
end
T=vertcat(tt{:});S=vertcat(ss{:});R=vertcat(rr{:});
end
