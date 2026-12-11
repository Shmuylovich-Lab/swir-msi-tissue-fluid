function iphoneRGB = loadIPhoneRGB(imageSetFolder)
%LOADIPHONERGB Load registered iPhone RGB crop for one timepoint.
%
% Expected file:
%   imageSetFolder/iphone_registered/iphone_registered_crop.mat
%
% Returns:
%   iphoneRGB as double RGB image in [0,1].
%
% If the file is missing, returns [].

    imageSetFolder = string(imageSetFolder);

    iphoneFile = fullfile(imageSetFolder, ...
        "iphone_registered", ...
        "iphone_registered_crop.mat");

    if exist(char(iphoneFile), "file") ~= 2
        warning("iPhone registered crop file not found:\n%s", iphoneFile);
        iphoneRGB = [];
        return
    end

    iphoneRGB = loadNumericMatImage(iphoneFile);
    iphoneRGB = squeeze(iphoneRGB);

    if ndims(iphoneRGB) ~= 3 || size(iphoneRGB,3) ~= 3
        error("iPhone image is not M x N x 3. Size was %s\nFile: %s", ...
            mat2str(size(iphoneRGB)), iphoneFile);
    end

    iphoneRGB = normalizeRGB01(iphoneRGB);
end