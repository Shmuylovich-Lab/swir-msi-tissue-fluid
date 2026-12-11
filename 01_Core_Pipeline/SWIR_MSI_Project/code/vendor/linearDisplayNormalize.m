function J = linearDisplayNormalize(I)
%LINEARDISPLAYNORMALIZE Minimal display normalization for no-stretch images.
%
% This function intentionally does not use:
%   - filloutliers
%   - histogram cutoff
%   - stretchlim
%   - imadjust
%
% It only uses mat2gray so the channel can be displayed in an RGB image.
% This defines the no-historical-stretch condition.

    I = double(squeeze(I));

    if all(~isfinite(I(:)))
        J = zeros(size(I));
        return
    end

    J = mat2gray(I);
    J = clip01(J);
end