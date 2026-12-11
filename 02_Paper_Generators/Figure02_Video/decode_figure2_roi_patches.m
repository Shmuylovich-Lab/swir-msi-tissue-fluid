function patches=decode_figure2_roi_patches(videoPath,T,cfg,markerCacheFolder,sourceHash)
%DECODE_FIGURE2_ROI_PATCHES Read one coded-luma patch for each tracked ROI.
% Maps the native 3840x2160 composite to the 960x540 working grid using
% nonoverlapping 4-by-4 source-pixel means before applying luma weights.
% Crop locations are in zero-based composite pixel coordinates.
arguments
    videoPath (1,1) string
    T table
    cfg (1,1) struct
    markerCacheFolder (1,1) string = ""
    sourceHash (1,1) string = ""
end
v=VideoReader(videoPath);
assert(v.Width==3840 && v.Height==2160 && abs(v.FrameRate-30)<1e-3, ...
    'Figure2:VideoFormat','Expected the original 3840 x 2160, 30 fps composite.');
models=cfg.geometry.modalities;
side=string(T.modality)=="iPhone";
radius=zeros(height(T),1);
for m=1:numel(models)
    is=string(T.modality)==string(models(m).name);
    radius(is)=max(94,ceil(models(m).bg_outer_radius)+2);
end
center=([double(T.measurement_x_source_px),double(T.measurement_y_source_px)]-1.5)/4;
keep=find(string(T.status)=="tracked");
byFrame=T.frame_0based(keep);
assert(issorted(byFrame),'Figure2:FrameOrder','Sort observations by source frame before decoding.');
patches=cell(height(T),1);
markerPlan=[];
crops={};
if markerCacheFolder~=""
    clock=figure2_elapsed_clock();
    markerPlan=figure2_marker_crop_plan(T(T.is_marker,:),clock.frameTimes);
    crops=cell(size(markerPlan));
end
src=-1;
j=1;
while j<=numel(keep) && hasFrame(v)
    F=readFrame(v);
    src=src+1;
    if src~=byFrame(j),continue,end
    if ~isempty(markerPlan)
        for q=find([markerPlan.frame_0based]==src)
            p=markerPlan(q);
            crops{q}=F(p.y0+(1:736),p.x0+(1:896),:);
        end
    end
    while j<=numel(keep) && byFrame(j)==src
        k=keep(j);
        half=radius(k);
        x0=max(480*side(k),floor(center(k,1))-half);
        x1=min(480*(1+side(k))-1,ceil(center(k,1))+half);
        y0=max(0,floor(center(k,2))-half);
        y1=min(539,ceil(center(k,2))+half);
        assert(x1>=x0 && y1>=y0,'Figure2:ROIOutside','ROI center is outside the image at frame %d.',src);
        rgb=binRGB(F,x0,x1,y0,y1);
        y=single((.2126*rgb(:,:,1)+.7152*rgb(:,:,2)+.0722*rgb(:,:,3))/255);
        patches{k}=struct('luma',y,'x0',x0,'y0',y0);
        j=j+1;
    end
end
assert(j>numel(keep),'Figure2:VideoLength','Source video ended before all listed ROI frames were decoded.');
if ~isempty(markerPlan)
    figure2_write_marker_crops(markerCacheFolder,markerPlan,crops,videoPath,sourceHash);
end
end

function rgb=binRGB(F,x0,x1,y0,y1)
ny=y1-y0+1;nx=x1-x0+1;
assert(isa(F,'uint8') && size(F,3)==3,'Figure2:DecodedFormat', ...
    'Expected 8-bit RGB frames from VideoReader.');
C=double(F(4*y0+(1:4*ny),4*x0+(1:4*nx),:));
C=reshape(C,4,ny,4,nx,3);
rgb=reshape(round(mean(mean(C,1),3)),ny,nx,3);
end
