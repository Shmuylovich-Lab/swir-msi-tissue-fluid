function fig = plot_figure2_contrast(T, frameTimes, markers, clean)
%PLOT_FIGURE2_CONTRAST Draw the signed SWIR and iPhone contrast time courses.
%   fig = plot_figure2_contrast(T, frameTimes, markers)
%   T is darkened_area_by_frame.csv, read as a table or passed by path.
%   The axis starts at the first visible frame; exact opening and marker
%   measurements come from figure_2_marker_metrics.csv (markers).
%   Positive change means darker versus local background in either mode.
%   Set clean=true to omit all text while keeping the zero reference line.
arguments
    T
    frameTimes (1,:) double = [0 10 40]
    markers = []
    clean (1,1) logical = false
end

if ~istable(T)
    T = readtable(T,'TextType','string');
end
T = T(strcmpi(string(T.method),"primary") & numeric(T.threshold_pct)==20,:);
T = sortrows(T,'time_s');
sourceTimes = numeric(T.time_s);
assert(~isempty(sourceTimes) && all(diff(sourceTimes)>0), ...
    'Expected a unique, ordered primary contrast time course.');
clock = figure2_elapsed_clock();
t = sourceTimes-clock.origin;
swir = numeric(T.core_contrast_change_pp);
phone = numeric(T.iphone_core_contrast_change_pp);
keep = strcmpi(string(T.status),"tracked");
swir(~keep) = NaN;
phone(~keep) = NaN;

ink = [22 43 56]/255;
colors = [18 99 141; 161 76 36]/255;
fig = figure('Color','w','Units','inches','Position',[1 1 7.09 2.04], ...
    'Name','Figure 2D | Signed center contrast','NumberTitle','off');
ax = axes(fig,'Position',[.105 .235 .867 .605]);
hold(ax,'on');
decorate(ax,[-19 50],clock);
yline(ax,0,'Color',[160 170 176]/255,'LineWidth',.62,'HandleVisibility','off');
h = gobjects(1,2);
values = [swir phone];
metrics = ["core_contrast_change_pp" "iphone_core_contrast_change_pp"];
visible = t>0;
sampledT = t(visible);
for k = 1:size(values,2)
    [opening, frameValues] = figure2_marker_series(markers,frameTimes,metrics(k));
    y = values(visible,k);
    early = y; early(sampledT>=clock.eventSpans(3,1)) = NaN;
    late = y; late(sampledT<=clock.eventSpans(3,2)) = NaN;
    h(k) = plot(ax,[0;sampledT],[opening;early],'Color',colors(k,:),'LineWidth',1.45);
    plot(ax,sampledT,late,'--','Color',colors(k,:),'LineWidth',1.25,'HandleVisibility','off');
    plot(ax,frameTimes,frameValues,'o','LineStyle','none','MarkerSize',3.6, ...
        'MarkerEdgeColor',colors(k,:),'MarkerFaceColor','w','LineWidth',.75, ...
        'Clipping','off','HandleVisibility','off');
end
yticks(ax,[-10 0 20 40]);
if clean
    figure2_clean_axes(fig,ax);
    return
end
ylabel(ax,{'Contrast change';'(pp)'});
xlabel(ax,clock.axisLabel);
text(ax,.992,.47,'Positive: darker   |   Negative: brighter', ...
    'Units','normalized','HorizontalAlignment','right', ...
    'FontSize',6.9,'Color',[70 87 96]/255);
annotation(fig,'textbox',[.018 .895 .42 .085], ...
    'String','D  Center contrast','FontWeight','bold', ...
    'VerticalAlignment','middle','EdgeColor','none','Margin',0,'Color',ink);
lg = legend(ax,h,{'1300 nm SWIR','iPhone luma'},'Orientation','horizontal', ...
    'FontSize',7.4,'Box','off');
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
