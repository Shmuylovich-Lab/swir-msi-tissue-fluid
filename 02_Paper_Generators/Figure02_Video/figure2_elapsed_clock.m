function clock = figure2_elapsed_clock()
%FIGURE2_ELAPSED_CLOCK Display clock, anchored at source frame 2 (zero-based).
%   Source CSV timestamps retain the original 30 fps video's time origin.
%   Figure 2 shows seconds since the first nonblack decoded source frame.
clock.origin = 2/30;
clock.frameTimes = [0 10 40];
clock.sourceFrameIndices = [2 302 1202];
clock.axisLabel = 'Time since first visible frame (s)';
clock.eventSpans = [10.7 11; 19.7 20.7; 25 30.3; 30.3 43.6] - clock.origin;
clock.eventLabelTimes = [10.85 20.2 27.65 36.85] - clock.origin;
clock.ticks = [0 10 20 30 40 43.2-clock.origin];
clock.tickLabels = {'0','10','20','30','40','43.1'};
clock.xLimits = [0 43.45-clock.origin];
end
