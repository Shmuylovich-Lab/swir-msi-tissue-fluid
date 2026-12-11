function figures = export_figure2_from_saved_run(videoPath, resultsFolder, opt)
%EXPORT_FIGURE2_FROM_SAVED_RUN Finish Figure 2 without remeasuring the video.
%   export_figure2_from_saved_run("", "Figure2_regenerated");
%   Uses the CSVs and provenance JSON already written by the analysis.
%   The standard Panel B uses cached source PNGs. Pass the video path for
%   custom crop locations, or IncludeFrames=false to export plots only.
%   Set RefreshSourceCrops=true to regenerate all six crops from the MP4.
%   Set IncludeFrames=false,CleanPlots=true for BioRender-ready plots.
arguments
    videoPath (1,1) string = ""
    resultsFolder (1,1) string = "Figure2_regenerated"
    opt.IncludeFrames (1,1) logical = true
    opt.RefreshSourceCrops (1,1) logical = false
    opt.CleanPlots (1,1) logical = false
end

if opt.RefreshSourceCrops
    assert(opt.IncludeFrames,'Figure2:FrameOptions','RefreshSourceCrops requires IncludeFrames=true.');
    assert(isfile(videoPath),'Figure2:MarkerVideoPath', ...
        'Pass the original MP4 path when RefreshSourceCrops=true.');
end
needed = ["darkened_area_by_frame.csv","figure_2_marker_metrics.csv", ...
    "regeneration_provenance.json"];
if opt.IncludeFrames, needed(end+1)="figure_2_frame_selection.csv"; end
paths = fullfile(resultsFolder,needed);
missing = paths(~isfile(paths));
assert(isempty(missing),'Figure2:SavedRun','Missing saved analysis files: %s', ...
    strjoin(missing,", "));
data = readtable(paths(1),'TextType','string');
points = readtable(paths(2),'TextType','string');
prov = jsondecode(fileread(paths(3)));
assert(isfield(prov,'measurement_config') && isfield(prov,'area_measured'), ...
    'Figure2:SavedRun','The saved provenance lacks the measurement configuration.');
markers=table();
cacheFolders=strings(1,0);
if opt.IncludeFrames
    markers=readtable(paths(4),'TextType','string');
    cacheFolders=fullfile(resultsFolder,"panel_b_frame_cache");
    root=fileparts(mfilename('fullpath'));
    bundled=fullfile(root,"panel_b_source_crops");
    bundledManifest=fullfile(bundled,"figure_2_panel_provenance.json");
    if isfile(bundledManifest)
        manifest=jsondecode(fileread(bundledManifest));
        verified=isfield(prov,'source_hash_verified') && prov.source_hash_verified;
        sameReference=isfield(prov,'reference_source_sha256') && ...
            isfield(manifest,'source_sha256') && ...
            string(prov.reference_source_sha256)==string(manifest.source_sha256);
        % An empty MP4 path explicitly asks to use the packaged reference
        % crops if the run's own cache has no matching tile.
        if sameReference && (verified || videoPath=="")
            cacheFolders(end+1)=bundled;
        end
    end
end
panelFolder=fullfile(resultsFolder,"panels");
if opt.CleanPlots,panelFolder=fullfile(resultsFolder,"panels_clean");end
figures = export_figure2_panels(videoPath,panelFolder, ...
    markers,prov.measurement_config,data,points,prov.area_measured,opt.IncludeFrames, ...
    cacheFolders,opt.RefreshSourceCrops,opt.CleanPlots);
fprintf("Exported Figure 2 panels to %s without remeasuring.\n",panelFolder);
end
