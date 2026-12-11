function R = export_figure5_locked_assets(projectRoot, runID, outputRoot, opt)
%EXPORT_FIGURE5_LOCKED_ASSETS Figure 5 assets from the final locked pure run.
% No historical source loader, encoding, stretch, ROI changes or statistics.
%
% R = export_figure5_locked_assets(projectRoot, runID, outputRoot, opt)
% Required opt.SubjectNumbers: e.g., [9;9;9] for the manuscript cases.
% Required opt.Timepoints: e.g., ["pre";"one_min";"five_min"].
% A scalar timepoint may be used for several distinct subjects.
% Optional opt.CropRects: N-by-4 [x y width height], inclusive endpoints
%                        (same convention as the original Figure 5 exporter).
%                        Omit for full-field (601x601) image assets.
% Optional opt.PNGPixelScale: positive integer (default 1).
% Optional opt.ShowContactSheet: logical (default false).
%
% OUTPUT per acquisition: 12 component PNGs, native_crop.mat, contact_sheet.png.
% OUTPUT run: asset_manifest.csv, provenance.json.
% Uses the saved Encoded_SWIR_noStretch RGB planes for gray components;
% numeric P.EncodedMSI(:,:,4:6) are kept separately in native_crop.mat.
%

narginchk(4,4);
projectRoot = string(projectRoot);
runID = string(runID);
outputRoot = string(outputRoot);
assert(isscalar(projectRoot) && isfolder(projectRoot),'fig5:Project','Project missing.');
assert(isscalar(outputRoot) && strlength(outputRoot)>0,'fig5:Output','Specify a separate output root.');
assert(~startsWith(outputRoot, projectRoot + filesep) && outputRoot~=projectRoot, ...
    'fig5:OutputSafety','OutputRoot must not be inside the original project directory.');
assert(isfield(opt,'SubjectNumbers') && ~isempty(opt.SubjectNumbers), ...
    'fig5:Options','Supply opt.SubjectNumbers explicitly.');
assert(isfield(opt,'Timepoints') && ~isempty(opt.Timepoints), ...
    'fig5:Options','Supply opt.Timepoints explicitly.');

% Reader verifies frozen LOCK.json and manifest hash. Prioritize released
% code when this file has been placed under 02_Paper_Generators/Figure05_Narrowband.
packageRoot=string(fileparts(fileparts(fileparts(mfilename('fullpath')))));
releaseProject=fullfile(packageRoot,'01_Core_Pipeline','SWIR_MSI_Project');
assert(isfile(fullfile(releaseProject,'code','+swir','read_run.m')), ...
    'fig5:ReleasePath', ...
    'Install this exporter under the release Figure05_Narrowband folder first.');
addpath(char(releaseProject),'-begin');
addpath(char(fullfile(releaseProject,'code')),'-begin');
Run = swir.read_run(projectRoot,runID,'locked');
assert(string(Run.ID)==runID,'fig5:Run','Locked run ID mismatch.');

subjects = double(opt.SubjectNumbers(:));
assert(all(isfinite(subjects)) && all(subjects==fix(subjects)), ...
    'fig5:Subjects','Expected integer subject numbers.');
N = numel(subjects);
times = string(opt.Timepoints(:));
if numel(times)==1, times=repmat(times,N,1); end
assert(numel(times)==N && all(ismember(times, ["pre","one_min","five_min"])), ...
    'fig5:Timepoints','Timepoints must be pre, one_min, or five_min.');
assert(height(unique(table(subjects,times)))==N,'fig5:DuplicateCase', ...
    'Each subject/timepoint pair must be unique.');

if isfield(opt,'CropRects') && ~isempty(opt.CropRects)
    rects=double(opt.CropRects);
    assert(isequal(size(rects),[N 4]) && all(isfinite(rects(:))) && ...
        all(rects(:)==round(rects(:))) && all(rects(:,3:4)>0,'all'), ...
        'fig5:Crop','CropRects must be integer N-by-4 [x y width height].');
else
    rects=[]; % Full-field, not guessed manuscript crops.
end
pixelScale=1;
if isfield(opt,'PNGPixelScale') && ~isempty(opt.PNGPixelScale)
    pixelScale=double(opt.PNGPixelScale);
end
validateattributes(pixelScale,{'numeric'},{'scalar','integer','positive','finite'});
showSheet=false;
if isfield(opt,'ShowContactSheet'),showSheet=logical(opt.ShowContactSheet);end

% Read the index with the pipeline's CSV reader (explicit comma parsing).
idxFile = fullfile(Run.ProcessedRoot,'images_index.csv');
assert(isfile(idxFile),'fig5:Index','Missing images_index.csv.');
lockContext = struct('Run',Run,'Lock',swir.read_json(fullfile(Run.LockedRoot,'LOCK.json')));
indexHash = swir.figure_verify_source(lockContext,idxFile);
I=swir.read_table(idxFile);
requiredNames={ 'Subject','Timepoint','ResultFile','ResultSHA256' };
assert(all(ismember(requiredNames,I.Properties.VariableNames)), ...
    'fig5:IndexSchema','Missing expected index columns.');

