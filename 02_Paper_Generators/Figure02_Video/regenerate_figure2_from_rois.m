function result = regenerate_figure2_from_rois(videoPath, outFolder, opt)
%REGENERATE_FIGURE2_FROM_ROIS Re-measure contrast and area from the video.
%   result = regenerate_figure2_from_rois(videoPath, outFolder)
%   Decodes the video, applies saved ROI geometry, regenerates the CSVs
%   and exports individual Figure 2 panels B–D. No prior measurement tables
%   or Python installation are needed.
%
%   regenerate_figure2_from_rois(videoPath, "contrast_only", ...
%       MeasureArea=false, ExportPanels=false)
%
%   InputFolder supplies the study settings and ROI files. By default the
%   function reads them beside this file. Explicit file arguments override
%   individual default paths.
%   Optional name-value inputs: InputFolder, ROIFile, MarkerROIFile, GeometryFile,
%   NeedleMaskFile, MeasureArea, ExportPanels, IncludeFrames, and VerifyVideo. To change an
%   ROI for the published analysis, update its exact-frame coordinates too.
%   The main time series and exact image frames have separate input tables.
arguments
    videoPath (1,1) string
    outFolder (1,1) string = "Figure2_regenerated"
    opt.InputFolder (1,1) string = string(fileparts(mfilename('fullpath')))
    opt.ROIFile (1,1) string = ""
    opt.MarkerROIFile (1,1) string = ""
    opt.GeometryFile (1,1) string = ""
    opt.NeedleMaskFile (1,1) string = ""
    opt.MeasureArea (1,1) logical = true
    opt.ExportPanels (1,1) logical = true
    opt.IncludeFrames (1,1) logical = true
    opt.VerifyVideo (1,1) logical = true
end
assert(isfile(videoPath),'Figure2:Video','Source video not found: %s',videoPath);
inputFolder=opt.InputFolder;
roi=defaultFile(opt.ROIFile,inputFolder,"formed_center_trajectory.csv");
marker=defaultFile(opt.MarkerROIFile,inputFolder,"figure_2_frame_selection.csv");
geometry=defaultFile(opt.GeometryFile,inputFolder,"measurement_config.json");
cfg=jsondecode(fileread(geometry));
areaCfg=jsondecode(fileread(fullfile(inputFolder,"area_provenance.json")));
cfg.area=areaCfg;
clk=figure2_elapsed_clock();
sourceMeta=jsondecode(fileread(fullfile(inputFolder,"tracking_metadata.json")));
actualHash="";
if opt.VerifyVideo
    actualHash=figure2_file_sha256(videoPath);
    if actualHash==""
        warning('Figure2:NoHash','Source hash could not be checked without a JVM.');
    else
        assert(actualHash==string(sourceMeta.source_sha256),'Figure2:SourceHash', ...
            'Video does not match the original composite used to define these ROIs.');
    end
end
if opt.MeasureArea
    assert(exist('imgaussfilt','file')~=0 && exist('bwconncomp','file')~=0, ...
        'Figure2:Toolbox','Area needs Image Processing Toolbox. For contrast only, set MeasureArea=false.');
    needle=defaultFile(opt.NeedleMaskFile,inputFolder,"fixed_needle_overlap_mask.png");
    mask=imread(needle);
else
    needle="";
