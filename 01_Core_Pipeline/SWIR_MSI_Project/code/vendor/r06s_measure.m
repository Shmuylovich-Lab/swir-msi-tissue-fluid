function [C,H]=r06s_measure(cache,L,B)
%R06S_MEASURE All remaining pixels; geometric QC never suppresses a metric.
% DeltaE needs one pixel in each ROI. Gaussian BD needs two and a valid fit.
% A BD failure is recorded separately and does not discard mean-color metrics.
    assert(islogical(L)&&islogical(B)&&isequal(size(L),size(B),cache.ImageSize)&& ...
        ~any(L(:)&B(:)),'r06s:Masks','Masks must be disjoint logical arrays on the rendered grid.');
    a=cache.RGB(L(:),:);b=cache.RGB(B(:),:);
    al=cache.Lab(L(:),:);bl=cache.Lab(B(:),:);
    assert(all(isfinite([a(:);b(:);al(:);bl(:)])),'r06s:Finite','Nonfinite measurement pixels.');
    z=struct('DeltaE_CIE76',NaN,'DeltaL',NaN,'DeltaA',NaN,'DeltaB',NaN, ...
        'BhattacharyyaRGB',NaN,'BestSingleChannelBD',NaN,'RGBMinusBestBD',NaN, ...
        'BD_R',NaN,'BD_G',NaN,'BD_B',NaN,'BD_MeanTerm',NaN,'BD_CovarianceTerm',NaN, ...
        'BD_RegularizationVariance',NaN,'RGB_BD_GainOverBestSingle',NaN, ...
        'MeanColorComputable',false,'BDComputable',false,'MeanColorStatus',"",'BDStatus',"");
    marginal=nan(3,1);mt=marginal;vt=marginal;
    if isempty(a)||isempty(b)
        z.MeanColorStatus="empty lesion or background after exclusions";
        z.BDStatus=z.MeanColorStatus;
    else
        da=mean(al,1)-mean(bl,1);
        z.DeltaE_CIE76=norm(da);z.DeltaL=da(1);z.DeltaA=da(2);z.DeltaB=da(3);
        z.MeanColorComputable=true;z.MeanColorStatus="measured";
        if min(size(a,1),size(b,1))<2
            z.BDStatus="fewer than two pixels in one ROI";
        else
            try
                [db,info]=bhattacharyyaDistanceGaussian(a,b);
                assert(isfield(info,'SingleChannelBD')&&info.Valid&&isfinite(db), ...
                    'r06s:BD','Corrected coherent joint/marginal BD helper did not return a valid fit.');
                marginal=info.SingleChannelBD(:);
                assert(numel(marginal)==3&&all(isfinite(marginal)),'r06s:BD','Invalid marginal BDs.');
                tol=1e-8*max([1;abs(db);abs(marginal)]);
                assert(db+tol>=max(marginal),'r06s:BD','Joint BD is below a component BD.');
                z.BhattacharyyaRGB=db;z.BestSingleChannelBD=max(marginal);
                z.RGBMinusBestBD=db-max(marginal);z.BD_R=marginal(1);z.BD_G=marginal(2);z.BD_B=marginal(3);
                z.BD_MeanTerm=info.MeanTerm;z.BD_CovarianceTerm=info.CovarianceTerm;
                z.BD_RegularizationVariance=info.RegularizationVariance;
                mt=info.SingleChannelMeanTerm(:);vt=info.SingleChannelCovarianceTerm(:);
                if max(marginal)>0,z.RGB_BD_GainOverBestSingle=db/max(marginal);end
                z.BDComputable=true;z.BDStatus="measured";
            catch ME
                % A malformed helper result can fail after some values have
                % been assigned. Never export a partially populated BD row.
                bdFields={'BhattacharyyaRGB','BestSingleChannelBD','RGBMinusBestBD', ...
                    'BD_R','BD_G','BD_B','BD_MeanTerm','BD_CovarianceTerm', ...
                    'BD_RegularizationVariance','RGB_BD_GainOverBestSingle'};
                for j=1:numel(bdFields),z.(bdFields{j})=NaN;end
                z.BDComputable=false;z.BDStatus="unavailable: "+string(ME.message);
                marginal=nan(3,1);mt=marginal;vt=marginal;
            end
        end
    end
    C=struct2table(z);
    if nargout<2,return;end
    rows=cell(3,1);names=["R";"G";"B"];
    for k=1:3
        q=struct('RGBChannel',names(k),'LesionMedian',NaN,'BackgroundMedian',NaN, ...
            'LesionMean',NaN,'BackgroundMean',NaN,'LesionSD',NaN,'BackgroundSD',NaN, ...
            'C_weber_median',NaN,'C_dark_median',NaN,'C_abs_median',NaN,'C_log_median',NaN, ...
            'CNR_dark_mean',NaN,'AbsoluteMedianDifference',NaN,'BhattacharyyaDistance',marginal(k), ...
            'BD_ParentRGB',z.BhattacharyyaRGB,'BD_RegularizationVariance',z.BD_RegularizationVariance, ...
            'BD_MeanTerm',mt(k),'BD_VarianceTerm',vt(k),'LesionAtZeroFraction',NaN, ...
            'BackgroundAtZeroFraction',NaN,'LesionAtOneFraction',NaN,'BackgroundAtOneFraction',NaN, ...
            'ValueDomain',"displayed component; not calibrated reflectance",'BDStatus',z.BDStatus);
        if ~isempty(a)&&~isempty(b)
            x=a(:,k);y=b(:,k);mx=median(x);my=median(y);sx=std(x);sy=std(y);
            q.LesionMedian=mx;q.BackgroundMedian=my;q.LesionMean=mean(x);q.BackgroundMean=mean(y);
            q.LesionSD=sx;q.BackgroundSD=sy;q.AbsoluteMedianDifference=abs(mx-my);
            if my~=0,q.C_weber_median=(mx-my)/my;q.C_dark_median=-q.C_weber_median;q.C_abs_median=abs(mx-my)/abs(my);end
            if mx>0&&my>0,q.C_log_median=log(my/mx);end
            if hypot(sx,sy)>0,q.CNR_dark_mean=(mean(y)-mean(x))/hypot(sx,sy);end
            q.LesionAtZeroFraction=mean(x==0);q.BackgroundAtZeroFraction=mean(y==0);
            q.LesionAtOneFraction=mean(x==1);q.BackgroundAtOneFraction=mean(y==1);
        end
        rows{k}=struct2table(q);
    end
    H=vertcat(rows{:});
end
