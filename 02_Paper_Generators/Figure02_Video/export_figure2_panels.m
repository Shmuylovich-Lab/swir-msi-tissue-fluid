function figures = export_figure2_panels(videoPath,panelFolder,markers,cfg,data,points,measureArea,includeFrames,cacheFolders,refreshSourceCrops,cleanPlots)
%EXPORT_FIGURE2_PANELS Render panels from already-computed measurements.
% Save the quantitative plots first. B can use exact saved crops without
% opening the video. The schematic is maintained separately from MATLAB.
if nargin<10,refreshSourceCrops=false;end
if nargin<11,cleanPlots=false;end
if ~isfolder(panelFolder), mkdir(panelFolder); end
clk = figure2_elapsed_clock();
figures = struct();
if measureArea
    g = cfg.geometry.modalities;
    which = string({g.name})=="SWIR1300";
    figures.C = plot_figure2_area(data,clk.frameTimes,points,g(which).core_radius,cleanPlots);
    savePanel(figures.C,fullfile(panelFolder,"C_darkened_area"));
end
figures.D = plot_figure2_contrast(data,clk.frameTimes,points,cleanPlots);
savePanel(figures.D,fullfile(panelFolder,"D_center_contrast"));
if includeFrames
    if refreshSourceCrops
        cacheFolders=generate_figure2_source_crops(videoPath,string(fileparts(panelFolder)));
    end
    figures.B=plot_figure2_frames(videoPath,markers,cfg,clk.frameTimes, ...
        fullfile(panelFolder,"B_tiles"),cacheFolders);
    savePanel(figures.B,fullfile(panelFolder,"B_synchronized_frames"));
end
end

function savePanel(f,name)
savefig(f,name+".fig");
exportgraphics(f,name+".png",'Resolution',450,'BackgroundColor','white');
exportgraphics(f,name+".pdf",'ContentType','vector','BackgroundColor','white');
end
