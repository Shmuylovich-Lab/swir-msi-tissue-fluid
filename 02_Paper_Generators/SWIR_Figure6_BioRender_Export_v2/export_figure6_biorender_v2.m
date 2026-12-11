function R = export_figure6_biorender_v2(projectRoot,runID,varargin)
%EXPORT_FIGURE6_BIORENDER_V2 Separate Figure 6 image and compact plot assets.
% R = export_figure6_biorender_v2(projectRoot,runID)
% R = export_figure6_biorender_v2(projectRoot,runID,'ChooseCrop',true)
% R = export_figure6_biorender_v2(projectRoot,runID, ...
%                               'CropBox',[x1 y1 x2 y2])
%
% Panel A: subject 24, one_min (acquisition 2), nine saved RGB conditions.
% Default display crop: inclusive columns 51:380, rows 21:460 (330 x 440).
% This is the original make_16_shared_panel_A crop, NOT an imcrop rectangle.
% Normalization and display stretch have already occurred on the full grid.
% This exporter reads P.Images directly: it does not render/re-normalize RGB,
% load legacy encoded arrays, or alter analysis ROI masks or locked results.
%
% B/C: Reader 1, five-minute cohort, exact summaries/intervals from this lock.
% Green/blue background groups are unencoded/encoded. Orange squares identify
% VIS/NIR; purple circles identify SWIR. Unencoded open / encoded filled.
%
% Outputs are written to a new timestamped folder under this run's figures.
% Clean PNG8 files are for BioRender; PNG16 and cropped double MAT retain
% higher precision. Invalid support, when present, is PNG alpha, never a
% fabricated RGB value. A separate binary support mask documents that alpha.

narginchk(2,inf);
ip=inputParser;
addParameter(ip,'CropBox',[51 21 380 460],@(v)isnumeric(v)&&numel(v)==4);
addParameter(ip,'ChooseCrop',false,@(v)islogical(v)&&isscalar(v));
addParameter(ip,'WriteFullField',true,@(v)islogical(v)&&isscalar(v));
addParameter(ip,'Resolution',600,@(v)isnumeric(v)&&isscalar(v)&&isfinite(v)&& ...
    v>=150&&v<=2400&&v==fix(v));
addParameter(ip,'OutputFolder',"", ...
    @(v)ischar(v)||(isstring(v)&&isscalar(v)));
parse(ip,varargin{:});o=ip.Results;
projectRoot=string(projectRoot);runID=string(runID);
assert(isscalar(projectRoot)&&isfolder(projectRoot)&& ...
    isfile(fullfile(projectRoot,'startup_swir.m')), ...
    'swir:Figure6Project','Select the existing SWIR_MSI_Project folder.');
assert(isscalar(runID)&&~ismissing(runID)&&strlength(runID)>0&& ...
    ~isempty(regexp(char(runID),'^[A-Za-z0-9][A-Za-z0-9_-]*$','once')), ...
    'swir:Figure6Run','Provide one valid locked run ID.');
addpath(char(projectRoot));projectRoot=startup_swir(projectRoot);
lockFile=fullfile(projectRoot,'tables','locked',runID,'LOCK.json');
assert(isfile(lockFile),'swir:Figure6Unlocked', ...
    ['This export requires the completed run to be locked. After its successful ' ...
     'comparison, run run_05_lock(projectRoot,runID) once, then export again.']);
X=swir.figure_context(projectRoot,runID,'Figure_06',"condition_summary.csv");
assert(string(X.Run.Scope)=="cohort",'swir:Figure6Cohort', ...
    'Figure 6 B/C require the full-cohort lock.');
E=X.Run.Config.Encoding;
assert(string(E.Method)=="subtract_then_per_band_minmax"&& ...
    E.ReferenceBandIndex==3&&~E.ReplaceOutliers&&~E.ClipNegative&& ...
    string(E.NormalizationDomain)=="entire_cropped_array", ...
    'swir:Figure6Encoding','The lock must declare pure subtraction and full-grid min-max.');

