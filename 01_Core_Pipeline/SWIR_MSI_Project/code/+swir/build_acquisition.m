function P = build_acquisition(projectRoot,row,C)
%BUILD_ACQUISITION One acquisition -> signed, normalized and nine RGB products.
% All inputs come from cropped/preprocessed/aligned arrays. Archived encoded
% arrays and saved display PNGs are NEVER loaded into this production path.
projectRoot=swir.project(projectRoot);
if nargin<3,C=swir.config(projectRoot);end
assert(height(row)==1,'swir:Manifest','One manifest row required.');
required=["Subject","Timepoint","AcquisitionIndex","AcquisitionID","MSIFolder","IPhoneFile"];
assert(all(ismember(required,string(row.Properties.VariableNames))),'swir:Manifest','Acquisition manifest lacks required columns.');
msiFolder=swir.resolve_path(projectRoot,row.MSIFolder);
if strlength(msiFolder)==0,error('swir:MissingInput','MSIFolder is unset for %s/%s.',row.Subject,row.Timepoint);end
bandNames=["swirimg_0540.mat","swirimg_0650.mat","swirimg_0850.mat", ...
    "swirimg_1200.mat","swirimg_1300.mat","swirimg_1600.mat"];
varName=optional(row,"BandVariable","");raw=[];sources=struct([]);
for k=1:6
    [A,info]=swir.load_numeric(fullfile(msiFolder,bandNames(k)),varName,"plane");
    if k==1,raw=zeros(size(A,1),size(A,2),6);end
    if ~isequal(size(A),[size(raw,1) size(raw,2)])
        error('swir:GridMismatch','MSI bands have different dimensions; no implicit resizing is permitted.');
    end
    raw(:,:,k)=double(A);
    % Use the loader's actual record schema for the first source entry.
    if isempty(sources),sources=info;else,sources(k)=info;end
end
photoFile=swir.resolve_path(projectRoot,row.IPhoneFile);
if strlength(photoFile)==0,error('swir:MissingInput','Registered iPhone input is unset.');end
[photo,info]=swir.load_numeric(photoFile,optional(row,"IPhoneVariable",""),"rgb");sources(7)=info;
if ~isequal([size(photo,1) size(photo,2)],[size(raw,1) size(raw,2)])
    error('swir:GridMismatch','Registered iPhone and MSI must share the supplied crop/grid.');
end
% Preserve integer class until im2double/normalizeRGB01, avoiding uint16 errors.
photo=normalizeRGB01(photo);
support=true(size(raw,1),size(raw,2));
supportFile=swir.resolve_path(projectRoot,optional(row,"SupportFile",""));
if strlength(supportFile)>0
    [M,info]=swir.load_numeric(supportFile,optional(row,"SupportVariable",""),"mask");sources(8)=info;
    if ~isequal(size(M),size(support))||~all(M(:)==0|M(:)==1)
        error('swir:Support','Support must be a binary mask in the exact acquisition grid.');
    end
    support=logical(M);
end
if ~any(support(:)),error('swir:Support','Empty accepted support.');end
[signed,encoded,encodingAudit]=swir.encode_subtraction(raw);
subjNum=str2double(extractAfter(string(row.Subject),"subj_"));
params=getHistoricalRenderParams(row.Subject,double(row.AcquisitionIndex),subjNum-6);
params.count_lim=Inf; % Explicit v3 setting: disable histogram count-jump rule.
params.low_per=C.Rendering.LowPercentile;params.high_per=C.Rendering.HighPercentile;
params.thres_fact=C.Rendering.OutlierThresholdFactor;params.thres_fill=string(C.Rendering.FillMethod);
images=struct('Name',{},'RGB',{},'InputStack',{},'HasStretch',{},'Fingerprint',{});
images(1)=item("iPhone_RGB",photo,"registered_iPhone",false);
renderAudit=struct('ConditionName',{},'Parameters',{},'Channels',{});
rawCells=arrayfun(@(k)raw(:,:,k),1:6,'UniformOutput',false);
encCells=arrayfun(@(k)encoded(:,:,k),1:6,'UniformOutput',false);
n=1;
for stackID=1:2
    if stackID==1,stack=rawCells;prefix="Raw";else,stack=encCells;prefix="Encoded";end
    for blockID=1:2
        if blockID==1,indices=[1 2 3];block="VISNIR";else,indices=[4 5 6];block="SWIR";end
        for stretch=[false true]
            if stretch,suffix="historicalStretch";else,suffix="noStretch";end
            name=prefix+"_"+block+"_"+suffix;
            [rgb,ra]=renderPseudocolorHistoricalStyle(stack,indices,params,stretch);
            rgb=normalizeRGB01(rgb);n=n+1;images(n)=item(name,rgb,prefix,stretch);
            renderAudit(end+1)=struct('ConditionName',name,'Parameters',params,'Channels',ra); %#ok<AGROW>
        end
    end
end
assert(isequal(string({images.Name})',C.ConditionNames),'swir:Conditions','Unexpected condition order.');
P=struct('Subject',string(row.Subject),'AcquisitionID',string(row.AcquisitionID), ...
    'Timepoint',string(row.Timepoint),'AcquisitionIndex',double(row.AcquisitionIndex), ...
    'SourceHash',swir.hash_text(join(string({sources.SHA256}),"|")), ...
    'InputManifestRow',table2struct(row),'SourceFiles',sources, ...
    'Support',support,'RawMSI',raw,'SignedMSI',signed,'EncodedMSI',encoded, ...
    'Images',images,'EncodingAudit',encodingAudit,'RenderAudit',renderAudit, ...
    'PipelineVersion',C.PipelineVersion,'CreatedUTC',swir.utc_now(), ...
    'AnalysisGridID',optional(row,"AnalysisGridID",""),'CrossTimeAligned',false);
if ismember('CrossTimeAligned',row.Properties.VariableNames)
    P.CrossTimeAligned=ismember(lower(string(row.CrossTimeAligned)),["1","true","yes"]);
end
end
function value=optional(row,name,default)
value=default;if ismember(name,string(row.Properties.VariableNames)),value=string(row.(name));end
if ismissing(value),value=default;end
end
function I=item(name,rgb,stack,stretch)
assert(all(isfinite(rgb(:)))&&all(rgb(:)>=0&rgb(:)<=1),'swir:RGB','Invalid RGB output.');
I=struct('Name',name,'RGB',rgb,'InputStack',stack,'HasStretch',stretch,'Fingerprint',swir.hash_array(rgb));
end