stamp=string(datetime('now','TimeZone','UTC','Format','yyyyMMdd_HHmmss_SSS'));
outputDir=fullfile(outputRoot,"Figure5_locked_"+stamp);
assert(~isfolder(outputDir),'fig5:OutputExists','Output folder exists.');

waves=[540 650 850 1200 1300 1600];
assetRows=cell(0,9);
records=struct('Subject',{},'Timepoint',{},'SourceFile',{}, ...
    'SourceSHA256',{},'CropRect',{},'RawGrayLimits',{});

% Prevalidate every requested source BEFORE creating outputs.
cases=cell(N,1);
for j=1:N
    subject=string(sprintf('subj_%02d',subjects(j)));
    assert(ismember(subject,string(Run.Subjects)), ...
        'fig5:Subject','Subject %s is outside locked cohort.',subject);
    ix=find(string(I.Subject)==subject & string(I.Timepoint)==times(j));
    assert(numel(ix)==1,'fig5:Index','Expected one indexed acquisition %s %s.',subject,times(j));
    % Prefer the current copy if the completed project has been moved.
    sourceFile=fullfile(Run.ProcessedRoot,'images',subject,times(j)+".mat");
    if ~isfile(sourceFile),sourceFile=string(I.ResultFile(ix));end
    assert(isfile(sourceFile),'fig5:MissingFile','Image missing: %s',sourceFile);
    fileHash=string(swir.hash_file(sourceFile));
    assert(fileHash==string(I.ResultSHA256(ix)), ...
        'fig5:SourceChanged','Acquisition SHA256 mismatch for %s %s.',subject,times(j));
    L=load(char(sourceFile),'P');
    assert(isfield(L,'P'),'fig5:MAT','Acquisition MAT lacks P.');
    P=L.P;
    assert(string(P.Subject)==subject && string(P.Timepoint)==times(j) && ...
        string(P.RunID)==runID,'fig5:Identity','Acquisition identity mismatch.');
    assert(isequal(size(P.RawMSI),size(P.EncodedMSI)) && size(P.RawMSI,3)==6, ...
        'fig5:SourceSchema','Expected matched six-band raw/encoded arrays.');
    assert(isequal(size(P.Support),size(P.RawMSI(:,:,1))), ...
        'fig5:Support','Support size mismatch.');

    names=string({P.Images.Name});
    wanted=["iPhone_RGB","Encoded_SWIR_noStretch","Encoded_SWIR_historicalStretch"];
    for wn=wanted
        assert(nnz(names==wn)==1,'fig5:Condition','Missing/duplicate saved %s.',wn);
    end
    crop=[1 1 size(P.RawMSI,2)-1 size(P.RawMSI,1)-1];
    if ~isempty(rects),crop=rects(j,:);end
    assert(crop(1)>=1 && crop(2)>=1 && crop(1)+crop(3)<=size(P.RawMSI,2) && ...
        crop(2)+crop(4)<=size(P.RawMSI,1), ...
        'fig5:CropBounds','Crop outside grid for %s.',subject);
    cases{j}=struct('P',P,'Source',sourceFile,'Hash',fileHash, ...
        'Subject',subject,'Timepoint',times(j),'Crop',crop);
end

