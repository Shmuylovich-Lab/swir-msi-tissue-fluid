function [A,info] = load_numeric(path,variable,kind)
%LOAD_NUMERIC Load an explicit MAT variable, or unambiguous numeric array.
% No resizing, crop guessing, TIFF rescaling, or replacement of invalid data.
if nargin<2,variable="";end
if nargin<3,kind="plane";end
path=string(path);variable=string(variable);kind=string(kind);
if ~isfile(path),error('swir:MissingInput','Missing input: %s',path);end
[~,~,ext]=fileparts(path);
if strcmpi(ext,'.mat')
    desc=whos('-file',path);
    if strlength(variable)==0
        valid=ismember(string({desc.class}),["double","single","uint8","uint16","int16","logical","uint32","int32"]);
        cand=find(valid);
        if numel(cand)~=1,error('swir:AmbiguousVariable','%s: specify one MAT variable in metadata.',path);end
        variable=string(desc(cand).name);
    end
    if ~ismember(variable,string({desc.name})),error('swir:Variable','%s lacks variable %s.',path,variable);end
    data=load(path,char(variable));A=data.(variable);
else
    if kind~="rgb" && kind~="mask",error('swir:Format','MSI inputs must be MAT arrays.');end
    A=imread(path);variable="image_pixels";
end
if ~(isnumeric(A)||islogical(A))||~isreal(A)||isempty(A)
    error('swir:InputType','Input must be a nonempty real numeric array: %s.',path);
end
if kind=="plane"||kind=="mask"
    if ~ismatrix(A),error('swir:InputShape','Expected H x W array: %s.',path);end
elseif kind=="rgb"
    if ndims(A)~=3||size(A,3)~=3,error('swir:InputShape','Expected H x W x 3 RGB: %s.',path);end
end
if any(~isfinite(A(:)))
    error('swir:NonfiniteInput','Nonfinite values in %s; encoding will not silently replace them.',path);
end
info=struct('Path',path,'Variable',variable,'SHA256',swir.hash_file(path), ...
    'Class',string(class(A)),'Size',size(A),'Minimum',double(min(A(:))),'Maximum',double(max(A(:))));
end
