function plan = figure2_marker_crop_plan(track, frameTimes)
%FIGURE2_MARKER_CROP_PLAN Describe the exact, native-resolution panel B tiles.
% Rows follow frameTimes, columns are SWIR1300 and iPhone. All stored
% coordinates and frame indices are zero-based on the 3840x2160 composite.
arguments
    track table
    frameTimes (1,:) double = [0 10 40]
end
required = ["elapsed_time_s","source_time_s","modality","status","frame_0based", ...
    "measurement_x_source_px","measurement_y_source_px"];
assert(all(ismember(required,string(track.Properties.VariableNames))), ...
    'Figure2:Trajectory','The exact Figure 2 frame selection table is incomplete.');
assert(~isempty(frameTimes) && all(isfinite(frameTimes)) && issorted(frameTimes) && ...
    numel(frameTimes)==numel(unique(frameTimes)), ...
    'Figure2:FrameTimes','Give unique video times in chronological order.');

clock = figure2_elapsed_clock();
[times,sourceTimes,frames] = figure2_validate_frame_clock(track,clock);
centersX = figure2_numbers(track.measurement_x_source_px);
centersY = figure2_numbers(track.measurement_y_source_px);
modality = string(track.modality);
modNames = ["SWIR1300","iPhone"];
tileWidth = 896;
tileHeight = 736;
template = struct('cx',0,'cy',0,'x0',0,'y0',0,'frame_0based',0,'stem',"", ...
    'source_time_s',0,'elapsed_time_s',0,'modality',"",'width',tileWidth,'height',tileHeight);
plan = repmat(template,numel(frameTimes),2);
for j = 1:numel(frameTimes)
    t = frameTimes(j);
    [known,which] = ismember(t,clock.frameTimes);
    for k = 1:2
        row = find(abs(times-t)<1e-7 & modality==modNames(k));
        assert(isscalar(row),'Figure2:FrameTime', ...
            'No unique %s trajectory record at %g s.',char(modNames(k)),t);
        assert(string(track.status(row))=="tracked",'Figure2:FrameStatus', ...
            'The frame at %g s is not a tracked frame for %s.',t,char(modNames(k)));
        item = template;
        item.frame_0based = frames(row);
        if known
            assert(item.frame_0based==clock.sourceFrameIndices(which),'Figure2:FrameIndex', ...
                'Unexpected source frame for %s at elapsed %g s.',char(modNames(k)),t);
        end
        item.cx = centersX(row);
        item.cy = centersY(row);
        assert(all(isfinite([item.cx,item.cy])),'Figure2:ROI', ...
            'Invalid source-pixel ROI center for %s at elapsed %g s.',char(modNames(k)),t);
        item.x0 = round(item.cx)-tileWidth/2;
        item.y0 = round(item.cy)-tileHeight/2;
        assert(item.x0 >= (k-1)*1920 && item.x0+tileWidth <= k*1920 && ...
            item.y0 >= 0 && item.y0+tileHeight <= 2160,'Figure2:CropBounds', ...
            'The crop falls outside the source panel for %s at elapsed %g s.',char(modNames(k)),t);
        item.modality = modNames(k);
        item.stem = item.modality+"_"+replace(string(sprintf('%g',t)),".","p")+"s";
        item.elapsed_time_s = t;
        item.source_time_s = sourceTimes(row);
        plan(j,k) = item;
    end
    assert(plan(j,1).frame_0based==plan(j,2).frame_0based,'Figure2:FrameIndex', ...
        'The two modalities must use the same zero-based source frame at elapsed %g s.',t);
end
end
