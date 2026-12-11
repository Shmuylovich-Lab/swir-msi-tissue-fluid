function [rgb, audit] = renderPseudocolorHistoricalStyle(imgStack, rgbChannelIndices, renderParams, applyHistoricalStretch)
%RENDERPSEUDOCOLORHISTORICALSTYLE Render RGB with optional channel audit.
%
% Existing calls with one output are unchanged.
% [rgb, audit] returns three audit structs (R, G, B) for a stretched image.
% For an unstretched image audit is empty: no histogram rule was evaluated.
%
% imgStack: cell array of six wavelength images.
% rgbChannelIndices: three indices into imgStack.
% renderParams: output from getHistoricalRenderParams.
% applyHistoricalStretch:
%   false: linearDisplayNormalize only, then assemble and clip RGB.
%          This branch does NOT perform outlier replacement.
%   true: filloutliers -> histogram handling -> stretchlim -> imadjust,
%         retaining the supplied channel-specific overrides.

    if numel(rgbChannelIndices) ~= 3
        error("rgbChannelIndices must contain exactly three indices.");
    end

    wantAudit = nargout > 1;
    if wantAudit
        audit = struct([]);
    end

    R0 = imgStack{rgbChannelIndices(1)};
    G0 = imgStack{rgbChannelIndices(2)};
    B0 = imgStack{rgbChannelIndices(3)};

    if applyHistoricalStretch

        if wantAudit
            [R, auditR] = renderChannelHistoricalStyle(R0, renderParams, renderParams.channelLimits.R);
            [G, auditG] = renderChannelHistoricalStyle(G0, renderParams, renderParams.channelLimits.G);
            [B, auditB] = renderChannelHistoricalStyle(B0, renderParams, renderParams.channelLimits.B);
            audit = [auditR auditG auditB];
            channelNames = ["R" "G" "B"];
            for k = 1:3
                audit(k).RGBChannel = channelNames(k);
                audit(k).SourceChannelIndex = rgbChannelIndices(k);
            end
        else
            R = renderChannelHistoricalStyle(R0, renderParams, renderParams.channelLimits.R);
            G = renderChannelHistoricalStyle(G0, renderParams, renderParams.channelLimits.G);
            B = renderChannelHistoricalStyle(B0, renderParams, renderParams.channelLimits.B);
        end

    else

        R = linearDisplayNormalize(R0);
        G = linearDisplayNormalize(G0);
        B = linearDisplayNormalize(B0);

    end

    rgb = cat(3, R, G, B);
    rgb = clip01(rgb);
end