end
T=readObservations(roi,false,clk);
M=readObservations(marker,true,clk);
assert(isequal(unique(M.frame_0based).',clk.sourceFrameIndices) && ...
    isequal(unique(M.elapsed_time_s).',clk.frameTimes), ...
    'Figure2:MarkerFrames','Expected exact elapsed 0, 10 and 40 s marker coordinates (frames 2, 302, 1202).');
assert(all(M.status=="tracked"), ...
    'Figure2:MarkerFrames','All six exact marker coordinates must be tracked.');
assert(~any(ismember(M.frame_0based,T.frame_0based)), ...
    'Figure2:MarkerFrames','Regular and exact marker frames must not duplicate one another.');
T=[T;M];
T=sortrows(T,["frame_0based","modality"]);
T.tracking_status=T.status;
withdraw=cfg.withdrawal_interval_s;
i=T.source_time_s>=withdraw(1)-1e-8 & T.source_time_s<=withdraw(2)+1e-8;
T.status(i & T.status=="tracked")="needle_withdrawal";
if ~isempty(cfg.exclude_windows_s)
    for k=1:size(cfg.exclude_windows_s,1)
        r=cfg.exclude_windows_s(k,:);
        omit=T.source_time_s>=r(1)-1e-8 & T.source_time_s<=r(2)+1e-8;
        T.status(omit & T.status=="tracked")="measurement_exclusion";
    end
end

fprintf("Decoding %d selected frames from the source video…\n",numel(unique(T.frame_0based(T.status=="tracked"))));
cacheFolder="";
if opt.IncludeFrames
    cacheFolder=fullfile(outFolder,"panel_b_frame_cache");
end
patches=decode_figure2_roi_patches(videoPath,T,cfg,cacheFolder,actualHash);
fprintf("Measuring signal and background in both views…\n");
T=compute_figure2_contrast(T,patches,cfg);
assert(all(T.contrast_status(T.status=="tracked")=="ok"), ...
    'Figure2:Photometry','At least one tracked frame could not be measured; inspect the ROI coordinates and geometry.');
if opt.MeasureArea
    fprintf("Measuring the SWIR darkened footprint…\n");
    [A,Edge,quality]=compute_figure2_area(T,patches,cfg,mask);
else
    quality=struct('thresholds_pct',[15 20 25]);
    A=nan(height(T),3);
    Edge=false(size(A));
end
clear patches
if ~isfolder(outFolder), mkdir(outFolder); end
for k=1:numel(quality.thresholds_pct)
    f="swir_area_ge_"+string(quality.thresholds_pct(k))+"pct_grid_px2";
    T.(f)=A(:,k);
end
writetable(T,fullfile(outFolder,"contrast_by_observation.csv"));
[data,points]=joinModalities(T,A,Edge,quality.thresholds_pct);
% A plot-input table is written even in contrast-only mode. Its area
% columns are NaN, so D can still use the same table interface.
writetable(data,fullfile(outFolder,"darkened_area_by_frame.csv"));
writetable(points,fullfile(outFolder,"figure_2_marker_metrics.csv"));
writetable(M,fullfile(outFolder,"figure_2_frame_selection.csv"));
summary=windowSummary(data,cfg);
writetable(summary,fullfile(outFolder,"measurement_window_summary.csv"));
meta=struct('video',videoPath,'reference_source_sha256',sourceMeta.source_sha256, ...
    'source_hash_verified',actualHash~="", ...
    'coordinate_file',roi,'marker_coordinate_file',marker,'geometry_file',geometry, ...
    'needle_mask_file',needle,'seconds_shifted_to_first_visible_frame',clk.origin, ...
    'baseline_source_seconds',cfg.baseline_window_s,'area_measured',opt.MeasureArea, ...
    'measurement_config',cfg,'luma_weights',[0.2126 0.7152 0.0722], ...
    'frame_decode','MATLAB VideoReader; average each aligned block of 4x4 source RGB pixels');
fid=fopen(fullfile(outFolder,"regeneration_provenance.json"),'w');
assert(fid~=-1,'Figure2:Output','Could not write provenance file.');
cleanup=onCleanup(@() fclose(fid));
fprintf(fid,'%s\n',jsonencode(meta,'PrettyPrint',true));
clear cleanup

figures=struct();
if opt.ExportPanels
    fprintf("Exporting panels from the regenerated measurements…\n");
    figures=export_figure2_panels(videoPath,fullfile(outFolder,"panels"), ...
        M,cfg,data,points,opt.MeasureArea,opt.IncludeFrames,cacheFolder);
end
result=struct('observations',T,'timecourse',data,'markers',points,'summary',summary, ...
    'figures',figures,'output_folder',outFolder);
fprintf("Saved regenerated measurements to %s\n",outFolder);
disp(points);
end

function path=defaultFile(path,root,name)
if path=="",path=fullfile(root,name);end
assert(isfile(path),'Figure2:Input','File not found: %s',path);
end

function T=readObservations(path,marker,clk)
R=readtable(path,'TextType','string');
requires=["frame_0based","modality","status","measurement_x_source_px","measurement_y_source_px"];
assert(all(ismember(requires,string(R.Properties.VariableNames))), ...
    'Figure2:Coordinates','ROI table is missing required columns: %s',path);
if ismember("source_time_s",string(R.Properties.VariableNames))
    t=doubleColumn(R.source_time_s);
else
    assert(ismember("time_s",string(R.Properties.VariableNames)), ...
        'Figure2:Coordinates','ROI table needs source_time_s (or time_s).');
    t=doubleColumn(R.time_s);
end
f=doubleColumn(R.frame_0based);
m=strtrim(string(R.modality));
s=lower(strtrim(string(R.status)));
x=doubleColumn(R.measurement_x_source_px);
y=doubleColumn(R.measurement_y_source_px);
assert(~isempty(f) && all(isfinite(t) & isfinite(f) & f==fix(f) & f>=0) ...
    && all(ismember(m,["SWIR1300","iPhone"])) && all(~ismissing(s) & s~=""), ...
    'Figure2:Coordinates','Invalid frame indices, timestamps, modality or status.');
assert(all(isfinite(x(s=="tracked")) & isfinite(y(s=="tracked"))), ...
    'Figure2:Coordinates','Tracked frames must have finite center coordinates.');
assert(all(abs(t-f/30)<1e-6), ...
    'Figure2:Coordinates','Source timestamps must correspond to the original 30 fps frame indices.');
elapsed=t-clk.origin;
if marker
    assert(ismember("elapsed_time_s",string(R.Properties.VariableNames)), ...
        'Figure2:MarkerClock','Marker ROI table needs elapsed_time_s.');
    elapsed=doubleColumn(R.elapsed_time_s);
    assert(all(abs(elapsed-(t-clk.origin))<1e-6),'Figure2:MarkerClock','Marker times use the wrong time origin.');
end
assert(numel(unique(string(f)+"_"+m))==numel(f), ...
    'Figure2:Coordinates','Duplicate frame and modality rows in %s.',path);
T=table(f,t,elapsed,m,s,x,y,repmat(marker,numel(f),1),'VariableNames', ...
    {'frame_0based','source_time_s','elapsed_time_s','modality','status', ...
    'measurement_x_source_px','measurement_y_source_px','is_marker'});
end

function a=doubleColumn(a)
if ~isnumeric(a), a=str2double(string(a)); end
a=double(a(:));
end

function [tab,points]=joinModalities(T,A,Edge,thresholds)
S=find(T.modality=="SWIR1300" & ~T.is_marker);
P=find(T.modality=="iPhone" & ~T.is_marker);
assert(isequal(T.frame_0based(S),T.frame_0based(P)), ...
    'Figure2:Pairing','Provide one row in both modalities for every regular sample, including excluded frames.');
assert(any(thresholds==20),'Figure2:AreaThreshold','The plot and marker outputs require a 20 percent area threshold.');
status=T.status(S);
phoneMissing=T.status(S)=="tracked" & T.status(P)~="tracked";
status(phoneMissing)=T.status(P(phoneMissing));
parts=cell(numel(thresholds),1);
for k=1:numel(thresholds)
    hits=repmat("",numel(S),1);
    valid=isfinite(A(S,k));
    hits(valid & ~Edge(S,k))="False";
    hits(valid & Edge(S,k))="True";
    parts{k}=table(repmat("primary",numel(S),1),T.source_time_s(S), ...
        T.frame_0based(S),status,repmat(thresholds(k),numel(S),1), ...
        A(S,k),hits,T.weber_change_pp(S),T.weber_change_pp(P), ...
        T.core_pixels(S),T.core_pixels(P),T.elapsed_time_s(S), ...
        'VariableNames',{'method','time_s','frame_0based','status','threshold_pct', ...
        'projected_area_grid_px2','boundary_contact','core_contrast_change_pp', ...
        'iphone_core_contrast_change_pp','swir_core_grid_px2','iphone_core_grid_px2','elapsed_time_s'});
end
tab=vertcat(parts{:});
s=find(T.modality=="SWIR1300" & T.is_marker);
p=find(T.modality=="iPhone" & T.is_marker);
assert(isequal(T.frame_0based(s),T.frame_0based(p)), ...
    'Figure2:Pairing','Marker observations must include both modalities at each exact time.');
points=table(T.elapsed_time_s(s),A(s,thresholds==20),T.weber_change_pp(s), ...
    T.weber_change_pp(p),T.frame_0based(s),T.source_time_s(s),'VariableNames', ...
    {'elapsed_time_s','projected_area_grid_px2','core_contrast_change_pp', ...
    'iphone_core_contrast_change_pp','frame_0based','source_time_s'});
end

function S=windowSummary(T,cfg)
names=fieldnames(cfg.windows_for_summary_s);
out=cell(numel(names),1);
for j=1:numel(names)
    w=cfg.windows_for_summary_s.(names{j});
    in=string(T.status)=="tracked" & T.threshold_pct==20 ...
        & T.time_s>=w(1)-1e-8 & T.time_s<=w(2)+1e-8;
    out{j}=table(string(names{j}),w(1),w(2),nnz(in), ...
        med(T.projected_area_grid_px2(in)),med(T.core_contrast_change_pp(in)), ...
        med(T.iphone_core_contrast_change_pp(in)), ...
        'VariableNames',{'window','start_source_s','end_source_s','valid_samples', ...
        'median_projected_area_grid_px2','median_swir_contrast_change_pp','median_iphone_contrast_change_pp'});
end
S=vertcat(out{:});
end

function m=med(x)
if isempty(x), m=NaN; else, m=median(x,'omitnan'); end
end

