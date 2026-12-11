function [crops, plan] = figure2_get_marker_crops(videoPath, track, frameTimes, cacheFolders)
%FIGURE2_GET_MARKER_CROPS Get exact panel B RGB crops without seeking.
% Manifest-checked raw PNG caches are tried in the order supplied. Only
% missing tiles need the fallback, which counts sequentially decoded
% frames from zero using VideoReader.readFrame, matching photometry.
arguments
    videoPath (1,1) string
    track table
    frameTimes (1,:) double = [0 10 40]
    cacheFolders (1,:) string = strings(1,0)
end

plan = figure2_marker_crop_plan(track,frameTimes);
crops = cell(size(plan));
for folder = cacheFolders
    if folder=="" || ~isfolder(folder), continue; end
    manifestPath = fullfile(folder,"figure_2_panel_provenance.json");
    if ~isfile(manifestPath), continue; end
    try
        manifest = jsondecode(fileread(manifestPath));
    catch
        continue
    end
    for i = find(cellfun(@isempty,crops(:))).'
        entry = plan(i);
        if ~containsCrop(manifest,entry), continue; end
        tilePath = fullfile(folder,entry.stem+".png");
        if ~isfile(tilePath), continue; end
        try
            tile = imread(tilePath);
            if isa(tile,'uint8') && isequal(size(tile),[entry.height entry.width 3])
                crops{i} = tile;
            end
        catch
            % A later cache or the original video can recover this tile.
        end
    end
end

need = find(cellfun(@isempty,crops(:)));
if isempty(need), return; end
if videoPath==""
    error('Figure2:MarkerCropCache', ...
        ['No verified crop for %s at elapsed %g s (source frame %d). ' ...
         'Supply the original MP4 for sequential extraction.'], ...
        char(plan(need(1)).modality),plan(need(1)).elapsed_time_s,plan(need(1)).frame_0based);
end
if ~isfile(videoPath)
    error('Figure2:MarkerVideoPath','Cannot find the source video: %s',char(videoPath));
end
try
    video = VideoReader(videoPath);
catch ME
    err = MException('Figure2:MarkerVideoOpen','VideoReader could not open %s: %s', ...
        char(videoPath),ME.message);
    throwAsCaller(addCause(err,ME));
end
assert(video.Width==3840 && video.Height==2160 && abs(video.FrameRate-30)<1e-3, ...
    'Figure2:Video','Use the original 3840 x 2160 synchronized 30 fps composite.');

src = -1;
for target = unique([plan(need).frame_0based])
    while src<target
        try
            if ~hasFrame(video)
                error('Figure2:MarkerVideoEOF','The video ended after source frame %d.',src);
            end
            image = readFrame(video);
        catch ME
            err = MException('Figure2:MarkerVideoDecode', ...
                ['Sequential decode failed at source frame %d while seeking panel B frame %d in %s: %s. ' ...
                 'Use matching cached PNGs or export panels C and D separately.'], ...
                src+1,target,char(videoPath),ME.message);
            throwAsCaller(addCause(err,ME));
        end
        src = src+1;
    end
    assert(isa(image,'uint8') && isequal(size(image),[2160 3840 3]), ...
        'Figure2:MarkerFrameShape','Expected an 8-bit RGB 3840 x 2160 frame at source index %d.',target);
    for i = need([plan(need).frame_0based]==target).'
        p = plan(i);
        crops{i} = image(p.y0+(1:p.height),p.x0+(1:p.width),:);
    end
end
end

function tf = containsCrop(manifest,p)
required = {'elapsed_time_s','source_frame_0based','modality','crop_x_source_0based', ...
    'crop_y_source_0based','crop_width_px','crop_height_px'};
tf = false;
if ~isstruct(manifest) || ~isfield(manifest,'panels') || ~isstruct(manifest.panels) || ...
        ~all(isfield(manifest.panels,required))
    return
end
match = 0;
for panel = reshape(manifest.panels,1,[])
    if isequal(panel.source_frame_0based,p.frame_0based) && ...
            isequal(panel.modality,char(p.modality)) && ...
            isequal(panel.crop_x_source_0based,p.x0) && isequal(panel.crop_y_source_0based,p.y0) && ...
            isequal(panel.crop_width_px,p.width) && isequal(panel.crop_height_px,p.height) && ...
            isscalar(panel.elapsed_time_s) && isnumeric(panel.elapsed_time_s) && ...
            abs(panel.elapsed_time_s-p.elapsed_time_s)<1e-7
        match = match+1;
    end
end
tf = match==1;
end
