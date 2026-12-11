function [areaPx2, edge, quality] = compute_figure2_area(T, patches, cfg, mask)
%COMPUTE_FIGURE2_AREA Recompute the projected SWIR loss area from video ROIs.
%   [areaPx2,edge,quality] = compute_figure2_area(T,patches,cfg,mask)
%   T must contain source_time_s, modality, status, is_marker, and the
%   measurement_x/y_source_px coordinates from the ROI trajectory. Each
%   cell of patches is a struct with .luma (coded luma on the 960x540
%   working grid), .x0 and .y0 (zero-based integer grid origin of the crop).
%   mask is the 185x185 fixed swept needle corridor (true/nonzero excluded).
%
%   Output has one row per input observation. Columns follow the thresholds
%   in quality.thresholds_pct, default [15 20 25]. iPhone and excluded rows
%   have NaN area. edge flags a retained contour within one working pixel
%   of the circular search limit. Exact figure-marker frames are measured
%   but never used to define the original opening reference.
%
%   Requires Image Processing Toolbox for imgaussfilt and bwconncomp.

arguments
    T table
    patches cell
    cfg struct
    mask
end
need = ["source_time_s","modality","status","is_marker", ...
    "measurement_x_source_px","measurement_y_source_px"];
assert(all(ismember(need,string(T.Properties.VariableNames))), ...
    'Figure2:AreaColumns','Area observations are missing required columns.');
nObs = height(T);
assert(numel(patches)==nObs,'Figure2:AreaPatches', ...
    'A decoded patch slot is required for every observation.');

options = struct('thresholds_pct',[15 20 25],'search_radius_px',62, ...
    'seed_radius_px',24,'minimum_component_area_px2',15,'gaussian_sigma_px',1.5);
if isfield(cfg,'area')
    for key = string(fieldnames(options))'
        if isfield(cfg.area,key), options.(key) = cfg.area.(key); end
    end
end
tr = double(options.thresholds_pct(:).');
assert(~isempty(tr) && all(isfinite(tr) & tr>0) && all(diff(tr)>0), ...
    'Figure2:AreaThresholds','Specify finite positive thresholds in ascending order.');
validateattributes(options.search_radius_px,{'numeric'},{'scalar','real','finite','positive','<=',92});
validateattributes(options.seed_radius_px,{'numeric'},{'scalar','real','finite','positive'});
validateattributes(options.minimum_component_area_px2,{'numeric'},{'scalar','integer','positive'});
validateattributes(options.gaussian_sigma_px,{'numeric'},{'scalar','real','finite','positive'});
if ischar(mask) || isstring(mask), mask = imread(mask); end
validateattributes(mask,{'numeric','logical'},{'real','finite','size',[185 185]}, ...
    mfilename,'mask');
blocked = mask ~= 0;

[X,Y] = meshgrid(-92:92);
r = hypot(X,Y);
theta = atan2d(Y,X);
geos = cfg.geometry.modalities;
swirGeo = find(string({geos.name})=="SWIR1300");
assert(isscalar(swirGeo),'Figure2:AreaGeometry','Expected one SWIR geometry.');
g = geos(swirGeo);
assert(g.bg_outer_radius<=92,'Figure2:AreaGeometry','The registered background annulus must fit inside the patch.');
ring = r>=g.bg_inner_radius & r<=g.bg_outer_radius & ~blocked;
sector = g.angle_exclusions;
if isvector(sector) && numel(sector)==2, sector = reshape(sector,1,2); end
assert(isempty(sector) || size(sector,2)==2,'Figure2:AreaSectors', ...
    'Annulus exclusions must be angle pairs.');
for k = 1:size(sector,1)
    ring = ring & ~(theta>=sector(k,1) & theta<=sector(k,2));
end
inside = r<=options.search_radius_px & ~blocked;
seed = r<=options.seed_radius_px;
nearEdge = inside & r>=options.search_radius_px-1;
assert(nnz(ring)>100 && any(seed & inside,'all'),'Figure2:AreaMask', ...
    'The supplied geometry and tissue mask leave too little valid area or background.');

time = numcol(T.source_time_s);
valid = string(T.modality)=="SWIR1300" & string(T.status)=="tracked";
marker = ismember(lower(strtrim(string(T.is_marker))),["true","1"]);
tolerance = 1e-8;
ref = valid & ~marker & time>=cfg.baseline_window_s(1)-tolerance ...
    & time<=cfg.baseline_window_s(2)+tolerance;
assert(nnz(ref)>=2,'Figure2:AreaReference', ...
    'At least two tracked, non-marker SWIR baseline observations are required.');
cx = (numcol(T.measurement_x_source_px)-1.5)/4;
cy = (numcol(T.measurement_y_source_px)-1.5)/4;
bg = nan(nObs,1); normPatch = cell(nObs,1);
for j = find(valid).'
    p = patches{j};
    assert(isstruct(p) && all(isfield(p,{'luma','x0','y0'})), ...
        'Figure2:AreaPatch','Missing decoded SWIR patch for observation %d.',j);
    x = double(p.x0)+(0:size(p.luma,2)-1);
    y = double(p.y0)+(0:size(p.luma,1)-1);
    registered = interp2(x,y,double(p.luma),X+cx(j),Y+cy(j),'linear');
    assert(all(isfinite(registered),'all'),'Figure2:AreaPatchBounds', ...
        'Decoded SWIR patch does not cover the registered area at observation %d.',j);
    bg(j) = median(registered(ring));
    assert(bg(j)>0,'Figure2:AreaBackground', ...
        'SWIR background luma is zero at observation %d.',j);
    normPatch{j} = registered/bg(j);
end
reference = median(cat(3,normPatch{ref}),3);

sigma = options.gaussian_sigma_px;
filterSize = 2*floor(4*sigma+.5)+1;
support = imgaussfilt(double(~blocked),sigma, ...
    'FilterSize',filterSize,'Padding','symmetric','FilterDomain','spatial');
areaPx2 = nan(nObs,numel(tr));
edge = false(size(areaPx2));
for j = find(valid).'
    loss = 100 * (reference-normPatch{j})./max(reference,1e-8);
    loss(blocked) = 0;
    filtered = imgaussfilt(loss,sigma,'FilterSize',filterSize, ...
        'Padding','symmetric','FilterDomain','spatial') ./ max(support,1e-5);
    for k = 1:numel(tr)
        components = bwconncomp(inside & filtered>=tr(k),8);
        areaPx2(j,k) = 0;
        for c = 1:components.NumObjects
            pixels = components.PixelIdxList{c};
            if numel(pixels)>=options.minimum_component_area_px2 && any(seed(pixels))
                areaPx2(j,k) = areaPx2(j,k)+numel(pixels);
                edge(j,k) = edge(j,k) || any(nearEdge(pixels));
            end
        end
    end
end
quality = struct('thresholds_pct',tr,'ring_luma',bg,'baseline_rows',find(ref), ...
    'background_ring_pixels',nnz(ring),'usable_search_pixels',nnz(inside), ...
    'search_radius_px',options.search_radius_px);
end

function z = numcol(z)
if ~isnumeric(z), z = str2double(string(z)); end
z = double(z(:));
end
