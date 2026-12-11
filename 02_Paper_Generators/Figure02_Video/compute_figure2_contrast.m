function T = compute_figure2_contrast(T, patches, cfg)
%COMPUTE_FIGURE2_CONTRAST Measure the fixed core and background from video.
%   T = compute_figure2_contrast(T, patches, cfg)
%   T contains an observation per video frame and modality, with original
%   video source_time_s (or time_s), status, modality and zero-based
%   measurement_x_source_px and measurement_y_source_px. A true is_marker
%   column excludes exact display frames from the reference statistics.
%   patches has one entry per T row. Each entry supplies coded luma in [0,1]
%   on the 960-by-540 WORKING grid, in a struct with fields luma, x0 and y0,
%   where x0/y0 specify the zero-based top-left grid location. Invalid rows
%   can supply an empty entry. Contrast is measured on this unregistered
%   pixel grid; the supplied center and annulus move with each observation.
%   cfg is the decoded measurement_config.json.
%
%   Output includes core_luma, ring_luma, core_pixels, ring_pixels,
%   weber_pct and weber_change_pp. The signed Weber convention is
%   100*(ring-core)/ring, where positive means darker at the site. Changes
%   are percentage points relative to each modality's opening median.

arguments
    T table
    patches
    cfg (1,1) struct
end

names = string(T.Properties.VariableNames);
required = ["modality","status","measurement_x_source_px","measurement_y_source_px"];
assert(all(ismember(required,names)),'Figure2:Trajectory','Missing tracked ROI columns.');
if ismember("source_time_s",names)
    t = asNumeric(T.source_time_s);
else
    assert(ismember("time_s",names),'Figure2:Trajectory','Missing original source-video time.');
    t = asNumeric(T.time_s);
end
assert(isvector(patches) && numel(patches)==height(T),'Figure2:Frames', ...
    'Expected a working-grid luma patch per observation.');
