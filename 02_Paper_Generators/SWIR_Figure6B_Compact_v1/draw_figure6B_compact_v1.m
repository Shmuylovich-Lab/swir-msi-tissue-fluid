function [D,H] = draw_figure6B_compact_v1(ax,T,reader)
%DRAW_FIGURE6B_COMPACT_V1 Plot the nine conditions at five compact positions.
% [D,H] = draw_figure6B_compact_v1(ax,T,reader)
%
% INPUTS
%   ax     Existing axes, including an axes created with nexttile.
%   T      Frozen condition_summary table from ONE locked cohort run.
%   reader Primary-reader ID from the frozen run configuration.
%
% OUTPUTS
%   D      Nine source rows, with the exact plotted values and positions.
%   H      Graphics handles and explicit plot-policy information.
%
% Uses condition means and their participant-bootstrap 95% intervals.
% MeanCIL/MeanCIU (t-based condition-mean interval fields) are NOT plotted.
% No participant measurements, confidence intervals, or statistics are
% recalculated here. Lines only join display-stretch states within each
% modality/encoding group; they are not longitudinal participant trajectories.

assert(isgraphics(ax,'axes'),'swir:CompactAxes','Provide an existing axes.');
assert(istable(T),'swir:CompactInput','Provide a condition_summary table.');
reader = string(reader);
assert(isscalar(reader) && strlength(reader)>0,'swir:CompactReader', ...
    'Provide exactly one reader ID.');
required = ["RunID","ReaderID","Metric","ConditionName","N","Mean", ...
    "BootstrapMeanCIL","BootstrapMeanCIU","PrimaryStatistic", ...
    "CompleteCohort","Status"];
assert(all(ismember(required,string(T.Properties.VariableNames))), ...
    'swir:CompactSchema','condition_summary is missing a required field.');

names = ["iPhone_RGB"; ...
    "Raw_VISNIR_noStretch";"Raw_VISNIR_historicalStretch"; ...
    "Raw_SWIR_noStretch";"Raw_SWIR_historicalStretch"; ...
    "Encoded_VISNIR_noStretch";"Encoded_VISNIR_historicalStretch"; ...
    "Encoded_SWIR_noStretch";"Encoded_SWIR_historicalStretch"];
Q = T(string(T.ReaderID)==reader & string(T.Metric)=="DeltaE_CIE76",:);
assert(height(Q)==9 && numel(unique(string(Q.ConditionName)))==9, ...
    'swir:CompactConditions','Expected exactly nine unique DeltaE conditions.');
[found,order] = ismember(names,string(Q.ConditionName));
assert(all(found),'swir:CompactConditions','The nine expected conditions are not all present.');
D = Q(order,:);
assert(numel(unique(string(D.RunID)))==1,'swir:CompactRun','Do not mix runs.');
assert(all(asNumber(D.N)==24),'swir:CompactCohort','Each condition must contain all 24 participants.');
assert(all(string(D.PrimaryStatistic)=="mean"),'swir:CompactStatistic', ...
    'Figure 6B requires condition means.');
assert(all(string(D.Status)=="complete"),'swir:CompactIncomplete', ...
    'At least one condition summary is incomplete.');
complete = lower(string(D.CompleteCohort));
assert(all(complete=="1" | complete=="true"),'swir:CompactIncomplete', ...
    'At least one condition is not marked complete cohort.');

y = asNumber(D.Mean);
lo = asNumber(D.BootstrapMeanCIL);
hi = asNumber(D.BootstrapMeanCIU);
assert(all(isfinite([y;lo;hi])) && all(lo<=y & y<=hi) && all(lo>=0), ...
    'swir:CompactIntervals','Invalid or missing bootstrap mean intervals.');
if ismember('Estimate',D.Properties.VariableNames)
    e = asNumber(D.Estimate);
    assert(all(abs(e-y)<=1e-10+1e-10*abs(y)), ...
        'swir:CompactEstimate','The primary estimate does not equal the condition mean.');
end

% One photograph, then two processing blocks, each with minus/plus stretch.
% A small horizontal dodge separates overlapping SWIR and VIS/NIR intervals.
baseX = [1;2;3;2;3;4.4;5.4;4.4;5.4];
dodge = [0;-.07;-.07;.07;.07;-.07;-.07;.07;.07];
x = baseX+dodge;
purple = [120 54 148]/255;
orange = [197 106 12]/255;
slate = [83 96 111]/255;
ink = [40 40 40]/255;

