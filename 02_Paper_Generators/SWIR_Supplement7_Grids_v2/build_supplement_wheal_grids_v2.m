function R = build_supplement_wheal_grids_v2(projectRoot,runID,varargin)
%BUILD_SUPPLEMENT_WHEAL_GRIDS_V2 Tight S7 grids from a current locked run.
% R = build_supplement_wheal_grids_v2(projectRoot,runID)
% R = build_supplement_wheal_grids_v2
% R = build_supplement_wheal_grids_v2(projectRoot,runID,'GutterPixels',2)
%
% Two clean panels, each 12 rows x 4 columns. Columns are encoded/stretched
% SWIR at pre, one_min and five_min, then five_min iPhone. Rows increase in
% ITA within darker (<10 degrees) and lighter (>=10 degrees) groups.
%
% Uses current P.Images, current Reader1 paired lesion geometry, and frozen
% subject metadata. The native saved RGB values are cropped before a final
% presentation resize; encoding, normalization, stretch and statistics are
% not repeated. Analysis exclusions do not blank displayed finite pixels.
%
% Optional one-minute DISPLAY translations are explicit, source-bound and
% recorded. No old Paper15 baseline transform or screenshot preset is used.
% This file belongs beside the project, outside its frozen code/metadata.

if nargin<1||isempty(projectRoot)||strlength(string(projectRoot))==0
    projectRoot=uigetdir(pwd,'Select SWIR_MSI_Project');
    assert(~isequal(projectRoot,0),'swir:S7Cancelled','No project selected.');
end
if nargin<2||isempty(runID)
    runID="pure_v1_20261206_040628_b716861c";
end
ip=inputParser;
addParameter(ip,'Group','both',@(v)isscalar(string(v))&&ismember(lower(string(v)),["both","darker","lighter"]));
addParameter(ip,'CropFactor',2.5,@(v)isnumeric(v)&&isreal(v)&&isscalar(v)&&isfinite(v)&&v>=1);
addParameter(ip,'TilePixels',320,@(v)isInt(v,128,2048));
addParameter(ip,'GutterPixels',6,@(v)isInt(v,0,64));
addParameter(ip,'OutputFolder',"",@textScalar);
addParameter(ip,'EarlyShiftsCSV',"",@textScalar);
addParameter(ip,'ReviewEarlySubjects',strings(0,1),@(v)isstring(v)||iscellstr(v)||ischar(v));
parse(ip,varargin{:});o=ip.Results;
projectRoot=string(projectRoot);runID=string(runID);
assert(isscalar(projectRoot)&&isfolder(projectRoot)&&isfile(fullfile(projectRoot,'startup_swir.m')), ...
    'swir:S7Project','Select the existing SWIR_MSI_Project folder.');
assert(isscalar(runID)&&~ismissing(runID)&&strlength(runID)>0&& ...
    ~isempty(regexp(char(runID),'^[A-Za-z0-9][A-Za-z0-9_-]*$','once')), ...
    'swir:S7Run','Provide one valid run ID.');
addpath(char(projectRoot));projectRoot=startup_swir(projectRoot);
lockFile=fullfile(projectRoot,'tables','locked',runID,'LOCK.json');
assert(isfile(lockFile),'swir:S7Unlocked', ...
    'Run %s must be locked with run_05_lock before exporting its figures.',runID);
X=swir.figure_context(projectRoot,runID,'Figure_S07',strings(0,1));
assert(string(X.Run.Scope)=="cohort"&&string(X.Run.Config.PrimaryReader)=="reader01", ...
    'swir:S7Cohort','Expected the complete cohort with Reader1 as primary reader.');
E=X.Run.Config.Encoding;
assert(string(E.Method)=="subtract_then_per_band_minmax"&&~E.ReplaceOutliers&& ...
    ~E.ClipNegative&&E.ReferenceBandIndex==3&&string(E.NormalizationDomain)=="entire_cropped_array", ...
    'swir:S7Encoding','Expected the corrected pure-subtraction/full-grid min-max run.');

% Read the same frozen metadata used by the cohort analyses.
M=swir.figure_subjects(X);M.Subject=string(M.Subject);
assert(height(M)==24&&numel(unique(M.Subject))==24&& ...
    isequal(sort(M.Subject),sort(string(X.Run.Subjects(:))))&&all(isfinite(M.ITA)), ...
    'swir:S7Subjects','Expected exactly 24 distinct cohort subjects with finite ITA.');
M=sortrows(M,{'ITA','Subject'});dark=M.ITA<10;
assert(nnz(dark)==12&&nnz(~dark)==12,'swir:S7Groups','Expected 12 darker and 12 lighter participants.');
assert(all(string(M.Group(dark))=="DPS")&&all(string(M.Group(~dark))=="LPS"), ...
    'swir:S7Groups','Frozen group labels disagree with the ITA threshold.');
