function data = loadSubjectTimepoint(imageSetFolder)
%LOADSUBJECTTIMEPOINT Load raw and encoded image stacks for one timepoint.
%
% Inputs:
%   imageSetFolder:
%       Path to one timestamp folder, e.g.
%       subj_13/05-24-13-24-35
%
% Outputs:
%   data.rawStack:
%       cell array of six corrected/cropped/preprocessed channel images from
%       cropped_set_preprocess
%
%   data.encodedStack:
%       cell array of six 850-referenced/spectrally encoded channel images from
%       spec_encoded_set
%
%   data.wavelengthNames:
%       file names for the six channels
%
%   data.waveLabels:
%       wavelength labels

    imageSetFolder = string(imageSetFolder);

    rawFolder = fullfile(imageSetFolder, "cropped_set_preprocess");
    encodedFolder = fullfile(imageSetFolder, "spec_encoded_set");

    if ~exist(rawFolder, "dir")
        error("Missing raw/cropped folder: %s", rawFolder);
    end

    if ~exist(encodedFolder, "dir")
        error("Missing spectral encoded folder: %s", encodedFolder);
    end

    wavelengthNames = ["swirimg_0540.mat", ...
                       "swirimg_0650.mat", ...
                       "swirimg_0850.mat", ...
                       "swirimg_1200.mat", ...
                       "swirimg_1300.mat", ...
                       "swirimg_1600.mat"];

    waveLabels = ["540", "650", "850", "1200", "1300", "1600"];

    rawStack = loadImageStackFromFolder(rawFolder, wavelengthNames);
    encodedStack = loadImageStackFromFolder(encodedFolder, wavelengthNames);

    data = struct();
    data.imageSetFolder = imageSetFolder;
    data.rawFolder = string(rawFolder);
    data.encodedFolder = string(encodedFolder);
    data.wavelengthNames = wavelengthNames;
    data.waveLabels = waveLabels;
    data.rawStack = rawStack;
    data.encodedStack = encodedStack;
end