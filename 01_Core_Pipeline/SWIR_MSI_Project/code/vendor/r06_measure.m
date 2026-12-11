function [out,channel] = r06_measure(input,L,B)
%R06_MEASURE Cache an RGB/Lab image once, or measure it using two masks.
%
% cache = r06_measure(rgb)
% [colorRow,channelRows] = r06_measure(cache,lesionMask,backgroundMask)
%
% Images are rendered ONCE before ROI variation. No ROI-dependent stretching,
% normalization, smoothing, pixelwise exclusion of zeros, or pixel bootstrap.
% The corrected BD helper supplies components of one coherent joint model.
% Color statistics reproduce computeColorROIContrast for the same pixels.

    channel = table();
    if nargin == 1
        assert(isnumeric(input) && ndims(input)==3 && size(input,3)==3, ...
            'Expected an M x N x 3 displayed image.');
        % Image normalization is already done by the shared rendering helper.
        % Do not renormalize a crop or a masked image here.
        rgb = double(input);
        finite = isfinite(rgb);
        assert(all(rgb(finite)>=0 & rgb(finite)<=1), ...
            'Displayed RGB values must be in [0,1].');
        lab = rgb2lab(rgb);
        out = struct('RGB',reshape(rgb,[],3),'Lab',reshape(lab,[],3), ...
            'ImageSize',[size(rgb,1) size(rgb,2)]);
        return
    end
    cache = input;
    assert(isequal(size(L),cache.ImageSize,size(B)), 'Image/mask size mismatch.');
    assert(islogical(L) && islogical(B) && ~any(L(:)&B(:)), ...
        'Masks must be logical and disjoint.');
    a = cache.RGB(L(:),:); b = cache.RGB(B(:),:);
    al = cache.Lab(L(:),:); bl = cache.Lab(B(:),:);
    assert(size(a,1)>=2 && size(b,1)>=2, 'Not enough pixels.');
    assert(all(isfinite([a(:);b(:);al(:);bl(:)])), ...
        'Nonfinite pixels escaped the common support mask.');
    [db,info] = bhattacharyyaDistanceGaussian(a,b);
    assert(isfield(info,'SingleChannelBD') && info.Valid, ...
        'Install the corrected joint/marginal BD helper first.');
    marginal = info.SingleChannelBD(:);
    tol = 1e-8*max([1;abs(db);abs(marginal)]);
    assert(db+tol>=max(marginal), 'Joint BD is below a component BD.');
    da = mean(al,1)-mean(bl,1);
    color = struct('DeltaE_CIE76',sqrt(sum(da.^2)), ...
        'DeltaL',da(1),'DeltaA',da(2),'DeltaB',da(3), ...
        'BhattacharyyaRGB',db,'BestSingleChannelBD',max(marginal), ...
        'BD_R',marginal(1),'BD_G',marginal(2),'BD_B',marginal(3), ...
        'RGBMinusBestBD',db-max(marginal), ...
        'BD_MeanTerm',info.MeanTerm,'BD_CovarianceTerm',info.CovarianceTerm, ...
        'BD_RegularizationVariance',info.RegularizationVariance);
    color.RGB_BD_GainOverBestSingle = NaN;
    if max(marginal)>0, color.RGB_BD_GainOverBestSingle = db/max(marginal); end
    out = struct2table(color);

    names = ["R";"G";"B"];
    channelCells = cell(3,1);
    for k = 1:3
        x = a(:,k); y = b(:,k); mx = median(x); my = median(y);
        sx = std(x); sy = std(y);
        rr = struct('RGBChannel',names(k),'LesionMedian',mx, ...
            'BackgroundMedian',my,'LesionMean',mean(x),'BackgroundMean',mean(y), ...
            'LesionSD',sx,'BackgroundSD',sy,'C_weber_median',NaN, ...
            'C_dark_median',NaN,'C_abs_median',NaN,'C_log_median',NaN, ...
            'CNR_dark_mean',NaN,'AbsoluteMedianDifference',abs(mx-my), ...
            'BhattacharyyaDistance',marginal(k), ...
            'BD_ParentRGB',db,'BD_RegularizationVariance',info.RegularizationVariance, ...
            'BD_MeanTerm',info.SingleChannelMeanTerm(k), ...
            'BD_VarianceTerm',info.SingleChannelCovarianceTerm(k), ...
            'LesionAtZeroFraction',mean(x==0),'BackgroundAtZeroFraction',mean(y==0), ...
            'LesionAtOneFraction',mean(x==1),'BackgroundAtOneFraction',mean(y==1), ...
            'ValueDomain',"displayed component; not calibrated reflectance");
        if my~=0
            rr.C_weber_median = (mx-my)/my;
            rr.C_dark_median = -rr.C_weber_median;
            rr.C_abs_median = abs(mx-my)/abs(my);
        end
        if mx>0 && my>0, rr.C_log_median = log(my/mx); end
        if hypot(sx,sy)>0, rr.CNR_dark_mean = (mean(y)-mean(x))/hypot(sx,sy); end
        channelCells{k} = struct2table(rr);
    end
    channel = vertcat(channelCells{:});
end
