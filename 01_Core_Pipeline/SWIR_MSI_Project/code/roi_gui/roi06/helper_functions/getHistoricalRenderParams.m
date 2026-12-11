function renderParams = getHistoricalRenderParams(subjectID, num_set, subjLoopIndex)
%GETHISTORICALRENDERPARAMS Historical rendering parameters for ablation.
%
% This function centralizes the historical parameter state validated by the
% reconstruction audit.
%
% Historical subject-index mapping:
%   subj_07 -> subjLoopIndex 1
%   subj_08 -> subjLoopIndex 2
%   subj_09 -> subjLoopIndex 3
%   ...
%   subj_30 -> subjLoopIndex 24
%
% Documented reconstruction exceptions:
%   subj_13:
%       count_lim = 250, because all subj_13 saved pseudocolor files matched
%       exactly with count_lim=250 rather than the idx0=7 default value of 950.
%
%   subj_11:
%       the old script contained a blue-channel override for num_set 7-8, but
%       the saved pseudocolor files matched only when that override was not
%       applied. Therefore no subj_11 B-channel manual override is applied here.
%
%   subj_09:
%       R/G/B channel manual limits for num_set 7-9 are preserved.
%
%   subj_15:
%       G-channel manual limits for num_set 8 are preserved.

    subjectID = string(subjectID);

    background_adjust_count_lim = [850, 550, 250, 750, ...
        17000, 23000, 950, 950, 1500, ...
        2000, 100, 800, 200, 1500, ...
        800, 1500, 200, 200, 50, ...
        100, 950, 800, 50, 50];

    if subjLoopIndex < 1 || subjLoopIndex > numel(background_adjust_count_lim)
        error("Invalid subjLoopIndex=%d for background_adjust_count_lim.", subjLoopIndex);
    end

    count_lim = background_adjust_count_lim(subjLoopIndex);

    % Historical reconstruction exception:
    % subj_13 matched the saved pseudocolor files exactly only when count_lim=250,
    % rather than the idx0=7 subject-index value of 950.
    if subjectID == "subj_13"
        count_lim = 250;
    end

    renderParams = struct();

    renderParams.subjectID = subjectID;
    renderParams.num_set = num_set;
    renderParams.subjLoopIndex = subjLoopIndex;
    renderParams.count_lim = count_lim;

    renderParams.low_per = 0.15;
    renderParams.high_per = 0.98;
    renderParams.thres_fact = 4;
    renderParams.thres_fill = "nearest";

    renderParams.channelLimits = struct();
    renderParams.channelLimits.R = [];
    renderParams.channelLimits.G = [];
    renderParams.channelLimits.B = [];

    % Historical subj_09 manual channel limits.
    if subjectID == "subj_09" && any(num_set == [7 8 9])
        renderParams.channelLimits.R = [0.22 0.45];
        renderParams.channelLimits.G = [0.19 0.40];
        renderParams.channelLimits.B = [0.35 0.66];
    end

    % Historical subj_15 manual G-channel limit.
    if subjectID == "subj_15" && num_set == 8
        renderParams.channelLimits.G = [0.30 0.47];
    end

    % No subj_11 override is applied.
    % See header comment above.
end