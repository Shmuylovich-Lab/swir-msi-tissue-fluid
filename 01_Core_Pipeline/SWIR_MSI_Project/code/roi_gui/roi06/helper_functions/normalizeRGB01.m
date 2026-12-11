function rgbOut = normalizeRGB01(rgbIn)
%NORMALIZERGB01 Convert RGB image to double in [0,1].
%
% Behavior:
%   - integer RGB images are converted with im2double
%   - floating images already in [0,1] are clipped to [0,1]
%   - floating images in [0,255] are divided by 255
%   - other floating ranges are linearly normalized per image using mat2gray
%
% This is intended for displayed RGB/color images, not raw quantitative
% wavelength-channel analysis.

    if isinteger(rgbIn) || islogical(rgbIn)
        rgbOut = im2double(rgbIn);
        rgbOut = min(max(rgbOut, 0), 1);
        return
    end

    rgbOut = double(rgbIn);

    finiteVals = rgbOut(isfinite(rgbOut));

    if isempty(finiteVals)
        rgbOut = zeros(size(rgbOut));
        return
    end

    mn = min(finiteVals);
    mx = max(finiteVals);

    if mn >= 0 && mx <= 1
        rgbOut = min(max(rgbOut, 0), 1);
        return
    end

    if mn >= 0 && mx <= 255
        rgbOut = rgbOut ./ 255;
        rgbOut = min(max(rgbOut, 0), 1);
        return
    end

    warning("RGB image has unexpected range [%.6g, %.6g]. Applying mat2gray to full RGB array.", ...
        mn, mx);

    rgbOut = mat2gray(rgbOut);
    rgbOut = min(max(rgbOut, 0), 1);
end