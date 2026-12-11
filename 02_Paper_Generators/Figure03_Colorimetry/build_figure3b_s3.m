function [itaFigure, indicesFigure] = build_figure3b_s3(konicaDir, itaFile, outputDir)
%BUILD_FIGURE3B_S3 Draw the cohort ITA plot and skin index plots.
%   Derived from the end-of-study Figure 3 spectrophotometry script.
%   Pass the original Konica CSV directory and the frozen Paper15 ITA_used.csv.
%   Optionally pass an output directory to save both figures as vector PDFs.

if nargin < 3
    outputDir = "";
end
assert(isfolder(konicaDir), 'swir:KonicaDirectory', ...
    'The Konica data directory does not exist: %s', konicaDir);
assert(nargin>=2 && isfile(itaFile), 'swir:FrozenITA', ...
    'Pass ITA_used.csv from the completed Paper15 study run.');

% The cohort folder contains the source files for participant codes 07–30.
expectedSubjects = (7:30)';
itaTable = readtable(itaFile, 'TextType','string', 'VariableNamingRule','preserve');
assert(all(ismember({'Subject','ITA'},itaTable.Properties.VariableNames)), ...
    'swir:KonicaITA', 'The frozen ITA file needs Subject and ITA columns.');
subjectCodes = compose("subj_%02d",expectedSubjects);
[found, locations] = ismember(subjectCodes,string(itaTable.Subject));
assert(height(itaTable)==numel(subjectCodes) && all(found) && ...
    numel(unique(locations))==numel(subjectCodes) && isnumeric(itaTable.ITA) && ...
    all(isfinite(itaTable.ITA)), 'swir:KonicaITA', ...
    'The frozen ITA file must contain one finite ITA value per cohort participant.');
ita = itaTable.ITA(locations);
sourceFiles = dir(fullfile(konicaDir, '*.csv'));
% Accommodate the original source layout for one of the cohort files.
sourceFiles = [sourceFiles; dir(fullfile(konicaDir, 'Unused', 'sub26.csv'))];
sourceSubjects = NaN(numel(sourceFiles), 1);
for i = 1:numel(sourceFiles)
    code = regexp(sourceFiles(i).name, '\d+', 'match', 'once');
    if ~isempty(code)
        sourceSubjects(i) = str2double(code);
    end
end

melaninIndex = NaN(size(expectedSubjects));
hemoglobinIndex = NaN(size(expectedSubjects));
colors = NaN(numel(expectedSubjects), 3);
for i = 1:numel(expectedSubjects)
    matches = find(sourceSubjects == expectedSubjects(i));
    assert(numel(matches) == 1, 'swir:KonicaParticipant', ...
        'Expected one Konica CSV for cohort code %02d. Found %d.', ...
        expectedSubjects(i), numel(matches));
    sourcePath = fullfile(sourceFiles(matches).folder, sourceFiles(matches).name);
    readings = readtable(sourcePath, 'VariableNamingRule', 'preserve');
    assert(width(readings) >= 14 && height(readings) >= 2, ...
        'swir:KonicaFormat', 'Expected 14 columns and at least 2 data rows in %s.', sourcePath);

    % Preserve original color swatches and the index summary from Konica data.
    lab = median(readings{2:end, 12:14}, 1);
    melaninIndex(i) = median(readings{2:end, 6});
    hemoglobinIndex(i) = median(readings{2:end, 7});
    colors(i, :) = lab2rgb(lab);
end

[ita, order] = sort(ita);
colors = colors(order, :);
subjectOrder = (1:numel(ita))';
boundaries = [-60 -30 10 28 41 55 91];
category = discretize(ita, boundaries);
categoryLabels = ["Dark", "Brown", "Tan", "Intermediate", "Light", "Very Light"];

itaFigure = figure('Name', 'Figure 3B');
itaAxes = axes(itaFigure);
hold(itaAxes, 'on');
for i = 1:numel(categoryLabels)-1
    y = boundaries(i+1);
    plot(itaAxes, [-5 numel(ita)+2], [y y], 'k-');
    label = sprintf('%s (n=%d)', categoryLabels(i), nnz(category == i));
    text(itaAxes, -4, mean(boundaries(i:i+1)), label, 'FontSize', 20);
end
drawParticipantPoints(itaAxes, subjectOrder, ita, colors);
ylabel(itaAxes, 'ITA (degrees)');
xlim(itaAxes, [-5 25]);
yticks(itaAxes, [-50 -30 0 10 28 41 55]);
set(itaAxes, 'FontSize', 25, 'LineWidth', 5);

indicesFigure = figure('Name', 'Figure S3');
layout = tiledlayout(indicesFigure, 1, 2, 'TileSpacing', 'tight');
melaninAxes = nexttile(layout);
drawParticipantPoints(melaninAxes, subjectOrder, melaninIndex(order), colors);
ylabel(melaninAxes, 'Melanin Index');
hemoglobinAxes = nexttile(layout);
drawParticipantPoints(hemoglobinAxes, subjectOrder, hemoglobinIndex(order), colors);
ylabel(hemoglobinAxes, 'Hemoglobin Index');
set([melaninAxes, hemoglobinAxes], 'FontSize', 25, 'LineWidth', 5);

if strlength(outputDir) > 0
    if ~isfolder(outputDir)
        mkdir(outputDir);
    end
    exportgraphics(itaAxes, fullfile(outputDir, 'Figure_3B_ITA.pdf'), 'ContentType', 'vector');
    exportgraphics(layout, fullfile(outputDir, 'Figure_S3_Indices.pdf'), 'ContentType', 'vector');
end
end

function drawParticipantPoints(ax, x, y, colors)
hold(ax, 'on');
for i = 1:numel(x)
    plot(ax, x(i), y(i), 'ko', 'MarkerFaceColor', colors(i, :), 'MarkerSize', 20);
end
xlabel(ax, 'Subject');
xticks(ax, 1:2:numel(x));
end
