function R = make_figure_06B_compact_v1(projectRoot,runID)
%MAKE_FIGURE_06B_COMPACT_V1 Export compact Figure 6B from one locked run.
%   R = make_figure_06B_compact_v1(projectRoot,runID)
%   reads the primary reader's nine condition means and participant-bootstrap
%   confidence intervals from the hash-verified condition_summary.csv.
%
%   Outputs: PNG (300 dpi), vector PDF, editable FIG, full-precision plot
%   data, and provenance, in a new timestamped Figure_06B_compact_v1 folder.
%   No images, measurements, statistics, annotations, or locks are changed.
%   Keep this package beside the project; no existing file needs replacement.

narginchk(2,2);
projectRoot = string(projectRoot);
assert(isscalar(projectRoot) && isfolder(projectRoot), ...
    'swir:ProjectRoot','Select the existing SWIR_MSI_Project folder.');
assert(isfile(fullfile(projectRoot,'startup_swir.m')), ...
    'swir:ProjectRoot','startup_swir.m was not found in %s.',projectRoot);
addpath(char(projectRoot));
projectRoot = startup_swir(projectRoot);

% Resolve the original Figure 6 metadata through the existing locked reader.
% Its hash validation remains active; the new ID is only an export label.
X = swir.figure_context(projectRoot,runID,'Figure_06', ...
    "condition_summary.csv");
reader = string(X.Run.Config.PrimaryReader);
helperFile = string(fullfile(fileparts(mfilename('fullpath')), ...
    'draw_figure6B_compact_v1.m'));
assert(isfile(helperFile),'swir:FigureHelper', ...
    'Keep draw_figure6B_compact_v1.m beside this function.');
addpath(char(fileparts(helperFile)));
assert(string(which('draw_figure6B_compact_v1')) == helperFile, ...
    'swir:FigureHelper','Another draw_figure6B_compact_v1 shadows this package.');

X.ID = "Figure_06B_compact_v1";
stamp = string(datetime('now','TimeZone','UTC', ...
    'Format','yyyyMMdd_HHmmss_SSS'));
token = erase(string(char(java.util.UUID.randomUUID)),'-');
X.Out = fullfile(X.Run.FigureRoot,X.ID,stamp + "_" + extractBefore(token,9));
assert(~isfolder(X.Out),'swir:FigureDestination','Export folder already exists.');
oldNotes = string(X.Settings.Notes);
if ismissing(oldNotes),oldNotes = "";end
X.Settings.Notes = oldNotes + " | Compact Figure 6B v1: nine condition means " + ...
    "at five x positions; open/filled encoding markers; participant-bootstrap " + ...
    "95% intervals; rendering only.";

f = figure('Visible','off','Color','w','Units','centimeters', ...
    'Position',[2 2 11 9.1],'PaperUnits','centimeters', ...
    'PaperSize',[11 9.1],'PaperPosition',[0 0 11 9.1], ...
    'Renderer','painters');
cleanup = onCleanup(@()swir.figure_close(f)); %#ok<NASGU>
ax = axes('Parent',f,'Units','normalized','Position',[.18 .16 .79 .65]);
[D,~] = draw_figure6B_compact_v1(ax,X.Tables.condition_summary,reader);
annotation(f,'textbox',[.01 .92 .07 .07],'String','B', ...
    'FontName','Helvetica','FontSize',16,'FontWeight','bold', ...
    'LineStyle','none','Margin',0,'FitBoxToText','on');

codeFiles = [string(mfilename('fullpath')) + ".m"; helperFile];
R = swir.figure_export(X,f,struct('DeltaE',D),codeFiles);
clear cleanup
fprintf('Compact Figure 6B saved: %s\n',R.OutputFolder);
end
