function R = export_figure7_biorender_v1(projectRoot,runID,varargin)
%EXPORT_FIGURE7_BIORENDER_V1 Current locked Figure 7 images and plot assets.
% R = export_figure7_biorender_v1(projectRoot,runID)
% R = export_figure7_biorender_v1(projectRoot,runID,'Resolution',600)
% R = export_figure7_biorender_v1(projectRoot,runID, ...
%     'CropBoxes',[x1 y1 x2 y2; x1 y1 x2 y2])
%
% A: subject08 (lower ITA), subject19 (higher ITA); Reader1 scored paired ROIs.
%    Each participant: Photo before / 5 min, encoded SWIR before / 5 min.
%    Saved full-grid normalization and historical display stretch are kept.
%    Eight individual clean/outlined image assets use a shared crop per case.
% B: five-minute DeltaE versus ITA, with the saved HC3 fitted-mean band.
% C: saved reviewed pre/five_min DeltaE ROC curves for four modalities.
% D: saved reviewed pre/five_min joint/component BD ROC curves.
%
% The exporter reads the current consolidated lock and saved image/ROI
% products, rather than any historical Figure7/Paper15 data bundle. It never
% estimates new statistics. Keep this folder beside SWIR_MSI_Project so the
% frozen processing code and metadata remain unchanged. All derived assets
% go into a new timestamped folder under figures/<runID>/.

narginchk(2,inf);
ip=inputParser;
addParameter(ip,'Resolution',600,@(v)isnumeric(v)&&isscalar(v)&&isfinite(v)&& ...
    v==fix(v)&&v>=150&&v<=2400);
addParameter(ip,'CropBoxes',[],@(v)isnumeric(v)&&(isempty(v)||isequal(size(v),[2 4])));
addParameter(ip,'ContextFactor',2.5,@(v)isnumeric(v)&&isscalar(v)&&isfinite(v)&&v>=1);
addParameter(ip,'OutputFolder',"", ...
    @(v)ischar(v)||(isstring(v)&&isscalar(v)));
parse(ip,varargin{:});o=ip.Results;
projectRoot=string(projectRoot);runID=string(runID);
assert(isscalar(projectRoot)&&isfolder(projectRoot)&& ...
    isfile(fullfile(projectRoot,'startup_swir.m')), ...
    'swir:F7Project','Select the existing SWIR_MSI_Project folder.');
assert(isscalar(runID)&&~ismissing(runID)&&strlength(runID)>0&& ...
    ~isempty(regexp(char(runID),'^[A-Za-z0-9][A-Za-z0-9_-]*$','once')), ...
    'swir:F7Run','Provide one valid locked run ID.');
addpath(char(projectRoot));projectRoot=startup_swir(projectRoot);
lockFile=fullfile(projectRoot,'tables','locked',runID,'LOCK.json');
assert(isfile(lockFile),'swir:F7Unlocked', ...
    ['The completed run needs its normal lock before export. Following its ' ...
     'successful comparison, run run_05_lock(projectRoot,runID) once, then export again.']);
lockHash=swir.hash_file(lockFile);
required=["ita_diagnostics.csv","ita_fit_curves.csv","ita_regression.csv", ...
    "roc_curves.csv","roc_summary.csv"];
X=swir.figure_context(projectRoot,runID,'Figure_07',required);
E=X.Run.Config.Encoding;
assert(string(E.Method)=="subtract_then_per_band_minmax"&& ...
    E.ReferenceBandIndex==3&&~E.ReplaceOutliers&&~E.ClipNegative&& ...
    string(E.NormalizationDomain)=="entire_cropped_array", ...
    'swir:F7Encoding','Expected the corrected pure-subtraction/full-grid min-max run.');

fprintf('Figure 7 | %s | verifying saved tables and example sources...\n',runID);
G=f7b_load_tables(X);
frozenNames=[required(:);"subjects.csv";"figures.csv";"run_manifest.json"];
frozenPaths=fullfile(X.Run.LockedRoot,frozenNames);
frozenHashes=strings(size(frozenPaths));
for j=1:numel(frozenPaths)
    frozenHashes(j)=swir.figure_verify_source(X,frozenPaths(j));
end

stamp=string(datetime('now','TimeZone','UTC','Format','yyyyMMdd_HHmmss_SSS'));
token=erase(string(char(java.util.UUID.randomUUID())),'-');
if strlength(string(o.OutputFolder)) == 0
    base = fullfile(X.Run.FigureRoot,'Figure_07_BioRender_v1');
