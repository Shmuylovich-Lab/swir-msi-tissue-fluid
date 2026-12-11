function folder = generate_figure2_source_crops(videoPath, resultsFolder)
%GENERATE_FIGURE2_SOURCE_CROPS Extract six native RGB crops from the MP4.
%   Folder = generate_figure2_source_crops(videoPath, resultsFolder)
%   Uses the run's saved exact ROI selections. It never reads bundled or
%   cached image files, and it does not compute area or contrast.
arguments
    videoPath (1,1) string
    resultsFolder (1,1) string = "Figure2_regenerated"
end
assert(isfile(videoPath),'Figure2:MarkerVideoPath','Source video not found: %s',videoPath);
roi=fullfile(resultsFolder,"figure_2_frame_selection.csv");
assert(isfile(roi),'Figure2:SavedRun','Missing exact ROI selection: %s',roi);
track=readtable(roi,'TextType','string');
clock=figure2_elapsed_clock();
sha=figure2_file_sha256(videoPath);
provenance=fullfile(resultsFolder,"regeneration_provenance.json");
if isfile(provenance)
    prev=jsondecode(fileread(provenance));
    if sha~="" && isfield(prev,'source_hash_verified') && prev.source_hash_verified && ...
            isfield(prev,'reference_source_sha256')
        assert(sha==string(prev.reference_source_sha256),'Figure2:SourceHash', ...
            'The MP4 does not match the source used for these measurements.');
    end
end
% An empty cache list forces sequential extraction directly from the MP4.
[crops,plan]=figure2_get_marker_crops(videoPath,track,clock.frameTimes,strings(1,0));
folder=fullfile(resultsFolder,"panel_b_frame_cache");
figure2_write_marker_crops(folder,plan,crops,videoPath,sha);
fprintf("Generated six native source crops in %s.\n",folder);
end