% One canonical acquisition read. The helper verifies its lock and RGB hash.
subject="subj_24";timepoint="one_min";reader="reader01";
fprintf('Figure 6A | %s / %s | reading saved RGB arrays...\n',subject,timepoint);
[~,P,source]=swir.figure_image(X,subject,timepoint,'iPhone_RGB');
assert(isfield(P,'RunID')&&string(P.RunID)==string(X.Run.ID)&& ...
    double(P.AcquisitionIndex)==2,'swir:Figure6Identity', ...
    'Expected this run''s subject24, one_min, acquisition2 saved product.');
names=["iPhone_RGB";"Raw_VISNIR_noStretch";"Raw_VISNIR_historicalStretch"; ...
    "Raw_SWIR_noStretch";"Raw_SWIR_historicalStretch"; ...
    "Encoded_VISNIR_noStretch";"Encoded_VISNIR_historicalStretch"; ...
    "Encoded_SWIR_noStretch";"Encoded_SWIR_historicalStretch"];
stems=["01_Photo";"02_VISNIR_unencoded_no_stretch"; ...
    "03_VISNIR_unencoded_stretched";"04_SWIR_unencoded_no_stretch"; ...
    "05_SWIR_unencoded_stretched";"06_VISNIR_encoded_no_stretch"; ...
    "07_VISNIR_encoded_stretched";"08_SWIR_encoded_no_stretch"; ...
    "09_SWIR_encoded_stretched"];
labels=["Photo";"VIS/NIR unencoded -";"VIS/NIR unencoded +"; ...
    "SWIR unencoded -";"SWIR unencoded +";"VIS/NIR encoded -"; ...
    "VIS/NIR encoded +";"SWIR encoded -";"SWIR encoded +"];
support=logical(P.Support);sz=size(support);
assert(ismatrix(P.Support)&&all(P.Support(:)==0|P.Support(:)==1)&&any(support(:)), ...
    'swir:Figure6Support','Invalid saved acquisition support.');
fullRGB=cell(9,1);fingerprints=strings(9,1);
for j=1:9
    k=find(string({P.Images.Name})==names(j));
    assert(isscalar(k),'swir:Figure6Condition','Missing/duplicate saved condition %s.',names(j));
    rgb=P.Images(k).RGB;
    assert(isa(rgb,'double')&&isreal(rgb)&&ndims(rgb)==3&&size(rgb,3)==3&& ...
        isequal([size(rgb,1) size(rgb,2)],sz)&&all(isfinite(rgb(:)))&& ...
        all(rgb(:)>=0&rgb(:)<=1),'swir:Figure6RGB', ...
        'Invalid saved RGB array for %s; refusing implicit clipping/rescaling.',names(j));
    fingerprints(j)=swir.hash_array(rgb);
    assert(fingerprints(j)==string(P.Images(k).Fingerprint), ...
        'swir:Figure6Fingerprint','Saved RGB fingerprint mismatch: %s.',names(j));
    fullRGB{j}=rgb;
end
EncodingChecks=verifyEncoding(P);
crop=validateCrop(o.CropBox,sz);
selection="Original Figure6 shared portrait crop";
if ~isequal(crop,[51 21 380 460]),selection="Explicit CropBox supplied by caller";end
if o.ChooseCrop
    crop=f6b_choose_crop(fullRGB{1},fullRGB{5},fullRGB{9},support,crop);
    crop=validateCrop(crop,sz);selection="Author selected shared display crop";
end

stamp=string(datetime('now','TimeZone','UTC','Format','yyyyMMdd_HHmmss_SSS'));
token=erase(string(char(java.util.UUID.randomUUID())),'-');

if strlength(string(o.OutputFolder)) == 0
    base = fullfile(X.Run.FigureRoot,'Figure_06_BioRender_v2');
else
    base = string(o.OutputFolder);
end

out = fullfile(base,stamp+"_"+extractBefore(token,9));

