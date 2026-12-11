function imgStack = loadImageStackFromFolder(folderPath, wavelengthNames)
%M1_LOADIMAGESTACKFROMFOLDER Load six wavelength .mat files into a cell array.
%
% This uses loadNumericMatImage, which prioritizes the historical field name
% "img" when present.

    folderPath = string(folderPath);

    imgStack = cell(1, numel(wavelengthNames));

    for k = 1:numel(wavelengthNames)

        curFile = fullfile(folderPath, wavelengthNames(k));

        if exist(char(curFile), "file") ~= 2
            error("Missing image file: %s", curFile);
        end

        imgStack{k} = loadNumericMatImage(curFile);

    end
end