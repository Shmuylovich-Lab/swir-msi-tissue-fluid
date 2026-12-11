function stages = prepare_swir_acquisition(raw, dark, flatField, xyOffsets, options)
%PREPARE_SWIR_ACQUISITION Implement the revised Methods for one acquisition.
% Use H-by-W-by-6 arrays ordered 540, 650, 850, 1200, 1300, 1600 nm.
% xyOffsets gives 6-by-2 translation vectors to the 850 nm grid in pixels.
% Optional landmarks refer to the chromatically aligned images. The function
% returns separate in-memory products and does not modify acquisition files.

    arguments
        raw {mustBeNumeric, mustBeReal, mustBeFinite}
        dark {mustBeNumeric, mustBeReal, mustBeFinite}
        flatField {mustBeNumeric, mustBeReal, mustBeFinite}
        xyOffsets (6,2) double {mustBeFinite}
        options.MovingPoints cell = {}
        options.FixedPoints cell = {}
        options.CropPosition double = []
    end

    assert(ndims(raw) == 3 && size(raw,3) == 6 && ~isempty(raw) && ...
        isequal(size(raw), size(dark), size(flatField)), 'swir:CalibrationShape', ...
        'Provide three matching, nonempty H-by-W-by-6 arrays.');
    assert(all(xyOffsets(3,:) == 0), 'swir:ChromaticReference', ...
        'The 850 nm reference must have zero chromatic offset.');
    register = ~isempty(options.MovingPoints) || ~isempty(options.FixedPoints);
    assert(~register || (numel(options.MovingPoints) == 6 && numel(options.FixedPoints) == 6), ...
        'swir:RegistrationPairs', 'Provide paired landmark arrays for each of the six bands.');

    raw = double(raw);
    dark = double(dark);
    flatField = double(flatField) - dark;
    assert(all(flatField(:) > 0), 'swir:FlatField', ...
        'Dark-corrected flat-field values must be positive to compute a gain map.');

    stages.Calibrated = zeros(size(raw));
    stages.ChromaticAligned = zeros(size(raw));
    for band = 1:6
        skin = raw(:,:,band);
        if band == 1
            skin = medfilt2(skin);
        end
        reference = flatField(:,:,band);
        gain = mean(reference(:)) ./ reference;
        stages.Calibrated(:,:,band) = (skin - dark(:,:,band)) .* gain;
        stages.ChromaticAligned(:,:,band) = imtranslate(stages.Calibrated(:,:,band), ...
            xyOffsets(band,:), 'linear', 'OutputView', 'same', 'FillValues', 0);
    end

    stages.FiducialAligned = [];
    final = stages.ChromaticAligned;
    if register
        referenceView = imref2d(size(raw(:,:,3)));
        for band = 1:6
            moving = options.MovingPoints{band};
            fixed = options.FixedPoints{band};
            assert(isnumeric(moving) && isnumeric(fixed) && isreal(moving) && ...
                isreal(fixed) && ismatrix(moving) && ...
                isequal(size(moving), size(fixed)) && size(moving,2) == 2 && ...
                size(moving,1) >= 2 && all(isfinite(moving(:))) && all(isfinite(fixed(:))), ...
                'swir:RegistrationPairs', 'Band %d requires matching finite N-by-2 landmark arrays.', band);
            transform = fitgeotform2d(moving, fixed, 'similarity');
            final(:,:,band) = imwarp(final(:,:,band), transform, 'OutputView', referenceView);
        end
        stages.FiducialAligned = final;
    end

    stages.Cropped = [];
    if ~isempty(options.CropPosition)
        validateattributes(options.CropPosition, {'double'}, ...
            {'real', 'finite', 'row', 'numel', 4}, mfilename, 'CropPosition');
        assert(all(options.CropPosition(3:4) > 0), 'swir:CropPosition', ...
            'The crop rectangle must have positive width and height.');
        firstBand = imcrop(final(:,:,1), options.CropPosition);
        assert(~isempty(firstBand), 'swir:CropPosition', ...
            'The crop rectangle must intersect the acquisition grid.');
        stages.Cropped = zeros(size(firstBand,1), size(firstBand,2), 6);
        stages.Cropped(:,:,1) = firstBand;
        for band = 2:6
            stages.Cropped(:,:,band) = imcrop(final(:,:,band), options.CropPosition);
        end
    end
end
