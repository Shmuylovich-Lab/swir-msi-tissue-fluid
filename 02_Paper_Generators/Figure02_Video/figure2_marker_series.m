function [opening, values] = figure2_marker_series(markers, frameTimes, metric)
%FIGURE2_MARKER_SERIES Exact full-rate measurements for the Figure 2 images.
%   Return the measurement at elapsed t=0 and at the requested marker times.
%   The 10/40 s points are plotted as separate markers, not added to the
%   regularly sampled traces. No interpolation is used for marker metrics.
if isempty(markers)
    folder = fileparts(mfilename('fullpath'));
    markers = readtable(fullfile(folder,"figure_2_marker_metrics.csv"),"TextType","string");
elseif ~istable(markers)
    markers = readtable(markers,"TextType","string");
end
assert(all(ismember(["elapsed_time_s",string(metric)], ...
    string(markers.Properties.VariableNames))), 'Figure2:MarkerTable', ...
    'Marker metrics are missing elapsed time or the column %s.',char(metric));
times = figure2_numbers(markers.elapsed_time_s);
y = figure2_numbers(markers.(metric));
opening = atTime(times,y,0);
values = arrayfun(@(t)atTime(times,y,t),frameTimes);
end

function y = atTime(times,values,t)
i = find(abs(times-t)<1e-6);
assert(isscalar(i) && isfinite(values(i)), 'Figure2:MarkerTime', ...
    'No unique finite marker measurement at elapsed %g s.',t);
y = values(i);
end