mkdir(char(outputDir));
for j=1:N
    C=cases{j}; P=C.P;
    subjectDir=fullfile(outputDir,C.Subject+"_"+C.Timepoint);
    mkdir(char(subjectDir));
    [r1,r2,c1,c2]=cropIndices(C.Crop);
    names=string({P.Images.Name});
    photo=double(P.Images(names=="iPhone_RGB").RGB);
    unstretched=double(P.Images(names=="Encoded_SWIR_noStretch").RGB);
    stretched=double(P.Images(names=="Encoded_SWIR_historicalStretch").RGB);

    assert(all([size(photo,1),size(photo,2)]==size(P.Support)) && ...
        isequal(size(photo),size(unstretched),size(stretched)), ...
        'fig5:RGBSchema','RGB image dimensions do not match.');

    rawNative=P.RawMSI(r1:r2,c1:c2,:);
    encodedNative=P.EncodedMSI(r1:r2,c1:c2,4:6);
    signedNative=P.SignedMSI(r1:r2,c1:c2,4:6);
    supportCrop=P.Support(r1:r2,c1:c2);
    rawLimits=zeros(6,2);
    assets=cell(12,3);
    assets(1,:)={'01_photo.png',photo(r1:r2,c1:c2,:), ...
        'Saved iPhone_RGB image; crop only'};
    for k=1:6
        [gray,lim]=swir.figure_plane(P.RawMSI(:,:,k),P.Support);
        rawLimits(k,:)=lim;
        assets(k+1,:)={sprintf('%02d_raw_%04dnm_gray.png',k+1,waves(k)), ...
            gray(r1:r2,c1:c2,:), ...
            'Full-field supported-pixel min/max gray display; crop afterward'};
    end
    for k=1:3
        % Precisely match the older Figure 5 visualization convention:
        % each grayscale component is the SAVED unstretched RGB plane.
        assets(k+7,:)={sprintf('%02d_encoded_%04dnm_gray.png',k+7,waves(k+3)), ...
            unstretched(r1:r2,c1:c2,k), ...
            'Saved encoded SWIR no-stretch RGB channel; NOT re-normalized'};
    end
    assets(11,:)={'11_encoded_unstretched_RGB.png', ...
        unstretched(r1:r2,c1:c2,:), 'Saved Encoded_SWIR_noStretch; crop only'};
    assets(12,:)={'12_encoded_stretched_RGB.png', ...
        stretched(r1:r2,c1:c2,:), 'Saved Encoded_SWIR_historicalStretch; crop only'};

    for k=1:size(assets,1)
        img=double(assets{k,2});
        assert(all(isfinite(img(:))) && all(img(:)>=-1e-12) && all(img(:)<=1+1e-12), ...
            'fig5:PNGRange','Unexpected pixels outside [0,1]: %s',assets{k,1});
        img=max(0,min(1,img)); % numerical rounding only
        if pixelScale>1, img=repelem(img,pixelScale,pixelScale,1); end
        dest=fullfile(subjectDir,string(assets{k,1}));
        imwrite(uint8(round(img*255)),char(dest));
        assetRows(end+1,:)={C.Subject,C.Timepoint,C.Source,C.Hash, ...
            string(assets{k,1}),string(assets{k,3}), ...
            string(dest),pixelScale, string(mat2str(C.Crop))}; %#ok<AGROW>
    end
    cropRect=C.Crop; sourceFile=C.Source; sourceSHA256=C.Hash; %#ok<NASGU>
    save(char(fullfile(subjectDir,'native_crop.mat')), ...
        'rawNative','encodedNative','signedNative','supportCrop','rawLimits', ...
        'cropRect','sourceFile','sourceSHA256','-v7.3');

    fig=figure('Color','w','Visible','off','Position',[50 50 1500 950]);
    t=tiledlayout(fig,3,4,'TileSpacing','compact','Padding','compact');
    title(t,C.Subject+" | "+C.Timepoint,'Interpreter','none');
    for k=1:12
        ax=nexttile(t);
        imshow(assets{k,2},'Parent',ax);
        title(ax,strrep(string(assets{k,1}),'_',' '),'Interpreter','none','FontSize',8);
    end
    exportgraphics(fig,char(fullfile(subjectDir,'contact_sheet.png')),'Resolution',180);
    if showSheet, set(fig,'Visible','on'); else, close(fig); end
    records(end+1)=struct('Subject',C.Subject,'Timepoint',C.Timepoint, ...
        'SourceFile',C.Source,'SourceSHA256',C.Hash, ...
        'CropRect',C.Crop,'RawGrayLimits',rawLimits); %#ok<AGROW>
    fprintf('Figure 5 | %s / %s | 12 PNG assets\n',C.Subject,C.Timepoint);
end

M=cell2table(assetRows,'VariableNames', ...
    {'Subject','Timepoint','SourceFile','SourceSHA256','Filename', ...
     'DisplayMethod','ExportPath','PNGPixelScale','CropRect'});
writetable(M,char(fullfile(outputDir,'asset_manifest.csv')));
provenance=struct('RunID',runID,'ProjectRoot',projectRoot, ...
    'Generator',string(mfilename('fullpath')), ...
    'SourceIndexSHA256',indexHash, ...
    'DisplayRule','Raw: full supported-pixel min/max via swir.figure_plane; encoded gray: saved unstretched RGB channels; RGB: saved P.Images', ...
    'NoRecomputation',true,'Subjects',{records},'CreatedUTC',string(datetime('now','TimeZone','UTC')));
fid=fopen(char(fullfile(outputDir,'provenance.json')),'w');
assert(fid>=0,'fig5:Write','Cannot write provenance JSON.');
cleanup=onCleanup(@()fclose(fid));
fprintf(fid,'%s',jsonencode(provenance));
clear cleanup;
R=struct('OutputFolder',outputDir,'Manifest',M,'Cases',{records});
fprintf('Figure 5 assets complete: %d acquisitions, %d component PNGs.\n%s\n',N,height(M),outputDir);
end

function [r1,r2,c1,c2]=cropIndices(crop)
% In the original exporter imcrop([x y width height]) included both ends.
c1=crop(1);c2=crop(1)+crop(3);
r1=crop(2);r2=crop(2)+crop(4);
end
