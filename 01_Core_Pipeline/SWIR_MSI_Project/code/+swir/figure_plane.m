function [rgb,limits] = figure_plane(plane,support,limits)
%FIGURE_PLANE Documented grayscale DISPLAY mapping of a numerical plane.
% No percentile clipping or outlier handling. Values remain saved in P.
plane=double(plane);valid=support&isfinite(plane);
assert(any(valid(:)),'swir:FigurePlane','No finite accepted plane pixels.');
if nargin<3||isempty(limits),limits=[min(plane(valid)) max(plane(valid))];end
assert(numel(limits)==2&&all(isfinite(limits))&&limits(2)>=limits(1),'swir:FigurePlane','Invalid display limits.');
if limits(2)==limits(1),g=zeros(size(plane));else,g=(plane-limits(1))/(limits(2)-limits(1));end
% Limits are full min/max or symmetric signed limits, so this only guards roundoff.
assert(all(g(valid)>=-1e-12&g(valid)<=1+1e-12),'swir:FigurePlane','Display limits exclude valid numerical values.');
g(~valid)=1;rgb=repmat(g,1,1,3);
end
