function figure2_write_marker_crops(folder,plan,crops,videoPath,sourceHash)
%FIGURE2_WRITE_MARKER_CROPS Save unmarked native PNGs and exact provenance.
arguments
    folder (1,1) string
    plan struct
    crops cell
    videoPath (1,1) string = ""
    sourceHash (1,1) string = ""
end
assert(~isempty(plan) && isequal(size(plan),size(crops)), ...
    'Figure2:Cache','The decoded crop list does not match its plan.');
for j=1:numel(plan)
    p=plan(j);
    assert(isa(crops{j},'uint8') && isequal(size(crops{j}),[p.height p.width 3]), ...
        'Figure2:Cache','Missing or invalid native RGB crop: %s.',p.stem);
end
if ~isfolder(folder),mkdir(folder);end
for j=1:numel(plan)
    p=plan(j);
    png=p.stem+".png";
    imwrite(crops{j},fullfile(folder,png));
    rows(j)=struct('elapsed_time_s',p.elapsed_time_s,'source_time_s',p.source_time_s, ...
        'source_frame_0based',p.frame_0based,'modality',p.modality,'png',png, ...
        'crop_x_source_0based',p.x0,'crop_y_source_0based',p.y0, ...
        'crop_width_px',p.width,'crop_height_px',p.height, ...
        'center_x_source_0based',p.cx,'center_y_source_0based',p.cy); %#ok<AGROW>
end
meta=struct('source_video',videoPath,'source_sha256',sourceHash, ...
    'extraction','MATLAB VideoReader sequential readFrame; native RGB crops', ...
    'panels',rows);
manifest=fullfile(folder,"figure_2_panel_provenance.json");
fid=fopen(manifest,'w');
assert(fid~=-1,'Figure2:Cache','Could not write %s.',manifest);
c=onCleanup(@()fclose(fid)); %#ok<NASGU>
fprintf(fid,'%s\n',jsonencode(meta,'PrettyPrint',true));
end
