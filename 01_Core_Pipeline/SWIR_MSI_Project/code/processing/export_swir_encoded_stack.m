function encoded = export_swir_encoded_stack(croppedFolder, outputFolder, options)
%EXPORT_SWIR_ENCODED_STACK Apply the reference subtraction in natComm_pub.
% Inputs are the six original corrected, coregistered, cropped MAT images.
% If supplied, ArchivedFolder is checked for exact numeric equality.
% The optional output folder must be new. Source files are read only.

    arguments
        croppedFolder (1,1) string
        outputFolder (1,1) string = ""
        options.ArchivedFolder (1,1) string = ""
    end

    filenames = "swirimg_" + ["0540", "0650", "0850", "1200", "1300", "1600"] + ".mat";
    corrected = cell(1, numel(filenames));
    for band = 1:numel(filenames)
        filename = fullfile(croppedFolder, filenames(band));
        input = load(filename, 'var');
        corrected{band} = readPlane(input, 'var', filename);
        assert(isequal(size(corrected{band}), size(corrected{1})), ...
            'swir:ImageGrid', 'Corrected channel grids differ in %s.', filename);
    end

    reference850 = corrected{3};
    encoded = cell(size(corrected));
    for band = 1:numel(filenames)
        encoded{band} = reference850 - corrected{band};
        if strlength(options.ArchivedFolder) > 0
            filename = fullfile(options.ArchivedFolder, filenames(band));
            archived = load(filename, 'img');
            archivedImage = readPlane(archived, 'img', filename);
            assert(isequaln(encoded{band}, archivedImage), 'swir:EncodingParity', ...
                'The subtraction result differs from the archived input %s.', filename);
        end
    end

    if strlength(outputFolder) > 0
        assert(~isfolder(outputFolder) && ~isfile(outputFolder), ...
            'swir:OutputExists', 'Choose a new output folder. Already exists: %s.', outputFolder);
        [created, message, messageID] = mkdir(outputFolder);
        assert(created && isempty(messageID), 'swir:OutputFolder', ...
            'Could not create a new output folder %s. %s', outputFolder, message);
        for band = 1:numel(filenames)
            img = encoded{band};
            save(fullfile(outputFolder, filenames(band)), 'img');
        end
    end
end

function plane = readPlane(data, field, filename)
    assert(isfield(data, field) && isnumeric(data.(field)) && isreal(data.(field)), ...
        'swir:SourceFormat', 'Expected a real numeric %s field in %s.', field, filename);
    plane = squeeze(double(data.(field)));
    assert(ismatrix(plane) && ~isempty(plane), 'swir:ImageGrid', ...
        'Expected a nonempty two-dimensional image in %s.', filename);
end