else
    base = string(o.OutputFolder);
end

out = fullfile(base,stamp+"_"+extractBefore(token,9));
assert(~isfolder(out),'swir:F7Output','Refusing to overwrite an existing export.');
mkdir(out);sourceFolder=fullfile(out,'source_data');mkdir(sourceFolder);
R=struct('Version',"Figure7_BioRender_v1",'Status',"building", ...
    'StartedUTC',swir.utc_now(),'RunID',string(X.Run.ID),'PrimaryReader',G.ReaderID, ...
    'Participants',G.N,'OutputFolder',string(out),'ResolutionDPI',o.Resolution, ...
    'SourceLock',string(lockFile),'SourceLock_SHA256',lockHash, ...
    'SourceAnalysisCodeHash',string(X.Run.CodeHash), ...
    'SourceReviewCodeHash',string(X.Run.ReviewCodeHash), ...
    'SourceMetadataHash',string(X.Run.MetadataHash), ...
    'MATLABVersion',string(version),'MATLABRelease',string(version('-release')), ...
    'PanelBTimepoint',"five_min",'ROCNegativeTimepoint',"pre", ...
    'ROCPositiveTimepoint',"five_min",'StatisticsRecomputed',false, ...
    'AdditionalRGBStretch',false,'ROIsChanged',false,'PresentationWarpApplied',false, ...
    'NativeGridCoveragePolicy',"reader01_common_coverage_v27");
manifestPath=fullfile(out,'export_manifest.json');swir.write_json(manifestPath,R);

try
    [ImageFiles,ImageAudit,ImageSources]=f7b_export_examples(X, ...
        fullfile(out,'A_examples'),'CropBoxes',o.CropBoxes, ...
        'ContextFactor',o.ContextFactor,'Resolution',o.Resolution);
    fprintf('Figure 7B-D | exporting saved points, HC3 band and reviewed ROC curves...\n');
    [PlotFiles,~]=f7b_plot_panels(G,fullfile(out,'B_C_D_plots'), ...
        'Resolution',o.Resolution,'Visible','off');

    % Preserve the exact consumed locked tables, alongside the selected
    % plotting values already exported by f7b_plot_panels.
    lockedCopy=fullfile(sourceFolder,'locked_inputs');mkdir(lockedCopy);
    for j=1:numel(frozenPaths)
        copyChecked(frozenPaths(j),fullfile(lockedCopy,frozenNames(j)),frozenHashes(j));
    end
    copyChecked(lockFile,fullfile(lockedCopy,'LOCK.json'),lockHash);
    Sources=table([frozenPaths;string(lockFile)],[frozenHashes;lockHash], ...
        'VariableNames',{'Path','SHA256'});
    Sources=[Sources;ImageSources];

    % Pin the rendering code separately from the scientific pipeline code.
    packageFolder=fileparts(mfilename('fullpath'));
    codeNames=["export_figure7_biorender_v1.m";"f7b_load_tables.m"; ...
        "f7b_export_examples.m";"f7b_plot_panels.m";"RUN_FIGURE7_BIORENDER_EXPORT.m"];
    codeCopy=fullfile(sourceFolder,'export_code');mkdir(codeCopy);
    codeHashes=strings(size(codeNames));
    for j=1:numel(codeNames)
        p=fullfile(packageFolder,codeNames(j));
        assert(isfile(p),'swir:F7Dependency','Missing export file: %s.',p);
        codeHashes(j)=swir.hash_file(p);
        copyChecked(p,fullfile(codeCopy,codeNames(j)),codeHashes(j));
    end
    Code=table(fullfile(packageFolder,codeNames),codeHashes, ...
        'VariableNames',{'Path','SHA256'});
    writetable(Code,fullfile(sourceFolder,'export_code_sha256.csv'));
    writetable(Sources,fullfile(sourceFolder,'consumed_sources_sha256.csv'));
    writetable(ImageAudit,fullfile(sourceFolder,'A_image_and_roi_audit.csv'));
    writetable(G.PhotoFitStats,fullfile(sourceFolder,'photography_fit_statistics.csv'));

    R.Images=ImageFiles;R.Plots=PlotFiles;R.ImageCount=height(ImageAudit);
    R.ExampleSubjects=ImageFiles.Subjects;R.ExampleITA=ImageFiles.ITA;
    R.CropBoxesInclusiveXYXY=ImageFiles.CropBoxesInclusiveXYXY;
    R.ROIStyle=ImageFiles.ROIStyle;
    R.PlotInterpretation=struct( ...
        'B',"Five-minute nominal Reader1 DeltaE; saved HC3 mean-response band", ...
        'C',"Reviewed paired pre/five_min DeltaE scores; saved All-subject ROC", ...
        'D',"Reviewed paired pre/five_min joint and component BD; saved All-subject ROC");
    writeGuide(out,R);

    % Recheck consumed inputs before calling this export complete. This does
    % not open raw band files or traverse unrelated image acquisitions.
    for j=1:height(Sources)
        assert(swir.hash_file(Sources.Path(j))==Sources.SHA256(j), ...
            'swir:F7SourceChanged','A consumed source changed during export: %s.',Sources.Path(j));
    end
    for j=1:height(Code)
        assert(swir.hash_file(Code.Path(j))==Code.SHA256(j), ...
            'swir:F7CodeChanged','Export code changed during export: %s.',Code.Path(j));
    end
    R.Status="complete";R.CompletedUTC=swir.utc_now();
    swir.write_json(manifestPath,R);
