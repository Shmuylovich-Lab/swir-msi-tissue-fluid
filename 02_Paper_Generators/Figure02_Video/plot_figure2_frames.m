function f = plot_figure2_frames(videoPath, track, cfg, frameTimes, outFolder, cacheFolders)
%PLOT_FIGURE2_FRAMES Draw matched full-resolution SWIR and iPhone crops.
%   f = plot_figure2_frames(videoPath,track,cfg)
%   f = plot_figure2_frames(videoPath,track,cfg,[0 10 40],outFolder)
%
%   track = readtable("figure_2_frame_selection.csv","TextType","string");
%   cfg = jsondecode(fileread("measurement_config.json"));
%
%   Times are relative to the first nonblack source frame, frame 2 at 30 Hz.
%   The selection table supplies exact frame indices (zero-based), source
%   timestamps, and registered ROIs for both modalities. If outFolder is
%   set, the clean crops and overlay versions are written as separate PNGs.
%   Matching exact crops from cacheFolders bypass VideoReader altogether.

arguments
    videoPath (1,1) string
    track table
    cfg struct
    frameTimes (1,:) double = [0 10 40]
    outFolder (1,1) string = ""
    cacheFolders (1,:) string = strings(1,0)
end

[crops,plan]=figure2_get_marker_crops(videoPath,track,frameTimes,cacheFolders);
if outFolder~="" && ~isfolder(outFolder), mkdir(outFolder); end
modLabels = ["1300 nm" "iPhone RGB"];
geos = cfg.geometry.modalities;
tileSize = [896 736];
N = numel(frameTimes);

f = figure('Name','Figure 2B | Synchronized video frames','Color','w', ...
    'Units','inches','Position',[1 1 max(4.7,1.54*N+.8) 3.02]);
ink = [.09 .17 .22]; quiet = [.28 .34 .39];
rowColors = [.07 .39 .55; .64 .30 .14];
annotation(f,'textbox',[.016 .925 .96 .063],'String','B  Synchronized video frames', ...
    'EdgeColor','none','Margin',0,'FontName','Arial','FontSize',10, ...
    'FontWeight','bold','Color',ink,'VerticalAlignment','middle');
left = .153; right = .987; gutter = .013;
tw = (right-left-gutter*(N-1))/N;
for j=1:N
    t = frameTimes(j);
    x = left+(j-1)*(tw+gutter);
    txt(f,[x .864 tw .046],sprintf('%g s',t),8,true,ink,'center');
    txt(f,[x .822 tw .038],phaseName(t,plan(j,1).source_time_s),6.8,false,quiet,'center');
    for k=1:2
        p=plan(j,k);
        crop=crops{j,k};
        gidx = find(string({geos.name})==string(p.modality));
        assert(isscalar(gidx),'Figure2:Geometry','Missing ROI geometry for %s.',char(p.modality));
        g = geos(gidx);
        bottom = .465-(k-1)*.369;
        ax = axes(f,'Units','normalized','Position',[x bottom tw .349]);
        drawTile(ax,crop,p.cx-p.x0,p.cy-p.y0,g,tileSize);
        if j==1
            txt(f,[.01 bottom+.151 left-.028 .048],modLabels(k),8,true,rowColors(k,:),'right');
        end
        if outFolder~=""
            try
                imwrite(crop,fullfile(outFolder,string(p.stem)+".png"));
                exportgraphics(ax,fullfile(outFolder,string(p.stem)+"_roi.png"),'Resolution',450);
            catch err
                warning('Figure2:TileExport','Could not write separate tile %s in %s: %s', ...
                    p.stem,outFolder,err.message);
            end
        end
    end
end
txt(f,[.20 .023 .21 .05],'Contrast ROI',7.1,true,[.17 .49 .46],'left');
txt(f,[.45 .023 .52 .05],'Background ring (needle sector omitted)',7.1,false,quiet,'left');
end

function drawTile(ax,crop,cx,cy,g,tileSize)
image(ax,[.5 tileSize(1)-.5],[.5 tileSize(2)-.5],crop);
set(ax,'YDir','reverse','DataAspectRatio',[1 1 1], ...
    'XLim',[0 tileSize(1)],'YLim',[0 tileSize(2)],'Visible','off');
hold(ax,'on');
a = reshape(g.angle_exclusions,1,[]);
assert(numel(a)==2 && a(1)<a(2),'Figure2:NeedleSector', ...
    'The background geometry must have one increasing angular exclusion.');
% x points right and y points down in these image coordinates.
t = deg2rad(linspace(a(2),360+a(1),290));
dark = [.15 .22 .26];
for rr = 4*[g.bg_inner_radius g.bg_outer_radius]
    x = cx+rr*cos(t); y = cy+rr*sin(t);
    plot(ax,x,y,'Color',dark,'LineWidth',1.02);
    plot(ax,x,y,'Color','w','LineWidth',.55);
end
t = linspace(0,2*pi,142);
rr = 4*g.core_radius;
x = cx+rr*cos(t); y = cy+rr*sin(t);
plot(ax,x,y,'Color',[.09 .25 .27],'LineWidth',1.47);
plot(ax,x,y,'Color',[.66 1 .94],'LineWidth',.88);
end

function label = phaseName(t,sourceTime)
if t==0
    label='First visible frame';
elseif sourceTime<=.4
    label='Opening reference';
elseif sourceTime<10.7
    label='Before withdrawal';
elseif sourceTime<=11
    label='Needle withdrawal';
elseif sourceTime<25
    label='After injection';
elseif sourceTime<=30.3
    label='Massage';
else
    label='After massage';
end
end

function txt(f,position,value,pt,bold,color,alignment)
weight='normal';
if bold, weight='bold'; end
annotation(f,'textbox',position,'String',char(value),'EdgeColor','none', ...
    'Margin',0,'FontName','Arial','FontSize',pt,'FontWeight',weight, ...
    'Color',color,'HorizontalAlignment',alignment,'VerticalAlignment','middle');
end