groups=repmat("lighter",24,1);groups(dark)="darker";
rowNumber=zeros(24,1);rowNumber(dark)=(1:12)';rowNumber(~dark)=(1:12)';
requested=lower(string(o.Group));selected=requested=="both"|groups==requested;
reviewIDs=string(o.ReviewEarlySubjects);reviewIDs=reviewIDs(:);reviewIDs(reviewIDs=="")=[];
assert(all(~ismissing(reviewIDs))&&numel(unique(reviewIDs))==numel(reviewIDs)&& ...
    all(ismember(reviewIDs,M.Subject(selected))), ...
    'swir:S7ReviewSubjects','ReviewEarlySubjects must be distinct subjects in the selected group.');
if ~isempty(reviewIDs)
    assert(~isempty(which('cpselect')),'swir:S7ReviewToolbox', ...
        'The optional landmark review requires Image Processing Toolbox cpselect.');
end
[shiftInput,shiftHash]=readShifts(string(o.EarlyShiftsCSV),runID,M.Subject);

frozenNames=["subjects.csv";"figures.csv";"run_manifest.json"];
frozenPaths=fullfile(X.Run.LockedRoot,frozenNames);frozenHashes=strings(3,1);
for k=1:3,frozenHashes(k)=swir.figure_verify_source(X,frozenPaths(k));end
lockHash=swir.hash_file(lockFile);
base=string(o.OutputFolder);
if strlength(base)==0,base=fullfile(X.Run.FigureRoot,'Figure_S07_Compact_v2');end
stamp=string(datetime('now','TimeZone','UTC','Format','yyyyMMdd_HHmmss_SSS'));
token=erase(string(char(java.util.UUID.randomUUID())),'-');
out=fullfile(base,stamp+"_"+extractBefore(token,9));
assert(~isfolder(out)&&~isfile(out),'swir:S7Output','Output folder already exists.');
mkdir(out);native=fullfile(out,'native_tiles');mkdir(native);
sourceFolder=fullfile(out,'source_data');mkdir(sourceFolder);
R=struct('Version',"Supplement7_Grids_v2",'Status',"building", ...
    'RunID',string(X.Run.ID),'ReaderID',"reader01",'Group',requested, ...
    'OutputFolder',string(out),'StartedUTC',swir.utc_now(), ...
    'TilePixels',double(o.TilePixels),'GutterPixels',double(o.GutterPixels), ...
    'CropFactor',double(o.CropFactor),'AcquisitionIndices',[1 2 6 6], ...
    'Columns',["Pre SWIR","One-minute SWIR","Five-minute SWIR","Five-minute iPhone"], ...
    'SourceAnalysisCodeHash',string(X.Run.CodeHash),'SourceMetadataHash',string(X.Run.MetadataHash), ...
    'SourceLockSHA256',lockHash,'EncodingRecomputed',false,'StatisticsRecomputed',false, ...
    'AdditionalIntensityAdjustment',false,'AnalysisExclusionsAppliedToDisplay',false, ...
    'LegacyScreenshotPresetsApplied',false,'EarlyShiftsCSV',string(o.EarlyShiftsCSV), ...
    'EarlyShiftsCSV_SHA256',shiftHash,'ReviewEarlySubjects',reviewIDs, ...
    'MATLABVersion',string(version),'MATLABRelease',string(version('-release')));
manifest=fullfile(out,'export_manifest.json');swir.write_json(manifest,R);