assert(~isfolder(out),'swir:Figure6Output','Refusing to overwrite an export folder.');
mkdir(out);imageFolder=fullfile(out,'A_cropped_png8');mkdir(imageFolder);
preciseFolder=fullfile(out,'A_cropped_png16');mkdir(preciseFolder);
sourceFolder=fullfile(out,'source_data');mkdir(sourceFolder);
if o.WriteFullField,fullFolder=fullfile(out,'A_full_field_png8');mkdir(fullFolder);end
R=struct('Version',"Figure6_BioRender_v2",'Status',"building", ...
    'RunID',string(X.Run.ID),'Subject',subject,'Timepoint',timepoint, ...
    'AcquisitionID',string(P.AcquisitionID),'AcquisitionIndex',double(P.AcquisitionIndex), ...
    'PrimaryReader',reader,'PlotTimepoint',"five_min",'OutputFolder',string(out), ...
    'ImageFolder',string(imageFolder),'CropBoxInclusiveXYXY',crop, ...
    'CropSelection',selection,'OriginalLegacyCropBox',[51 21 380 460], ...
    'OutputWidthPixels',crop(3)-crop(1)+1,'OutputHeightPixels',crop(4)-crop(2)+1, ...
    'SourceMAT',string(source.Path),'SourceMAT_SHA256',string(source.SHA256), ...
    'SourceLock',string(lockFile),'SourceLock_SHA256',swir.hash_file(lockFile), ...
    'SourceAnalysisCodeHash',string(X.Run.CodeHash),'RenderingBeforeCrop',true, ...
    'AdditionalRGBStretch',false,'AnalysisTablesRecomputed',false, ...
    'ROIsChanged',false,'AnatomicalArrowsAdded',false);
swir.write_json(fullfile(out,'export_manifest.json'),R);