D.PlotX = x;
D.PlotGroupX = baseX;
D.PlotModality = ["Photography";"VIS/NIR";"VIS/NIR";"SWIR";"SWIR"; ...
    "VIS/NIR";"VIS/NIR";"SWIR";"SWIR"];
D.PlotEncoding = ["not_applicable";repmat("unencoded",4,1);repmat("encoded",4,1)];
D.PlotStretch = ["not_applicable";"no";"yes";"no";"yes";"no";"yes";"no";"yes"];
D.PlottedMean = y;
D.PlottedCIL = lo;
D.PlottedCIU = hi;
D.PlottedCIType = repmat("95% participant-bootstrap interval for condition mean",9,1);

cla(ax); hold(ax,'on');
H = struct();
H.Series = gobjects(5,1);
H.Series(1) = errorbar(ax,x(1),y(1),y(1)-lo(1),hi(1)-y(1), ...
    'LineStyle','none','Marker','^','MarkerSize',7, ...
    'Color',slate,'MarkerEdgeColor',slate,'MarkerFaceColor','white', ...
    'LineWidth',1.3,'CapSize',7,'HandleVisibility','off');

rows = {[4 5],[2 3],[8 9],[6 7]};
colors = {purple,orange,purple,orange};
markers = {'o','s','o','s'};
for k=1:4
    q = rows{k}; face = 'white';
    if k>=3, face=colors{k}; end
    H.Series(k+1) = errorbar(ax,x(q),y(q),y(q)-lo(q),hi(q)-y(q), ...
        'LineStyle','-','Marker',markers{k},'MarkerSize',6, ...
        'Color',colors{k},'MarkerEdgeColor',colors{k},'MarkerFaceColor',face, ...
        'LineWidth',1.3,'CapSize',7,'HandleVisibility','off');
end

% Proxy markers keep the legend small and avoid a separate legend item for
% each encoding/stretch combination. Group headings and faces encode those.
H.LegendMarkers = gobjects(3,1);
H.LegendMarkers(1) = plot(ax,nan,nan,'o','LineStyle','none', ...
    'MarkerEdgeColor',purple,'MarkerFaceColor','white','MarkerSize',6,'LineWidth',1.3);
H.LegendMarkers(2) = plot(ax,nan,nan,'s','LineStyle','none', ...
    'MarkerEdgeColor',orange,'MarkerFaceColor','white','MarkerSize',6,'LineWidth',1.3);
H.LegendMarkers(3) = plot(ax,nan,nan,'^','LineStyle','none', ...
    'MarkerEdgeColor',slate,'MarkerFaceColor','white','MarkerSize',7,'LineWidth',1.3);

yTop = max(55,10*ceil(max(hi)/10)+5);
set(ax,'FontName','Helvetica','FontSize',9,'LineWidth',.85, ...
    'Box','off','Color','white','XColor',ink,'YColor',ink, ...
    'TickDir','out','TickLength',[.015 .015], ...
    'XLim',[.5 5.9],'YLim',[0 yTop], ...
    'XTick',[1 2 3 4.4 5.4],'XTickLabel',{'Photo','-','+','-','+'}, ...
    'YTick',0:10:(yTop-5),'XGrid','off','YGrid','on', ...
    'GridColor',[.84 .84 .84],'GridAlpha',.65,'Layer','bottom');
xlabel(ax,'Display stretch','FontSize',10,'Interpreter','none');
ylabel(ax,'Displayed \Delta E_{76}','FontSize',10,'Interpreter','tex');
H.GroupLabels = gobjects(2,1);
H.GroupLabels(1) = text(ax,2.5,yTop-4,'Unencoded', ...
    'HorizontalAlignment','center','FontName','Helvetica','FontSize',10,'Color',ink);
H.GroupLabels(2) = text(ax,4.9,yTop-4,'Encoded', ...
    'HorizontalAlignment','center','FontName','Helvetica','FontSize',10,'Color',ink);
H.Legend = legend(ax,H.LegendMarkers,{'SWIR','VIS/NIR','Photography'}, ...
    'Location','northoutside','Orientation','horizontal','NumColumns',3, ...
    'Box','off','FontName','Helvetica','FontSize',8.5,'Interpreter','none');
H.Legend.ItemTokenSize = [10 8];
H.MeanField = "Mean";
H.LowerField = "BootstrapMeanCIL";
H.UpperField = "BootstrapMeanCIU";
H.Layout = "Photo; unencoded minus/plus stretch; encoded minus/plus stretch";
hold(ax,'off');
end

function x = asNumber(v)
if isnumeric(v) || islogical(v)
    x=double(v);
else
    x=str2double(string(v));
end
x=x(:);
end
