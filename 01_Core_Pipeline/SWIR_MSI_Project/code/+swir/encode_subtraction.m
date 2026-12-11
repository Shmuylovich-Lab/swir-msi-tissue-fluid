function [signed,encoded,audit] = encode_subtraction(raw)
%ENCODE_SUBTRACTION Pure 850-reference subtraction, then per-band mat2gray.
% INPUT  raw: H x W x 6 finite preprocessed intensities, band order
%        [540 650 850 1200 1300 1600] nm; all bands share the same crop/grid.
% OUTPUT signed: I850 - Iband, retaining negative values (no clipping).
%        encoded: per-band [0,1] min-max for the five target bands.
%        The 850 nm slot is the ORIGINAL 850 image, matching v3 VIS/NIR
%        passthrough behavior; it is not a zero-valued encoded target.
% Full cropped-array extrema are used, independently of ROI masks.
validateattributes(raw,{'numeric'},{'real','finite','nonempty','3d'});
assert(size(raw,3)==6,'swir:BandCount','Expected six bands.');
raw=double(raw);signed=raw(:,:,3)-raw;encoded=zeros(size(raw));
labels=[540 650 850 1200 1300 1600];audit=struct([]);
for k=1:6
    D=signed(:,:,k); lo=min(D(:)); hi=max(D(:));
    if k==3
        J=raw(:,:,3);role="850_reference_passthrough";
    else
        J=mat2gray(D);role="subtracted_then_minmax";
    end
    encoded(:,:,k)=J;
    audit(k).WavelengthNM=labels(k);audit(k).Role=role;
    audit(k).SignedMin=lo;audit(k).SignedMax=hi;
    audit(k).NegativePixelCount=nnz(D<0);audit(k).DegenerateRange=(hi==lo);
    audit(k).OutputMin=min(J(:));audit(k).OutputMax=max(J(:));
    audit(k).EncodingOutlierReplacement=false;audit(k).EncodingClipping=false;
    audit(k).NormalizationDomain="entire_cropped_array";
end
end