try
    tiles=cell(24,4);rows=cell(24,1);tileRows=cell(24,1);sources=cell(24,1);
    shifts=cell(24,1);landmarks=cell(24,1);selectedIndices=find(selected);
    for j=1:numel(selectedIndices)
        k=selectedIndices(j);subject=M.Subject(k);
        fprintf('Supplement 7 | %2d/%2d | %s | %s row %d | ITA %+.1f\n', ...
            j,numel(selectedIndices),subject,groups(k),rowNumber(k),M.ITA(k));
        opts=struct('CropFactor',o.CropFactor,'InitialShift',[0 0], ...
            'ReviewEarly',ismember(subject,reviewIDs), ...
            'ExpectedEarlyMAT_SHA256',"",'ExpectedFiveMAT_SHA256',"");
        at=find(shiftInput.Subject==subject);
        if ~isempty(at)
            opts.InitialShift=[shiftInput.ShiftX(at) shiftInput.ShiftY(at)];
            opts.ExpectedEarlyMAT_SHA256=shiftInput.EarlyMAT_SHA256(at);
            opts.ExpectedFiveMAT_SHA256=shiftInput.FiveMinuteMAT_SHA256(at);
        end
        [tiles(k,:),row,ta,src,sr,lm]=s7g_subject_tiles(X,subject,opts);
        row.Group=groups(k);row.RowFromTop=rowNumber(k);row.ITA_deg=M.ITA(k);
        row.ShiftCSVRowUsed=~isempty(at);
        if ~isempty(at)&&all(opts.InitialShift==0)&&row.EarlyAlignmentMethod=="native_saved_grid"
            row.EarlyAlignmentMethod="source_bound_csv_zero";sr.AlignmentMethod=row.EarlyAlignmentMethod;
        end
        ta.Group=repmat(groups(k),4,1);ta.RowFromTop=repmat(rowNumber(k),4,1);
        ta.ITA_deg=repmat(M.ITA(k),4,1);
        png=strings(4,1);pngHash=png;
        tags=["01_SWIR_pre","02_SWIR_one_min","03_SWIR_five_min","04_iPhone_five_min"];
        for c=1:4
            stem=groups(k)+"_"+compose('%02d',rowNumber(k))+"_"+subject+"_"+tags(c);
            png(c)=fullfile(native,stem+".png");imwrite(tiles{k,c},png(c));
            pngHash(c)=swir.hash_file(png(c));
        end
        ta.NativePNG=png;ta.NativePNG_SHA256=pngHash;
        rows{k}=row;tileRows{k}=ta;sources{k}=src;shifts{k}=sr;landmarks{k}=lm;
    end
    RowKey=vertcat(rows{selected});TileSources=vertcat(tileRows{selected});
    SourceFiles=vertcat(sources{selected});EarlyShifts=vertcat(shifts{selected});
    RowKey=movevars(RowKey,{'Group','RowFromTop','Subject','ITA_deg'},'Before',1);
    R.RowKey=fullfile(out,'Wheal_grids_row_key.csv');writetable(RowKey,R.RowKey);
    R.EarlyShifts=fullfile(out,'Early_display_shifts.csv');writetable(EarlyShifts,R.EarlyShifts);
    writetable(TileSources,fullfile(sourceFolder,'tile_sources.csv'));
    ReviewRecords=landmarks(selected); %#ok<NASGU>
    save(fullfile(sourceFolder,'early_display_review_records.mat'),'ReviewRecords','-v7');

    R.DarkerPNG="";R.DarkerFIG="";R.DarkerTIFF="";
    R.LighterPNG="";R.LighterFIG="";R.LighterTIFF="";
    placement=cell(0,1);
    if any(selected&dark)
        [files,a]=s7g_export_grid(tiles(dark,:),fullfile(out,'Wheal_grids_darker_4x12'),o.TilePixels,o.GutterPixels);
        a.Group=repmat("darker",height(a),1);placement{end+1}=a;
        R.Darker=files;R.DarkerPNG=files.PNG;R.DarkerFIG=files.FIG;R.DarkerTIFF=files.TIFF;
    end
    if any(selected&~dark)
        [files,a]=s7g_export_grid(tiles(~dark,:),fullfile(out,'Wheal_grids_lighter_4x12'),o.TilePixels,o.GutterPixels);
        a.Group=repmat("lighter",height(a),1);placement{end+1}=a;
        R.Lighter=files;R.LighterPNG=files.PNG;R.LighterFIG=files.FIG;R.LighterTIFF=files.TIFF;
    end
    writetable(vertcat(placement{:}),fullfile(sourceFolder,'grid_tile_placement.csv'));

    % Copy small evidence files and rendering code. Large source image MATs
    % remain in the original run and are pinned in the source hash ledger.
    frozenCopy=fullfile(sourceFolder,'locked_inputs');mkdir(frozenCopy);
    for k=1:numel(frozenPaths)
        copyChecked(frozenPaths(k),fullfile(frozenCopy,frozenNames(k)),frozenHashes(k));
    end
    copyChecked(lockFile,fullfile(frozenCopy,'LOCK.json'),lockHash);
    SourceFiles=[SourceFiles;table([frozenPaths;string(lockFile)],[frozenHashes;lockHash], ...
        'VariableNames',{'Path','SHA256'})];
    if strlength(string(o.EarlyShiftsCSV))>0
        copyChecked(string(o.EarlyShiftsCSV),fullfile(sourceFolder,'input_early_display_shifts.csv'),shiftHash);
        SourceFiles=[SourceFiles;table(string(o.EarlyShiftsCSV),shiftHash,'VariableNames',{'Path','SHA256'})];
    end
    writetable(SourceFiles,fullfile(sourceFolder,'consumed_sources_sha256.csv'));
    codeFolder=fileparts(mfilename('fullpath'));codeCopy=fullfile(sourceFolder,'export_code');mkdir(codeCopy);
    names=["build_supplement_wheal_grids_v2.m";"s7g_subject_tiles.m"; ...
        "s7g_early_display.m";"s7g_export_grid.m";"RUN_SUPPLEMENT7_GRIDS.m"];
    hashes=strings(size(names));
    for k=1:numel(names)
        p=fullfile(codeFolder,names(k));hashes(k)=swir.hash_file(p);
        copyChecked(p,fullfile(codeCopy,names(k)),hashes(k));
    end
    writetable(table(names,hashes,'VariableNames',{'File','SHA256'}), ...
        fullfile(sourceFolder,'export_code_sha256.csv'));
    for k=1:numel(frozenPaths)
        assert(swir.hash_file(frozenPaths(k))==frozenHashes(k),'swir:S7Changed','Frozen metadata changed during export.');
    end
    assert(swir.hash_file(lockFile)==lockHash,'swir:S7Changed','The lock manifest changed during export.');
    R.RowsExported=height(RowKey);R.TilesExported=height(TileSources);
    R.DisplayShiftSubjects=RowKey.Subject(RowKey.EarlyShiftX~=0|RowKey.EarlyShiftY~=0);
    R.Status="complete";R.CompletedUTC=swir.utc_now();
    swir.write_json(manifest,R);R.Summary=RowKey;
