function R = make_figure_06_compact_v1(projectRoot,runID)
%MAKE_FIGURE_06_COMPACT_V1 Full Figure 6 with the compact grouped panel B.
%   R = make_figure_06_compact_v1(projectRoot,runID)
%   preserves the retrieved reference Figure 6 image selection and panel C
%   summary construction, replacing only panel B's display layout.
%
%   This function reads one immutable run through swir.figure_context. It
%   exports to a new timestamped Figure_06_compact_v1 directory, with source
%   data and code hashes. Existing Figure_06 exports and locked tables are
%   not overwritten. Use make_figure_06B_compact_v1 for the isolated panel.

narginchk(2,2);
projectRoot = string(projectRoot);
assert(isscalar(projectRoot) && isfolder(projectRoot), ...
    'swir:ProjectRoot','Select the existing SWIR_MSI_Project folder.');
assert(isfile(fullfile(projectRoot,'startup_swir.m')), ...
    'swir:ProjectRoot','startup_swir.m was not found in %s.',projectRoot);
addpath(char(projectRoot));
projectRoot = startup_swir(projectRoot);

X = swir.figure_context(projectRoot,runID,'Figure_06', ...
    "condition_summary.csv");
S = swir.figure_style();
subjects = swir.figure_examples(X,1);
reader = string(X.Run.Config.PrimaryReader);
T = X.Tables.condition_summary;
swir.figure_require(T,["ReaderID","ConditionName","Metric","Estimate", ...
    "BootstrapMeanCIL","BootstrapMeanCIU","MedianCIL","MedianCIU"], ...
    'condition_summary');
T = T(T.ReaderID==reader,:);

helperFile = string(fullfile(fileparts(mfilename('fullpath')), ...
    'draw_figure6B_compact_v1.m'));
assert(isfile(helperFile),'swir:FigureHelper', ...
    'Keep draw_figure6B_compact_v1.m beside this function.');
addpath(char(fileparts(helperFile)));
assert(string(which('draw_figure6B_compact_v1')) == helperFile, ...
    'swir:FigureHelper','Another draw_figure6B_compact_v1 shadows this package.');

X.ID = "Figure_06_compact_v1";
stamp = string(datetime('now','TimeZone','UTC', ...
    'Format','yyyyMMdd_HHmmss_SSS'));
token = erase(string(char(java.util.UUID.randomUUID)),'-');
X.Out = fullfile(X.Run.FigureRoot,X.ID,stamp + "_" + extractBefore(token,9));
assert(~isfolder(X.Out),'swir:FigureDestination','Export folder already exists.');
oldNotes = string(X.Settings.Notes);
if ismissing(oldNotes),oldNotes = "";end
X.Settings.Notes = oldNotes + " | Figure 6 compact B v1; primary-reader " + ...
    "condition means with participant-bootstrap intervals. Panel A and " + ...
    "panel C retain the reference builder's selections. Rendering only.";

[f,t] = swir.figure_new(X,3,9,[31 26]);
cleanup = onCleanup(@()swir.figure_close(f)); %#ok<NASGU>
images = table();
for i=1:9
    [rgb,P,row] = swir.figure_image(X,subjects(1),'one_min',S.Names(i));
    images = [images;row]; %#ok<AGROW>
    ax = nexttile(t,i);
    swir.figure_show_image(ax,rgb,P.Support,S.ShortLabels(i));
end

ax = nexttile(t,10,[2 4]);
[D,~] = draw_figure6B_compact_v1(ax,T,reader);
text(ax,-.12,1.10,'B','Units','normalized','FontName','Helvetica', ...
    'FontSize',16,'FontWeight','bold','Clipping','off', ...
    'HorizontalAlignment','left','VerticalAlignment','bottom');

% Panel C is the existing joint/marginal BD summary construction. Its
% Estimate and MedianCI columns retain their original interpretation.
ax = nexttile(t,14,[2 5]);
hold(ax,'on');
B = table();
labels = strings(0,1);
colors = zeros(0,3);
for i=1:9
    metrics = "BhattacharyyaRGB";
    if i~=1 && ~contains(S.Names(i),'historicalStretch')
        metrics = S.BDMetrics;
    end
    for j=1:numel(metrics)
        q = T(T.ConditionName==S.Names(i) & T.Metric==metrics(j),:);
        assert(height(q)==1,'swir:FigureSummary', ...
            'Missing BD summary %s / %s.',S.Names(i),metrics(j));
        B = [B;q]; %#ok<AGROW>
        labels(end+1,1) = S.ShortLabels(i) + " · " + ...
            replace(metrics(j),["BhattacharyyaRGB","BD_"],["RGB",""]); %#ok<AGROW>
        colors(end+1,:) = S.Colors(i,:); %#ok<AGROW>
    end
end
n = height(B);
for i=1:n
    errorbar(ax,B.Estimate(i),n+1-i, ...
        B.Estimate(i)-B.MedianCIL(i),B.MedianCIU(i)-B.Estimate(i), ...
        'horizontal','o','Color',colors(i,:), ...
        'MarkerFaceColor',colors(i,:),'LineWidth',1);
end
set(ax,'YTick',1:n,'YTickLabel',cellstr(flip(labels)), ...
    'YLim',[0 n+1],'FontSize',8);
xlabel(ax,'Median BD (participant-bootstrap 95% CI)');
title(ax,'C  Joint and marginal RGB separation');
swir.figure_axes(ax);
ax.FontSize = 8;
subtitle(t,sprintf('A: %s, one minute | B–C: five-minute %s | reader %s | run %s', ...
    subjects(1),X.Run.Scope,reader,X.Run.ID), ...
    'Interpreter','none','FontSize',8);

codeFiles = [string(mfilename('fullpath')) + ".m"; helperFile];
R = swir.figure_export(X,f,struct('DeltaE',D,'BD',B,'Images',images), ...
    [images.Path;codeFiles]);
clear cleanup
fprintf('Figure 6 with compact panel B saved: %s\n',R.OutputFolder);
end
