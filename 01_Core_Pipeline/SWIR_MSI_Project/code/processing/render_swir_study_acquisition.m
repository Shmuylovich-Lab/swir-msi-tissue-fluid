function [images, support, source] = render_swir_study_acquisition( ...
    subjectRoot, subjectNumber, acquisitionIndex)
%RENDER_SWIR_STUDY_ACQUISITION Apply the manuscript's histogram-off display policy.
% Uses the existing corrected/cropped and encoded MAT stacks without edits.
% The acquisition index follows MATLAB's historical timestamp-folder ordering.

    arguments
        subjectRoot (1,1) string
        subjectNumber (1,1) double {mustBeInteger, ...
            mustBeGreaterThanOrEqual(subjectNumber, 7), mustBeLessThanOrEqual(subjectNumber, 30)}
        acquisitionIndex (1,1) double {mustBeInteger, mustBePositive}
    end

    processingFolder = fileparts(mfilename('fullpath'));
    releaseFolder = fileparts(processingFolder);
    annotationHelpers = fullfile(releaseFolder, 'guis', 'roi06', 'helper_functions');
    analysisHelpers = fullfile(releaseFolder, 'analysis', 'shared_helpers');
    assert(isfile(fullfile(annotationHelpers, 'loadSubjectTimepoint.m')) && ...
        isfile(fullfile(analysisHelpers, 'r12_grant_render_all.m')), ...
        'swir:ReleaseLayout', 'Keep the processing, guis and analysis folders together.');

    priorPath = path;
    restorePath = onCleanup(@() path(priorPath)); %#ok<NASGU>
    addpath(annotationHelpers, analysisHelpers, '-begin');

    config = struct('SubjectRoot', subjectRoot, 'PostNumSet', acquisitionIndex, ...
        'HistogramEnabled', false, 'AnalysisRenderPolicy', "histogram_off_v1");
    [images, support, source] = r12_grant_render_all(config, subjectNumber);
    assert(all(~[images.HistogramEnabled]) && ...
        all([images.AnalysisRenderPolicy] == "histogram_off_v1"), ...
        'swir:DisplayPolicy', 'The study renderer must use the histogram-off policy.');
end