try
    yy=crop(2):crop(4);xx=crop(1):crop(3);
    croppedSupport=support(yy,xx);
    assert(any(croppedSupport(:)),'swir:Figure6CropSupport','The crop contains no valid support.');
    imwrite(uint8(255*double(croppedSupport)),fullfile(sourceFolder,'A_crop_support.png'));
    CroppedRGB=cell(9,1);Assets=table();
    for j=1:9
        cropped=fullRGB{j}(yy,xx,:);CroppedRGB{j}=cropped;
        p8=fullfile(imageFolder,stems(j)+".png");
        p16=fullfile(preciseFolder,stems(j)+".png");
        writePNG(cropped,croppedSupport,p8,8);
        writePNG(cropped,croppedSupport,p16,16);
        fullPath="";fullHash="";
        if o.WriteFullField
            fullPath=fullfile(fullFolder,stems(j)+".png");
            writePNG(fullRGB{j},support,fullPath,8);fullHash=swir.hash_file(fullPath);
        end
        row=table(j,names(j),labels(j),string(p8),swir.hash_file(p8), ...
            string(p16),swir.hash_file(p16),fullPath,fullHash, ...
            fingerprints(j),swir.hash_array(cropped),size(cropped,2),size(cropped,1), ...
            nnz(croppedSupport),nnz(~croppedSupport), ...
            'VariableNames',{'Order','ConditionName','Label','PNG8','PNG8_SHA256', ...
            'PNG16','PNG16_SHA256','FullFieldPNG8','FullFieldPNG8_SHA256', ...
            'FullRGBFingerprint','CroppedRGBFingerprint','WidthPixels','HeightPixels', ...
            'SupportedPixels','TransparentPixels'});
        Assets=[Assets;row]; %#ok<AGROW>
        fprintf('  %s | %d x %d pixels\n',stems(j),size(cropped,2),size(cropped,1));
    end
    writetable(Assets,fullfile(sourceFolder,'A_image_assets.csv'));
    Crop=table(subject,timepoint,crop(1),crop(2),crop(3),crop(4), ...
        R.OutputWidthPixels,R.OutputHeightPixels,selection, ...
        'VariableNames',{'Subject','Timepoint','X1','Y1','X2','Y2', ...
        'WidthPixels','HeightPixels','Selection'});
    writetable(Crop,fullfile(sourceFolder,'A_crop_box.csv'));
    writetable(EncodingChecks,fullfile(sourceFolder,'encoding_validation.csv'));
    ConditionNames=names;CropBoxInclusive=crop;Support=croppedSupport; %#ok<NASGU>
    Source=R; %#ok<NASGU>
    save(fullfile(sourceFolder,'A_cropped_numeric.mat'),'CroppedRGB', ...
        'ConditionNames','CropBoxInclusive','Support','Source','-v7.3');
    % A pixel mosaic for inspection only: never the source for a panel export.
    contact=contactSheet(CroppedRGB,croppedSupport);
    imwrite(contact,fullfile(out,'A_contact_sheet_3x3.png'));

    summaryFile=fullfile(X.Run.LockedRoot,'condition_summary.csv');
    [ok,msg]=copyfile(summaryFile,fullfile(sourceFolder,'condition_summary_locked.csv'));
    assert(ok,'swir:Figure6Copy','Could not copy locked summary: %s.',msg);
    assert(swir.hash_file(fullfile(sourceFolder,'condition_summary_locked.csv'))== ...
        swir.hash_file(summaryFile),'swir:Figure6Copy','Locked summary copy hash differs.');
    fprintf('Figure 6B/C | %s | exact locked estimates and intervals...\n',reader);
    [PlotFiles,PlotData]=f6b_plot_compact(X.Tables.condition_summary, ...
        fullfile(out,'B_C_compact'),reader,'RequireN24',true,'Resolution',o.Resolution);
    assert(all(PlotData.RunID==string(X.Run.ID)),'swir:Figure6PlotRun', ...
        'Plot source table belongs to another run.');
    [Palette,PaletteTable]=exportPalette(out);
    R.PlotFiles=PlotFiles;R.Palette=Palette;R.ImageCount=height(Assets);
    R.ConditionOrder=names;R.PNGQuantization="round(255*RGB) and round(65535*RGB)";
    R.UnsupportedPixels="Preserved RGB with support-derived PNG alpha";
    R.Status="complete";R.CompletedUTC=swir.utc_now();

    % Pin the export code separately from the frozen scientific pipeline code.
    packageFolder=fileparts(mfilename('fullpath'));
    sourceCode=["export_figure6_biorender_v2.m";"f6b_choose_crop.m"; ...
        "f6b_plot_compact.m";"RUN_FIGURE6_BIORENDER_EXPORT.m"];
    sourcePaths=[string(source.Path);summaryFile;string(lockFile); ...
        fullfile(X.Run.LockedRoot,'run_manifest.json'); ...
        fullfile(X.Run.LockedRoot,'figures.csv'); ...
        fullfile(packageFolder,sourceCode)];
    hashes=strings(size(sourcePaths));
    codeOut=fullfile(sourceFolder,'export_code');mkdir(codeOut);
    for j=1:numel(sourcePaths)
        assert(isfile(sourcePaths(j)),'swir:Figure6Code','Missing export dependency: %s.',sourcePaths(j));
        hashes(j)=swir.hash_file(sourcePaths(j));
    end
    for j=1:numel(sourceCode)
        [ok,msg]=copyfile(fullfile(packageFolder,sourceCode(j)),fullfile(codeOut,sourceCode(j)));
        assert(ok,'swir:Figure6Copy','Could not copy export code: %s.',msg);
        assert(swir.hash_file(fullfile(packageFolder,sourceCode(j)))== ...
            swir.hash_file(fullfile(codeOut,sourceCode(j))), ...
            'swir:Figure6Copy','Export code copy hash differs: %s.',sourceCode(j));
    end
    Sources=table(sourcePaths,hashes,'VariableNames',{'Path','SHA256'});
    writetable(Sources,fullfile(sourceFolder,'source_files_sha256.csv'));
    writeOutputGuide(out,R,PaletteTable);
    % Verify consumed original sources again before declaring completion.
    swir.figure_verify_source(X,source.Path);
    assert(swir.hash_file(source.Path)==string(source.SHA256), ...
        'swir:Figure6SourceChanged','Processed acquisition changed during export.');
    assert(swir.hash_file(lockFile)==R.SourceLock_SHA256, ...
        'swir:Figure6SourceChanged','Lock manifest changed during export.');
    for j=1:numel(X.SourceFiles)
        assert(swir.hash_file(X.SourceFiles(j))==X.SourceHashes(j), ...
            'swir:Figure6SourceChanged','Locked table changed during export.');
    end
    swir.write_json(fullfile(out,'export_manifest.json'),R);
