function conditionTable = defineAblationConditions()
%DEFINEABLATIONCONDITIONS Define the 8 Milestone 1 pseudocolor conditions.
%
% The four base RGB constructions are:
%
%   1. Raw VIS/NIR:
%        R = 540 nm
%        G = 650 nm
%        B = 850 nm
%
%   2. Raw SWIR:
%        R = 1200 nm
%        G = 1300 nm
%        B = 1600 nm
%
%   3. Encoded VIS/NIR:
%        R = 540 - 850
%        G = 650 - 850
%        B = raw 850
%
%      Important:
%        The 850 channel is retained as the raw 850-nm image.
%        We do not use 850 - 850 for the B channel.
%
%   4. Encoded SWIR:
%        R = 1200 - 850
%        G = 1300 - 850
%        B = 1600 - 850
%
% Each base construction is rendered two ways:
%   A. no historical stretchlim/imadjust
%   B. with historical stretchlim/imadjust
%
% Notes:
%   The encoded image stack is whatever is stored in spec_encoded_set. Based on
%   the historical pipeline, this is the 850-referenced set. The 850 channel is
%   retained as channel 3.

    ConditionID = (1:8)';

    ConditionName = [
        "Raw_VISNIR_noStretch"
        "Raw_VISNIR_historicalStretch"
        "Raw_SWIR_noStretch"
        "Raw_SWIR_historicalStretch"
        "Encoded_VISNIR_noStretch"
        "Encoded_VISNIR_historicalStretch"
        "Encoded_SWIR_noStretch"
        "Encoded_SWIR_historicalStretch"
        ];

    InputStack = [
        "raw"
        "raw"
        "raw"
        "raw"
        "encoded"
        "encoded"
        "encoded"
        "encoded"
        ];

    SpectralGroup = [
        "VISNIR"
        "VISNIR"
        "SWIR"
        "SWIR"
        "VISNIR"
        "VISNIR"
        "SWIR"
        "SWIR"
        ];

    ApplyHistoricalStretch = [
        false
        true
        false
        true
        false
        true
        false
        true
        ];

    RGBChannelIndices = {
        [1 2 3]
        [1 2 3]
        [4 5 6]
        [4 5 6]
        [1 2 3]
        [1 2 3]
        [4 5 6]
        [4 5 6]
        };

    RGBLabel = [
        "R=540, G=650, B=850"
        "R=540, G=650, B=850"
        "R=1200, G=1300, B=1600"
        "R=1200, G=1300, B=1600"
        "R=540-850, G=650-850, B=raw850"
        "R=540-850, G=650-850, B=raw850"
        "R=1200-850, G=1300-850, B=1600-850"
        "R=1200-850, G=1300-850, B=1600-850"
        ];

    RenderLabel = strings(8,1);

    for i = 1:8
        if ApplyHistoricalStretch(i)
            RenderLabel(i) = "Historical stretchlim/imadjust";
        else
            RenderLabel(i) = "No historical stretch; mat2gray display only";
        end
    end

    conditionTable = table( ...
        ConditionID, ...
        ConditionName, ...
        InputStack, ...
        SpectralGroup, ...
        RGBChannelIndices, ...
        ApplyHistoricalStretch, ...
        RGBLabel, ...
        RenderLabel);
end