function [Files,Audit] = s7g_export_grid(tiles,stem,tilePixels,gutterPixels)
%S7G_EXPORT_GRID Export an unlabeled four-column, twelve-row image panel.
% [Files,Audit] = s7g_export_grid(tiles,stem,tilePixels,gutterPixels)
%
% tiles is a 12-by-4 cell array of square uint8 RGB crops in display order.
% The caller supplies tilePixels and gutterPixels; the original compact
% layout uses 320-pixel tiles separated by 6 white pixels. No outer margin,
% title, axes, ROI overlay, text, color adjustment or image normalization is
% added. Resizing uses the original exporter's bilinear imresize operation.
%
% PNG and TIFF are written directly from the assembled pixel array, so their
% layout is independent of MATLAB figure/axes size. The FIG contains one
% individually editable image object per tile, tagged rowXX_columnXX.
% Use the PNG or TIFF for final assembly; FIG is the editable companion.
%
% Files: PNG, TIFF, FIG, WidthPixels, HeightPixels, TilePixels, GutterPixels,
%        Rows, Columns, and OuterMarginPixels.
% Audit: 48 row-major records containing row/column, native/output tile
%        dimensions, inclusive canvas coordinates, and resizing status.
%
% This renderer does not read study data, choose subjects or fit statistics.
% Existing output files are refused. MATLAB rendering must be executed in
% the user's installation; this source has not been runtime-tested here.

narginchk(4,4);
assert(iscell(tiles)&&isequal(size(tiles),[12 4]), ...
    'swir:S7GridSize','Expected a 12-by-4 cell array of square RGB crops.');
validateattributes(tilePixels,{'numeric'}, ...
    {'real','scalar','finite','integer','>=',2,'<=',2048},mfilename,'tilePixels');
validateattributes(gutterPixels,{'numeric'}, ...
    {'real','scalar','finite','integer','nonnegative','<=',256},mfilename,'gutterPixels');
assert((ischar(stem)&&isrow(stem))||(isstring(stem)&&isscalar(stem)), ...
    'swir:S7GridPath','Provide one output filename stem.');
stem=string(stem);
assert(~ismissing(stem)&&strlength(strtrim(stem))>0, ...
    'swir:S7GridPath','The output filename stem cannot be empty.');
tilePixels=double(tilePixels);gutterPixels=double(gutterPixels);
[rows,cols]=size(tiles);n=rows*cols;stride=tilePixels+gutterPixels;
width=cols*tilePixels+(cols-1)*gutterPixels;
height=rows*tilePixels+(rows-1)*gutterPixels;
Files=struct('PNG',stem+".png",'TIFF',stem+".tif",'FIG',stem+".fig", ...
    'WidthPixels',width,'HeightPixels',height,'TilePixels',tilePixels, ...
    'GutterPixels',gutterPixels,'Rows',rows,'Columns',cols,'OuterMarginPixels',0);
for p=[Files.PNG Files.TIFF Files.FIG]
    assert(~isfile(p)&&~isfolder(p),'swir:S7GridExists', ...
        'Output already exists: %s. Use a new export folder.',p);
end

% Validate every tile before allocating the output or writing any file.
rowFromTop=repelem((1:rows)',cols);column=repmat((1:cols)',rows,1);
nativeHeight=zeros(n,1);nativeWidth=zeros(n,1);
for k=1:n
    rgb=tiles{rowFromTop(k),column(k)};
    assert(isa(rgb,'uint8')&&ndims(rgb)==3&&size(rgb,3)==3&& ...
        size(rgb,1)>0&&size(rgb,1)==size(rgb,2), ...
        'swir:S7GridTile','Tile (%d,%d) must be a nonempty square uint8 RGB crop.', ...
        rowFromTop(k),column(k));
    nativeHeight(k)=size(rgb,1);nativeWidth(k)=size(rgb,2);
end
x1=(column-1)*stride+1;y1=(rowFromTop-1)*stride+1;
x2=x1+tilePixels-1;y2=y1+tilePixels-1;
resampled=nativeHeight~=tilePixels;
resizeMethod=repmat("none",n,1);resizeMethod(resampled)="bilinear";
Audit=table(rowFromTop,column,nativeHeight,nativeWidth, ...
    repmat(tilePixels,n,1),repmat(tilePixels,n,1),x1,y1,x2,y2, ...
    resampled,resizeMethod,'VariableNames', ...
    {'RowFromTop','Column','NativeHeightPixels','NativeWidthPixels', ...
    'TileHeightPixels','TileWidthPixels','X1','Y1','X2','Y2','Resampled','ResizeMethod'});

[parent,name]=fileparts(char(stem));
if ~isempty(parent)&&~isfolder(parent)
    [ok,msg]=mkdir(parent);
    assert(ok,'swir:S7GridFolder','Could not create output folder: %s.',msg);
end
raster=repmat(uint8(255),height,width,3);

% The editable FIG uses one full-canvas axes. Its screen dimensions do not
% determine the raster exports, which are created directly below.
viewScale=min(1,880/max(width,height));
f=figure('Visible','off','Color','white','Units','pixels', ...
    'Position',[100 80 viewScale*width viewScale*height], ...
    'Name',name,'NumberTitle','off','InvertHardcopy','off');
guard=onCleanup(@()closeFigure(f)); %#ok<NASGU>
ax=axes('Parent',f,'Units','normalized','Position',[0 0 1 1], ...
    'XLim',[.5 width+.5],'YLim',[.5 height+.5],'YDir','reverse', ...
    'DataAspectRatio',[1 1 1],'Visible','off','Color','white', ...
    'NextPlot','add','Tag','Supplement7GridAxes');
for k=1:n
    rgb=tiles{rowFromTop(k),column(k)};
    if resampled(k)
        rgb=imresize(rgb,[tilePixels tilePixels],'bilinear');
    end
    rr=y1(k):y2(k);cc=x1(k):x2(k);
    raster(rr,cc,:)=rgb;
    image('Parent',ax,'CData',rgb,'XData',[x1(k) x2(k)], ...
        'YData',[y1(k) y2(k)], ...
        'Tag',sprintf('row%02d_column%02d',rowFromTop(k),column(k)));
end
f.UserData=struct('Layout',Files,'TilePlacement',Audit, ...
    'RasterPolicy',"Direct pixel assembly; bilinear resize only; no outer padding");

imwrite(raster,char(Files.PNG));
imwrite(raster,char(Files.TIFF),'Compression','lzw');
savefig(f,char(Files.FIG));
assert(isequal(imread(char(Files.PNG)),raster), ...
    'swir:S7GridPNG','The saved PNG does not match the assembled pixel array.');
assert(isequal(imread(char(Files.TIFF)),raster), ...
    'swir:S7GridTIFF','The saved TIFF does not match the assembled pixel array.');
end

function closeFigure(f)
if isgraphics(f),close(f);end
end