catch ME
    R.Status="failed";R.ErrorIdentifier=string(ME.identifier);R.ErrorMessage=string(ME.message);
    swir.write_json(fullfile(out,'export_manifest.json'),R);
    rethrow(ME)
end
fprintf('\nFigure 6 assets complete.\nImages: %s\nPlots:  %s\nFolder: %s\n', ...
    imageFolder,fullfile(out,'B_C_compact'),out);
end

function crop=validateCrop(crop,sz)
crop=double(reshape(crop,1,4));
assert(all(isfinite(crop))&&all(crop==fix(crop))&&all(crop>=1)&& ...
    crop(1)<crop(3)&&crop(2)<crop(4)&&crop(3)<=sz(2)&&crop(4)<=sz(1), ...
    'swir:Figure6Crop','CropBox must be integer inclusive [x1 y1 x2 y2] inside the saved grid.');
end

function Checks=verifyEncoding(P)
assert(all(isfield(P,{'RawMSI','SignedMSI','EncodedMSI','EncodingAudit'})), ...
    'swir:Figure6Intermediates','Saved encoding intermediates are required.');
assert(ndims(P.RawMSI)==3&&size(P.RawMSI,3)==6&& ...
    isequal(size(P.RawMSI),size(P.SignedMSI),size(P.EncodedMSI))&& ...
    all(isfinite(P.RawMSI(:)))&&numel(P.EncodingAudit)==6, ...
    'swir:Figure6Intermediates','Invalid six-band encoding intermediates.');
bands=[540 650 850 1200 1300 1600];Checks=table();
for j=[1 2 4 5 6]
    d=double(P.RawMSI(:,:,3))-double(P.RawMSI(:,:,j));
    signed=double(P.SignedMSI(:,:,j));normalized=double(P.EncodedMSI(:,:,j));
    expected=mat2gray(d);a=P.EncodingAudit(j);
    eSigned=max(abs(signed(:)-d(:)));eNormalized=max(abs(normalized(:)-expected(:)));
    assert(all(isfinite(signed(:)))&&all(isfinite(normalized(:)))&& ...
        eSigned<=1e-12*max(1,max(abs(d(:))))&&eNormalized<=1e-12&& ...
        ~a.EncodingOutlierReplacement&&~a.EncodingClipping&& ...
        string(a.NormalizationDomain)=="entire_cropped_array", ...
        'swir:Figure6Encoding','Saved %d nm encoding differs from pure subtraction/min-max.',bands(j));
    Checks=[Checks;table(bands(j),eSigned,eNormalized, ...
        'VariableNames',{'WavelengthNM','SignedMaxAbsError','MinMaxMaxAbsError'})]; %#ok<AGROW>
end
assert(isequal(P.EncodedMSI(:,:,3),P.RawMSI(:,:,3)), ...
    'swir:Figure6Reference','The 850 nm reference must be the unmodified passthrough.');
end

function writePNG(rgb,support,path,bits)
% Class conversion is only output quantization; range checked before writing.
assert(all(isfinite(rgb(:)))&&all(rgb(:)>=0&rgb(:)<=1), ...
    'swir:Figure6PNG','Refusing to clip an invalid RGB array.');
if bits==8,Q=uint8(round(255*rgb));alpha=uint8(255*double(support));
elseif bits==16,Q=uint16(round(65535*rgb));alpha=uint16(65535*double(support));
else,error('swir:Figure6PNG','Unsupported PNG bit depth.');end
if all(support(:)),imwrite(Q,path);else,imwrite(Q,path,'Alpha',alpha);end
[check,~,a]=imread(path);
assert(isequal(check,Q),'swir:Figure6PNGRoundtrip','PNG pixels changed on write: %s.',path);
if ~all(support(:))
    assert(~isempty(a)&&isequal(a>0,support),'swir:Figure6PNGAlpha','PNG support alpha differs.');
