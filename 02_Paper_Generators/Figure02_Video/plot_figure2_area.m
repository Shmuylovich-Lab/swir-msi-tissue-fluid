function fig = plot_figure2_area(T, frameTimes, markers, coreRadius, clean)
%PLOT_FIGURE2_AREA Draw the SWIR darkened-area panel from saved analysis.
%   fig = plot_figure2_area(T, frameTimes, markers)
%   T is darkened_area_by_frame.csv, read as a table or passed by path.
%   frameTimes start at the first visible source frame. The exact frame
%   measurements come from figure_2_marker_metrics.csv (markers).
%   The shaded region is threshold sensitivity, not a confidence interval.
%   Set clean=true to omit all text and the horizontal core-ROI line.
arguments
    T
    frameTimes (1,:) double = [0 10 40]
    markers = []
    coreRadius (1,1) double = 6
    clean (1,1) logical = false
end

if ~istable(T)
    T = readtable(T, 'TextType','string');
end
T = T(strcmpi(string(T.method),"primary"),:);
threshold = numeric(T.threshold_pct);
R15 = sortrows(T(threshold == 15,:),'time_s');
R20 = sortrows(T(threshold == 20,:),'time_s');
R25 = sortrows(T(threshold == 25,:),'time_s');
sourceTimes = numeric(R20.time_s);
assert(~isempty(sourceTimes) && all(diff(sourceTimes)>0), ...
    'Expected a unique, ordered primary area time course.');
assert(isequal(sourceTimes,numeric(R15.time_s),numeric(R25.time_s)), ...
    'The 15, 20 and 25 percent area thresholds must share a time grid.');
clock = figure2_elapsed_clock();
t = sourceTimes-clock.origin;
[opening, markerArea] = figure2_marker_series(markers,frameTimes,"projected_area_grid_px2");

area = numeric(R20.projected_area_grid_px2);
from15 = numeric(R15.projected_area_grid_px2);
from25 = numeric(R25.projected_area_grid_px2);
keep = strcmpi(string(R20.status),"tracked");
area(~keep) = NaN;
validBand = t>0 & sourceTimes<25 & keep & isfinite(from15) & isfinite(from25) ...
    & noContact(R15.boundary_contact) & noContact(R25.boundary_contact);

ink = [22 43 56]/255;
swir = [18 99 141]/255;
band = [219 234 243]/255;
fig = figure('Color','w','Units','inches','Position',[1 1 7.09 2.04], ...
    'Name','Figure 2C | Projected SWIR area','NumberTitle','off');
ax = axes(fig,'Position',[.105 .235 .867 .605]);
hold(ax,'on');
yLimits = [0 5950];
decorate(ax,yLimits,clock);

% Draw each contiguous valid block separately. This preserves missing or
% search-boundary-limited intervals rather than filling across them.
inside = diff([false; validBand; false]);
starts = find(inside==1);
stops = find(inside==-1) - 1;
for k = 1:numel(starts)
    ii = (starts(k):stops(k)).';
    if numel(ii)>1
        patch(ax,'XData',[t(ii);flipud(t(ii))],'YData',[from15(ii);flipud(from25(ii))], ...
            'FaceColor',band,'EdgeColor','none','HandleVisibility','off');
    end
end
visible = t>0;
sampledT = t(visible);
early = area(visible); early(sampledT>=clock.eventSpans(3,1)) = NaN;
late = area(visible); late(sampledT<=clock.eventSpans(3,2)) = NaN;
hArea = plot(ax,[0;sampledT],[opening;early],'Color',swir,'LineWidth',1.45);
plot(ax,sampledT,late,'--','Color',swir,'LineWidth',1.25,'HandleVisibility','off');
plot(ax,frameTimes,markerArea,'o','LineStyle','none','MarkerSize',3.6, ...
    'MarkerEdgeColor',swir,'MarkerFaceColor','w','LineWidth',.75, ...
    'Clipping','off','HandleVisibility','off');
yticks(ax,[0 2000 4000]);
if clean
    figure2_clean_axes(fig,ax);
    return
end
hBand = patch('Parent',ax,'XData',[NaN NaN NaN],'YData',[NaN NaN NaN], ...
    'FaceColor',band,'EdgeColor','none');
roiArea=pi*coreRadius^2;
hROI = yline(ax,roiArea,':','Color',ink,'LineWidth',.8);
yticklabels(ax,{'0','2,000','4,000'});
ylabel(ax,'Area (px^2)');
xlabel(ax,clock.axisLabel);
times = clock.eventLabelTimes;
notes = {'Needle out','Hand / gauze','Massage','After massage'};
for k = 1:numel(times)
    text(ax,times(k),5550,notes{k},'HorizontalAlignment','center', ...
        'FontSize',7,'Color',[70 87 96]/255);
end
annotation(fig,'textbox',[.018 .895 .40 .085], ...
    'String','C  Projected SWIR darkening area','FontWeight','bold', ...
    'VerticalAlignment','middle','EdgeColor','none','Margin',0,'Color',ink);
lg = legend(ax,[hArea hBand hROI],{'20% threshold','15–25% thresholds', ...
    sprintf('Fixed SWIR ROI: %.1f px²',roiArea)},'Orientation','horizontal','FontSize',7.2,'Box','off');
lg.AutoUpdate = 'off';
lg.Units = 'normalized';
pos = lg.Position;
pos(1:2) = [.987-pos(3),.935-pos(4)/2];
lg.Position = pos;
end

function a = numeric(a)
if isnumeric(a) || islogical(a)
    a = double(a);
else
    a = str2double(string(a));
end
a = a(:);
end

function tf = noContact(a)
% Mixed CSV booleans may arrive as logicals, numbers, strings, or cells.
% Only explicit false values qualify; empty / missing never count.
if iscell(a)
    tf = false(numel(a),1);
    for k = 1:numel(a)
        if ~isempty(a{k})
            v = noContact(a{k});
            tf(k) = isscalar(v) && v;
        end
    end
    return
elseif isnumeric(a) || islogical(a)
    tf = a(:)==0;
    return
end
str = strip(lower(string(a)));
tf = (strcmp(str,"false") | strcmp(str,"0"));
tf = tf(:);
end

function decorate(ax,yLimits,clock)
colors = [231 221 209; 230 234 237; 231 221 209; 241 242 242]/255;
spans = clock.eventSpans;
for k = 1:size(spans,1)
    xy = spans(k,[1 2 2 1]);
    patch(ax,'XData',xy,'YData',yLimits([1 1 2 2]),'FaceColor',colors(k,:), ...
        'EdgeColor','none','HandleVisibility','off');
end
ylim(ax,yLimits);
xlim(ax,clock.xLimits);
xticks(ax,clock.ticks);
xticklabels(ax,clock.tickLabels);
set(ax,'Box','off','TickDir','out','FontName','Helvetica','FontSize',8, ...
    'LineWidth',.67,'XColor',[51 73 82]/255,'YColor',[51 73 82]/255, ...
    'Layer','top','YGrid','on','GridColor',[203 212 217]/255,'GridAlpha',.7);
end