catch ME
    R.Status="failed";R.ErrorIdentifier=string(ME.identifier);R.ErrorMessage=string(ME.message);
    swir.write_json(manifest,R);rethrow(ME)
end
fprintf('\nSupplement 7 complete: %d rows, %d tiles.\n%s\n',R.RowsExported,R.TilesExported,out);
if strlength(R.DarkerPNG)>0,fprintf('Darker:  %s\n',R.DarkerPNG);end
if strlength(R.LighterPNG)>0,fprintf('Lighter: %s\n',R.LighterPNG);end
fprintf('Row key: %s\n',R.RowKey);
end

function [T,sha]=readShifts(file,runID,subjects)
T=table(strings(0,1),zeros(0,1),zeros(0,1),strings(0,1),strings(0,1),strings(0,1), ...
    'VariableNames',{'Subject','ShiftX','ShiftY','RunID','EarlyMAT_SHA256','FiveMinuteMAT_SHA256'});
sha="";if strlength(file)==0,return,end
assert(isfile(file),'swir:S7Shifts','EarlyShiftsCSV was not found: %s.',file);
sha=swir.hash_file(file);
opts=detectImportOptions(file,'FileType','text','Delimiter',',','VariableNamingRule','preserve');
needed=string(T.Properties.VariableNames);
assert(all(ismember(needed,string(opts.VariableNames))),'swir:S7Shifts', ...
    'Use Early_display_shifts.csv from this exporter; source hashes and RunID are required.');
opts=setvartype(opts,cellstr(["Subject","RunID","EarlyMAT_SHA256","FiveMinuteMAT_SHA256"]),'string');
opts=setvartype(opts,{'ShiftX','ShiftY'},'double');T=readtable(file,opts);
assert(numel(unique(T.Subject))==height(T)&&all(ismember(T.Subject,subjects))&& ...
    all(T.RunID==runID)&&all(isfinite([T.ShiftX;T.ShiftY]))&& ...
    all([T.ShiftX;T.ShiftY]==fix([T.ShiftX;T.ShiftY])), ...
    'swir:S7Shifts','Shift rows must have unique cohort subjects, this RunID and integer offsets.');
for name=["EarlyMAT_SHA256","FiveMinuteMAT_SHA256"]
    h=T.(name);assert(all(~ismissing(h))&&all(strlength(h)==64)&& ...
        all(cellfun(@(s)~isempty(regexp(s,'^[0-9a-fA-F]{64}$','once')),cellstr(h))), ...
        'swir:S7Shifts','Each shift must identify its exact early and five-minute source files.');
    T.(name)=lower(h);
end
end

function copyChecked(source,dest,sha)
[ok,msg]=copyfile(source,dest);assert(ok,'swir:S7Copy','Could not copy %s: %s.',source,msg);
assert(swir.hash_file(dest)==string(sha),'swir:S7Copy','Exported source copy differs: %s.',dest);
end

function tf=isInt(v,lo,hi)
tf=isnumeric(v)&&isreal(v)&&isscalar(v)&&isfinite(v)&&v==fix(v)&&v>=lo&&v<=hi;
end

function tf=textScalar(v)
tf=(ischar(v)&&(isrow(v)||isempty(v)))||(isstring(v)&&isscalar(v)&&~ismissing(v));
end
