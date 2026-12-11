function [rgbOut,validOut,shift,method,landmarks] = s7g_early_display( ...
    rgb,valid,post,postValid,crop,subject,initialShift,review)
%S7G_EARLY_DISPLAY Optional integer translation of an early presentation image.
% [rgbOut,validOut,shift,method,landmarks] = s7g_early_display( ...
%     rgb,valid,post,postValid,crop,subject,[0 0],false)
%
% Images are full native-grid double RGB arrays. VALID and POSTVALID describe
% physical image coverage, not analysis exclusions. CROP is inclusive
% [x1 y1 x2 y2]. SHIFT is [dx dy] in native pixels: positive is right/down.
% With zero initial shift and REVIEW=false, RGB and VALID return unchanged.
%
% REVIEW=true opens CPSELECT on the early crop (after the initial shift) and
% the five-minute crop. Match at least two stable hair/skin landmarks. Closing
% without matched points retains the initial shift. Accepted corrections are
% median landmark translations rounded to whole native pixels. Final output
% is always translated directly from RGB, avoiding cumulative clipping.
%
% This helper changes presentation arrays only. It performs no interpolation,
% intensity adjustment, ROI modification or statistical calculation. Newly
% uncovered pixels are NaN with false coverage; the caller displays them white.

narginchk(6,8);
if nargin<7||isempty(initialShift),initialShift=[0 0];end
if nargin<8||isempty(review),review=false;end
checkImage(rgb,valid,'early');checkImage(post,postValid,'five-minute');
assert(isequal(size(rgb),size(post)),'swir:S7DisplayGrid', ...
    'Early and five-minute presentation images must share the native grid.');
validateattributes(crop,{'numeric'},{'real','finite','vector','numel',4,'integer','positive'});
crop=double(reshape(crop,1,4));
[h,w,~]=size(rgb);
assert(crop(1)<=crop(3)&&crop(2)<=crop(4)&&crop(3)<=w&&crop(4)<=h, ...
    'swir:S7DisplayCrop','The inclusive display crop must lie inside the image grid.');
validateattributes(initialShift,{'numeric'},{'real','finite','vector','numel',2,'integer'});
shift=double(reshape(initialShift,1,2));
assert(islogical(review)&&isscalar(review),'swir:S7DisplayReview','Review must be one logical value.');
subject=string(subject);
assert(isscalar(subject)&&~ismissing(subject)&&strlength(subject)>0, ...
    'swir:S7DisplaySubject','Provide one subject identifier.');

method="native_saved_grid";
if any(shift~=0),method="user_csv";end
landmarks=struct('Subject',subject,'ReviewRequested',review, ...
    'ReviewStatus',"not_requested",'InitialShiftXY',shift,'FinalShiftXY',shift, ...
    'CropInclusiveXYXY',crop,'MovingPoints',zeros(0,2),'FixedPoints',zeros(0,2), ...
    'MedianCorrectionXY',zeros(1,2),'AppliedCorrectionXY',zeros(1,2), ...
    'TranslationResidualPixels',zeros(0,1), ...
    'AgreementTolerancePixels',max(3,.04*(crop(3)-crop(1)+1)), ...
    'PointCoordinates',"crop-local pixels; moving points include initial shift");

if review
    assert(~isempty(which('cpselect')),'swir:S7DisplayDependency', ...
        'Landmark review requires cpselect from Image Processing Toolbox.');
    [moving,movingValid]=integerTranslate(rgb,valid,shift);
    moving=reviewCrop(moving,movingValid,crop);
    fixed=reviewCrop(post,postValid,crop);
    fprintf(['%s display review: early image on left, five-minute image on right.\n' ...
        'Match at least two stable hair/skin landmarks, then close the window.\n' ...
        'Closing without matched points retains the initial display shift.\n'],subject);
    [m,f]=cpselect(moving,fixed,'Wait',true);
    if isempty(m)&&isempty(f)
        landmarks.ReviewStatus="closed_without_matches";
    else
        assert(isnumeric(m)&&isnumeric(f)&&size(m,2)==2&&size(m,1)>=2&& ...
            isequal(size(m),size(f))&&all(isfinite(m(:)))&&all(isfinite(f(:))), ...
            'swir:S7DisplayLandmarks','Set at least two matched landmark pairs for %s.',subject);
        delta=f-m;correction=median(delta,1);
        residual=vecnorm(delta-correction,2,2);
        assert(max(residual)<=landmarks.AgreementTolerancePixels, ...
            'swir:S7DisplayLandmarks', ...
            'The landmarks for %s do not agree on a translation (maximum residual %.2f pixels).', ...
            subject,max(residual));
        applied=round(correction);shift=shift+applied;
        method="manually_reviewed_translation";
        landmarks.ReviewStatus="accepted_translation";
        landmarks.MovingPoints=double(m);landmarks.FixedPoints=double(f);
        landmarks.MedianCorrectionXY=double(correction);
        landmarks.AppliedCorrectionXY=double(applied);
        landmarks.TranslationResidualPixels=double(residual);
    end
end

[rgbOut,validOut]=integerTranslate(rgb,valid,shift);
landmarks.FinalShiftXY=shift;
end

function checkImage(rgb,valid,label)
assert(isa(rgb,'double')&&isreal(rgb)&&ndims(rgb)==3&&size(rgb,3)==3&& ...
    islogical(valid)&&ismatrix(valid)&&isequal(size(valid),[size(rgb,1) size(rgb,2)]), ...
    'swir:S7DisplayImage','The %s image must be double RGB with matching logical coverage.',label);
supported=rgb(repmat(valid,1,1,3));
assert(~isempty(supported)&&all(isfinite(supported))&&all(supported>=0&supported<=1), ...
    'swir:S7DisplayImage','The %s image needs finite [0,1] RGB values on its physical coverage.',label);
end

function [out,outValid]=integerTranslate(rgb,valid,shift)
% Direct index copy: no interpolation, wraparound, or modification of values.
if all(shift==0),out=rgb;outValid=valid;return,end
[h,w,~]=size(rgb);dx=shift(1);dy=shift(2);
out=nan(size(rgb),'like',rgb);outValid=false(size(valid));
x1=max(1,1+dx);x2=min(w,w+dx);y1=max(1,1+dy);y2=min(h,h+dy);
if x1>x2||y1>y2,return,end
xx=x1:x2;yy=y1:y2;
out(yy,xx,:)=rgb(yy-dy,xx-dx,:);
outValid(yy,xx)=valid(yy-dy,xx-dx);
end

function shown=reviewCrop(rgb,valid,crop)
yy=crop(2):crop(4);xx=crop(1):crop(3);shown=rgb(yy,xx,:);
missing=~valid(yy,xx)|~all(isfinite(shown),3);
shown(repmat(missing,1,1,3))=1;
end