catch ME
    R.Status="failed";R.ErrorIdentifier=string(ME.identifier);R.ErrorMessage=string(ME.message);
    swir.write_json(manifestPath,R);rethrow(ME)
end
fprintf('\nFigure 7 assets complete.\nROI images: %s\nPlots:      %s\nOutput:     %s\n', ...
    ImageFiles.ROIFolder,fullfile(out,'B_C_D_plots'),out);
end

function copyChecked(source,destination,expectedHash)
[ok,msg]=copyfile(source,destination);
assert(ok,'swir:F7Copy','Could not copy %s: %s.',source,msg);
assert(swir.hash_file(destination)==string(expectedHash), ...
    'swir:F7Copy','Exported source copy hash differs: %s.',destination);
end

function writeGuide(out,R)
fid=fopen(fullfile(out,'START_HERE.txt'),'w');
assert(fid>=0,'swir:F7Guide','Could not write the output guide.');
guard=onCleanup(@()fclose(fid)); %#ok<NASGU>
fprintf(fid,'FIGURE 7 BIORENDER ASSETS\nRun: %s\n\n',R.RunID);
fprintf(fid,'PANEL A\nA_examples/Tiles_With_ROI: eight outlined images in figure order.\n');
fprintf(fid,'A_examples/Tiles_Clean_PNG8: the same crops without outlines, at native resolution.\n');
fprintf(fid,'Subject08 (ITA %.1f degrees) precedes subject19 (ITA %+.1f degrees).\n',R.ExampleITA(1),R.ExampleITA(2));
fprintf(fid,'For each: Photo Before, Photo 5min, SWIR Before, SWIR 5min.\n');
fprintf(fid,'White solid = scored wheal ROI; cyan dashed = scored background ROI.\n');
fprintf(fid,'Dark underlays improve visibility on bright and dark image regions.\n');
fprintf(fid,'The crop is identical across all four images of each participant.\n\n');
fprintf(fid,'PANELS B-D\nB_C_D_plots: separate compact plot assets in PNG/PDF/SVG/FIG.\n');
fprintf(fid,'B_DeltaE_vs_ITA, C_DeltaE_ROC, D_BD_ROC are the clean panel artwork.\n');
fprintf(fid,'B_legend, C_legend_current_AUC, D_legend_current_AUC are separate artwork.\n');
fprintf(fid,'Use the newly exported AUC values when assembling the legend.\n');
fprintf(fid,'In D: solid = encoded; dashed = unencoded. Encoded components are 850 nm minus the labeled band.\n');
fprintf(fid,'Panel B band is the locked pointwise HC3 confidence band for the fitted mean.\n');
fprintf(fid,'BCD_labeled_preview shows a suggested layout; add final arrows/labels in BioRender.\n\n');
fprintf(fid,'SOURCE RECORDS\nexport_manifest.json records the run and export settings.\n');
fprintf(fid,'source_data/locked_inputs holds byte-verified copies of consumed locked tables.\n');
fprintf(fid,'The A and B_C_D subfolders also contain exact cropped arrays/masks and plotted data.\n');
fprintf(fid,'consumed_sources_sha256.csv pins original image, mask, metadata and table files.\n');
end