end
end

function mosaic=contactSheet(images,support)
h=size(images{1},1);w=size(images{1},2);gap=12;
mosaic=repmat(uint8(255),3*h+4*gap,3*w+4*gap,3);
for j=1:9
    Q=uint8(round(255*images{j}));
    for c=1:3,v=Q(:,:,c);v(~support)=255;Q(:,:,c)=v;end
    rr=floor((j-1)/3);cc=mod(j-1,3);
    yy=gap+rr*(h+gap)+(1:h);xx=gap+cc*(w+gap)+(1:w);
    mosaic(yy,xx,:)=Q;
end
end

function [P,T]=exportPalette(out)
P=struct('PhotoHeader',[237 240 242]/255, ...
    'UnencodedHeader',[222 236 223]/255,'EncodedHeader',[222 235 248]/255, ...
    'UnencodedBand',[237 244 237]/255,'EncodedBand',[236 243 250]/255, ...
    'SWIR',[123 50 148]/255,'VISNIR',[212 119 16]/255,'Photo',[109 117 128]/255);
names=string(fieldnames(P));rgb=zeros(numel(names),3);hex=strings(numel(names),1);
for j=1:numel(names)
    rgb(j,:)=round(255*P.(names(j)));hex(j)=sprintf('#%02X%02X%02X',rgb(j,:));
end
T=table(names,rgb(:,1),rgb(:,2),rgb(:,3),hex, ...
    'VariableNames',{'Role','R','G','B','Hex'});
writetable(T,fullfile(out,'BioRender_palette.csv'));
swir.write_json(fullfile(out,'BioRender_palette.json'),P);
end

function writeOutputGuide(out,R,palette)
p=fullfile(out,'README_ASSETS.txt');f=fopen(p,'w');assert(f>=0,'Cannot create asset guide.');
guard=onCleanup(@()fclose(f)); %#ok<NASGU>
fprintf(f,'FIGURE 6 BIORENDER ASSETS\nRun: %s\n\n',R.RunID);
fprintf(f,'A_cropped_png8: the nine clean, numbered images to import into BioRender.\n');
box=R.CropBoxInclusiveXYXY;
fprintf(f,'Shared display crop: columns %d:%d and rows %d:%d; %d x %d pixels.\n', ...
    box(1),box(3),box(2),box(4),R.OutputWidthPixels,R.OutputHeightPixels);
fprintf(f,'All images: subj_24, one_min. No arrows, titles, frames, or new stretch.\n');
fprintf(f,'A_cropped_png16: corresponding high-precision PNGs.\n');
fprintf(f,'A_full_field_png8: uncropped images, if requested.\n');
fprintf(f,'A_contact_sheet_3x3.png: inspection only; order 1-9 left-to-right, row-by-row.\n\n');
fprintf(f,'B_C_compact: separate B/C PNG, vector PDF/SVG, editable FIG, exact source CSV.\n');
fprintf(f,'B uses mean DeltaE and saved participant-bootstrap confidence bounds.\n');
fprintf(f,'C uses median BD and saved participant-bootstrap confidence bounds.\n');
fprintf(f,'The plotted cohort is at five minutes; the qualitative images are at one minute.\n\n');
fprintf(f,'Green/blue backgrounds mean UNENCODED/ENCODED.\n');
fprintf(f,'Orange squares = VIS/NIR; purple circles = SWIR; gray triangle = photograph.\n');
fprintf(f,'Open markers = unencoded; filled markers = encoded. Minus/plus = display stretch.\n');
fprintf(f,'Header tints are intentionally slightly stronger than plot bands, as in the old figure.\n\n');
for j=1:height(palette),fprintf(f,'%s: %s\n',palette.Role(j),palette.Hex(j));end
fprintf(f,'\nsource_data contains crop metadata, source hashes, encoding validation, saved\n');
fprintf(f,'cropped double arrays, the consumed summary table, and a copy of the export code.\n');
fprintf(f,'The shared display crop does not change any ROI or cohort measurement.\n');
end