if isstruct(patches)
    patches = arrayfun(@(i) patches(i),(1:numel(patches)).','UniformOutput',false);
end
assert(iscell(patches),'Figure2:Frames','Supply patches in a cell or struct array.');
xy = ([asNumeric(T.measurement_x_source_px),asNumeric(T.measurement_y_source_px)]-1.5)/4;
mode = string(T.modality);
status = string(T.status);
tracked = strcmpi(status,"tracked");
eligibleRef = true(height(T),1);
if ismember("is_marker",names)
    eligibleRef = eligibleRef & ~asLogical(T.is_marker);
end
if ismember("analysis_reference",names)
    eligibleRef = eligibleRef & asLogical(T.analysis_reference);
end

% Preserve source statuses; also provide statuses specific to photometry.
T.contrast_status = status;
T.contrast_status(tracked) = "not_measured";
for c = ["core_luma","ring_luma","core_pixels","ring_pixels","weber_pct", ...
         "weber_change_pp","weber_change_vs_first_pp","core_luma_change_pct", ...
         "ring_luma_change_pct","reference_weber_pct"]
    T.(c) = nan(height(T),1);
end

if isfield(cfg,'geometry')
    models = cfg.geometry.modalities;
else
    models = cfg.modalities;
end
if iscell(models), models = [models{:}]; end
if ~isfield(cfg,'baseline_window_s')
    cfg.baseline_window_s = [.1 .4];
end
b = cfg.baseline_window_s(:);
assert(numel(b)==2 && all(isfinite(b)) && b(2)>=b(1),'Figure2:Baseline', ...
    'Expected an increasing two-element baseline_window_s.');
assert(all(ismember(mode,string({models.name}))),'Figure2:Geometry','ROI geometry is missing for a modality.');
if isfield(cfg,'exclude_windows_s') && ~isempty(cfg.exclude_windows_s)
    exclusions = cfg.exclude_windows_s;
    assert(isnumeric(exclusions) && size(exclusions,2)==2 && all(isfinite(exclusions),'all') ...
        && all(exclusions(:,2)>=exclusions(:,1)), 'Figure2:Exclusions', ...
        'Expected one [start end] row for each excluded window.');
    for i = 1:size(exclusions,1)
        omitted = tracked & within(t,exclusions(i,:));
        T.contrast_status(omitted) = "measurement_exclusion";
        tracked(omitted) = false;
    end
end

for m = unique(mode,'stable').'
    g = models(find(string({models.name})==m,1));
    radii = [g.core_radius,g.bg_inner_radius,g.bg_outer_radius];
    assert(all(isfinite(radii)) && radii(1)>0 && all(diff(radii)>0), ...
        'Figure2:Geometry','Expected 0 < core radius < inner ring < outer ring for %s.',m);
    angles = [];
    if isfield(g,'angle_exclusions'), angles = g.angle_exclusions; end
    validFrames = find(tracked & mode==m);
    for i = validFrames.'
        P = patches{i};
        if isempty(P) || ~all(isfinite(xy(i,:)))
            T.contrast_status(i) = "missing_image_or_center";
            continue
        end
        [core,ring,valid] = measureAt(P,xy(i,:),radii,angles,m);
        if ~valid
            T.contrast_status(i) = "incomplete_roi";
            continue
        end
        c = median(core);
        gmed = median(ring);
        if gmed<1/255
            T.contrast_status(i) = "low_background";
            continue
        end
        T.core_luma(i) = c;
        T.ring_luma(i) = gmed;
        T.core_pixels(i) = numel(core);
        T.ring_pixels(i) = numel(ring);
        T.weber_pct(i) = 100*(gmed-c)/gmed;
        T.contrast_status(i) = "ok";
    end
    ok = mode==m & T.contrast_status=="ok";
    ref = ok & eligibleRef & within(t,b);
    assert(nnz(ref)>=2,'Figure2:Baseline', ...
        'Need at least two measured non-marker opening frames for %s.',m);
    bw = median(T.weber_pct(ref));
    bc = median(T.core_luma(ref));
    bg = median(T.ring_luma(ref));
    T.reference_weber_pct(ok) = bw;
    T.weber_change_pp(ok) = T.weber_pct(ok)-bw;
    original = find(ok & eligibleRef);
    [~,i] = min(t(original));
    T.weber_change_vs_first_pp(ok) = T.weber_pct(ok)-T.weber_pct(original(i));
    if bc>0, T.core_luma_change_pct(ok) = 100*(T.core_luma(ok)/bc-1); end
    T.ring_luma_change_pct(ok) = 100*(T.ring_luma(ok)/bg-1);
end
end

function [cv,bv,ok] = measureAt(P,xy,r,angles,m)
cv=[]; bv=[]; ok=false;
if isnumeric(P)
    % Supplying a full coded-luma frame is also supported.
    assert(isequal(size(P),[540,960]),'Figure2:Frames', ...
        'Numeric entries must be full 540-by-960 luma frames.');
    P = struct('luma',P,'x0',0,'y0',0);
end
assert(isstruct(P) && all(isfield(P,{'luma','x0','y0'})), ...
    'Figure2:Frames','Each image patch needs luma, x0 and y0 fields.');
assert(ismatrix(P.luma) && isscalar(P.x0) && isscalar(P.y0) ...
    && all(isfinite([P.x0,P.y0])) && all([P.x0,P.y0]==fix([P.x0,P.y0])), ...
    'Figure2:Frames','The luma patch needs integer grid coordinates.');
x=ceil(xy(1)-r(3)):floor(xy(1)+r(3));
y=ceil(xy(2)-r(3)):floor(xy(2)+r(3));
if m=="SWIR1300", panel=[0 479]; elseif m=="iPhone", panel=[480 959]; else, panel=[0 959]; end
if min(x)<panel(1) || max(x)>panel(2) || min(y)<0 || max(y)>539, return; end
xi=x-P.x0+1; yi=y-P.y0+1;
if min(xi)<1 || max(xi)>size(P.luma,2) || min(yi)<1 || max(yi)>size(P.luma,1)
    return
end
[X,Y]=meshgrid(x-xy(1),y-xy(2));
R2=X.^2+Y.^2;
core=R2<=r(1)^2;
ring=R2>=r(2)^2 & R2<=r(3)^2;
if ~isempty(angles)
    assert(isnumeric(angles) && size(angles,2)==2 && all(isfinite(angles),'all'), ...
        'Figure2:Geometry','Expected [start end] rows for angle_exclusions.');
    a=atan2d(Y,X);
    for k=1:size(angles,1)
        width=angles(k,2)-angles(k,1);
        if abs(width)>=360
            ring(:)=false;
        else
            ring=ring & mod(a-angles(k,1),360)>mod(width,360);
        end
    end
end
V=double(P.luma(yi,xi));
cv=V(core); bv=V(ring);
ok=~isempty(cv) && ~isempty(bv) && all(isfinite(cv)) && all(isfinite(bv));
if ok
    assert(all(cv>=0 & cv<=1) && all(bv>=0 & bv<=1), ...
        'Figure2:Frames','Supply coded luma scaled to [0,1], not [0,255].');
end
end

function a=asNumeric(a)
if isnumeric(a) || islogical(a), a=double(a); else, a=str2double(string(a)); end
a=a(:);
end

function a=asLogical(a)
a=ismember(lower(string(a)),["true","1","yes"]);
a=a(:);
end

function yes=within(t,w)
yes=t>=w(1)-1e-8 & t<=w(2)+1e-8;
end
