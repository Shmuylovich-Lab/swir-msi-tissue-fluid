function [J, audit] = renderChannelHistoricalStyle(I, renderParams, overrideLimits)
%RENDERCHANNELHISTORICALSTYLE Validated channel rendering with optional audit.
%
% Existing one-output calls retain exactly the same rendering sequence:
% double -> filloutliers -> conditional histogram handling -> stretchlim
% -> optional channel limits override -> imadjust -> clip01.
%
% [J, audit] additionally compares the implemented histogram handling with
% direct stretchlim on the same outlier-filled channel. Both renderings use
% the same override, if supplied. Diagnostics do not alter the output image.
% This helper does not add normalization; input preparation stays upstream.

    wantAudit = nargout > 1;
    I = double(squeeze(I));

    J = filloutliers(I, renderParams.thres_fill, "median", ...
        ThresholdFactor=renderParams.thres_fact);

    if wantAudit
        preparedChannel = J;
    end

    [N, edges] = histcounts(J);
    diffN = diff(N);
    histogramTriggered = any(diffN > renderParams.count_lim);

    if histogramTriggered

        idxs_above = find(diffN > renderParams.count_lim);
        idxs_above = idxs_above(1);

        value_low_cut = edges(idxs_above + 2);

        Jmask = J;
        Jmask(J <= value_low_cut) = 0;

        nz = nonzeros(Jmask);

        if isempty(nz)
            mnz = mean(J(:), "omitnan");
        else
            mnz = mean(nz);
        end

        Jmask(J <= value_low_cut) = mnz;

        adj_lim = stretchlim(Jmask, [renderParams.low_per renderParams.high_per]);

    else

        adj_lim = stretchlim(J, [renderParams.low_per renderParams.high_per]);

    end

    low_adj = adj_lim(1);
    high_adj = adj_lim(2);

    if ~isempty(overrideLimits)
        low_adj = overrideLimits(1);
        high_adj = overrideLimits(2);
    end

    J = imadjust(J, [low_adj high_adj]);
    J = clip01(J);

    if wantAudit
        % Direct percentiles before any override: did the histogram affect
        % limit estimation? No outlier settings or image preparation change.
        directLimits = stretchlim(preparedChannel, ...
            [renderParams.low_per renderParams.high_per]);

        % Compare final output with histogram handling disabled, preserving
        % any supplied override in BOTH outputs.
        noHistogramLimits = directLimits(:).';
        if ~isempty(overrideLimits)
            noHistogramLimits = [overrideLimits(1) overrideLimits(2)];
        end
        directOutput = imadjust(preparedChannel, noHistogramLimits);
        directOutput = clip01(directOutput);

        changedPixels = (J ~= directOutput) & ...
            ~(isnan(J) & isnan(directOutput));
        absChange = abs(J - directOutput);
        finiteChange = absChange(isfinite(absChange));
        if isempty(finiteChange)
            maxAbsChange = NaN;
            meanAbsChange = NaN;
        else
            maxAbsChange = max(finiteChange);
            meanAbsChange = mean(finiteChange);
        end

        audit = struct();
        audit.FillMethod = string(renderParams.thres_fill);
        audit.OutlierThresholdFactor = renderParams.thres_fact;
        audit.LowerPercentileFraction = renderParams.low_per;
        audit.UpperPercentileFraction = renderParams.high_per;
        audit.CountLim = renderParams.count_lim;
        audit.HistogramTriggered = histogramTriggered;
        if isempty(diffN)
            audit.MaxCountJump = NaN;
        else
            audit.MaxCountJump = max(diffN);
        end
        audit.HistogramBinCount = numel(N);
        audit.FirstTriggerIndex = NaN;
        audit.IntensityCutoff = NaN;
        audit.PixelsReplacedForLimits = 0;
        audit.FractionReplacedForLimits = 0;
        audit.ReplacementIntensity = NaN;
        audit.RemainingNonzeroCount = NaN;
        audit.UsedMeanFallback = false;
        if histogramTriggered
            audit.FirstTriggerIndex = idxs_above;
            audit.IntensityCutoff = value_low_cut;
            audit.PixelsReplacedForLimits = nnz(preparedChannel <= value_low_cut);
            audit.FractionReplacedForLimits = ...
                audit.PixelsReplacedForLimits / numel(preparedChannel);
            audit.ReplacementIntensity = mnz;
            audit.RemainingNonzeroCount = numel(nz);
            audit.UsedMeanFallback = isempty(nz);
        end
        audit.DirectLow = directLimits(1);
        audit.DirectHigh = directLimits(2);
        audit.EstimatedLow = adj_lim(1);
        audit.EstimatedHigh = adj_lim(2);
        audit.OverrideApplied = ~isempty(overrideLimits);
        audit.AppliedLow = low_adj;
        audit.AppliedHigh = high_adj;
        audit.NoHistogramAppliedLow = noHistogramLimits(1);
        audit.NoHistogramAppliedHigh = noHistogramLimits(2);
        audit.EstimatedLimitsChanged = ...
            ~isequaln(adj_lim(:), directLimits(:));
        audit.AppliedLimitsChanged = ...
            ~isequaln([low_adj high_adj], noHistogramLimits);
        audit.OutputChanged = any(changedPixels(:));
        audit.ChangedPixelCount = nnz(changedPixels);
        audit.FractionPixelsChanged = nnz(changedPixels) / numel(J);
        audit.MaxAbsPixelChange = maxAbsChange;
        audit.MeanAbsPixelChange = meanAbsChange;
    end
end
