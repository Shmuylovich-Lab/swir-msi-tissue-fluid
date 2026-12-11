% RUN_S12_AND_WORD_TABLES Export Figure S12 and Tables S1-S3.
packageRoot = fileparts(mfilename('fullpath'));
addpath(packageRoot, '-begin');

% A full standalone distribution may supply both verified numeric bundles.
sourceRoot = fullfile(packageRoot, 'source_data');
if isfile(fullfile(sourceRoot, 'table_source_manifest.json')) && ...
        isfile(fullfile(sourceRoot, 's12', 'bundle_manifest.json'))
    Report = export_s12_and_tables_v1();
else
    runFolder = uigetdir(pwd, 'Select SWIR_MSI_Project/tables/locked/<runID>');
    assert(~isequal(runFolder, 0), 'Run folder selection cancelled.');
    [lockedRoot, runID] = fileparts(runFolder);
    projectRoot = fileparts(fileparts(lockedRoot));
    assert(isfile(fullfile(runFolder, 'LOCK.json')) && ...
        strcmp(runFolder, fullfile(projectRoot, 'tables', 'locked', runID)), ...
        'swirTables:RunFolder', 'Select the run folder under tables/locked containing LOCK.json.');

    modelResultsFolder = uigetdir(projectRoot, ...
        'Select completed SAM scoring folder containing model_table_s2b.csv');
    assert(~isequal(modelResultsFolder, 0), 'SAM results folder selection cancelled.');
    Report = export_s12_and_tables_v1(projectRoot, runID, ...
        'ModelResultsFolder', modelResultsFolder);
end
disp(Report.OutputFolder)
