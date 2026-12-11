function tests=test_measurement_paths_v25
%TEST_MEASUREMENT_PATHS_V25 Exercise the actual stage-03 acquisition load path.
% The production entry point calls validateImage with CHAR 'pre'/'five_min'.
% This miniature, isolated four-reader run detects failure in that real path,
% instead of merely repeating a filename-concatenation expression in a test.
% No study input, accepted annotation, or existing run is modified.
tests=functiontests(localfunctions);
end
function setupOnce(testCase)
root=fileparts(fileparts(mfilename('fullpath')));
testCase.TestData.SourceRoot=startup_swir(root);
end
function testStage03LoadsBothCharTimepointsAndKeepsNumericArtifacts(testCase)
testCase.assumeFalse(isempty(which('rgb2lab')), ...
    'This stage-03 regression requires MATLAB Image Processing Toolbox.');
source=testCase.TestData.SourceRoot;priorPath=path;root=string(tempname);mkdir(root);
clean=onCleanup(@()cleanup(root,priorPath)); %#ok<NASGU>
% Copy production implementations into a disposable project, so its strict
% code/metadata manifests and vendor-path checks remain active during testing.
mkdir(fullfile(root,'metadata'));mkdir(fullfile(root,'code'));
mkdir(fullfile(root,'guis'));mkdir(fullfile(root,'tables','locked'));
copyfile(fullfile(source,'startup_swir.m'),fullfile(root,'startup_swir.m'));
copyfile(fullfile(source,'run_03_measure.m'),fullfile(root,'run_03_measure.m'));
copyfile(fullfile(source,'metadata','study_config.json'),fullfile(root,'metadata','study_config.json'));
for folder=["+swir","vendor","figures"]
    copyfile(fullfile(source,'code',folder),fullfile(root,'code',folder));
end
startup_swir(root);
Run=swir.new_run(root,"subj_07",["pre";"five_min"]);
[imageIndex,post]=writeImages(Run);
roiIndex=writeROIs(Run,post);
writetable(imageIndex,fullfile(Run.ProcessedRoot,'images_index.csv'));
writetable(roiIndex,fullfile(Run.ProcessedRoot,'rois_index.csv'));
Run.Stages.Processing="complete";Run.Stages.ROIs="complete";swir.save_run(Run);

% This is the real entry point. Before the fix, its nested validateImage
% catches MATLAB:sizeDimensionsMustMatch and clears both loaded acquisitions.
Run=run_03_measure(root,Run.ID);
N=swir.read_table(fullfile(Run.WorkingRoot,'nominal_measurements.csv'));
B=swir.read_table(fullfile(Run.WorkingRoot,'prepost_measurements.csv'));
testCase.verifyEqual(height(N),4*9);
testCase.verifyEqual(height(B),4*9*2);
testCase.verifyTrue(all(N.Status=="measured"),strjoin(unique(N.Message)," | "));
testCase.verifyTrue(all(B.Status=="measured"),strjoin(unique(B.Message)," | "));
testCase.verifyTrue(all(isfinite(N.DeltaE_CIE76)&isfinite(N.BhattacharyyaRGB)));
testCase.verifyTrue(all(isfinite(B.DeltaE_CIE76)&isfinite(B.BhattacharyyaRGB)));
for timepoint=["pre","five_min"]
    rows=B(B.Timepoint==timepoint,:);testCase.verifyEqual(height(rows),4*9);
    testCase.verifyTrue(all(rows.AcquisitionID=="fixture_"+timepoint));
    testCase.verifyTrue(all(strlength(rows.ImageFingerprint)==64));
end
for j=1:height(imageIndex)
    testCase.verifyEqual(string(swir.hash_file(imageIndex.ResultFile(j))),imageIndex.ResultSHA256(j), ...
        'Measurement must not rewrite the processed numeric acquisition.');
end
for j=1:height(roiIndex)
    testCase.verifyEqual(string(swir.hash_file(roiIndex.ResultFile(j))),roiIndex.ResultSHA256(j), ...
        'Measurement must not rewrite the imported reader masks.');
end
% One nominal policy per reader is intentional. A functioning measurement
% path must not mislabel this fixture as a complete sensitivity/cohort run.
testCase.verifyEqual(Run.Scope,"pilot");
testCase.verifyEqual(Run.Stages.Measurements,"incomplete");
swir.analysis_validate_measurements(Run);
end
function [Index,post]=writeImages(Run)
names=swir.measure_conditions();[row,col]=ndgrid(linspace(0,1,10),linspace(0,1,12));
base=cat(3,.15+.35*row+.05*cos(4*col), ...
    .25+.25*col+.04*sin(5*row),.20+.20*row.*col+.06*cos(3*row+4*col));
records={};post=[];
for timepoint=["pre","five_min"]
    rgb=base;
    if timepoint=="five_min",rgb(3:5,3:5,:)=rgb(3:5,3:5,:)+.08;end
    images=repmat(struct('Name',"",'RGB',[],'InputStack',"fixture", ...
        'HasStretch',false,'Fingerprint',""),1,numel(names));
    for j=1:numel(names)
        images(j).Name=names(j);images(j).RGB=rgb;
        images(j).Fingerprint=swir.hash_array(rgb);
    end
    P=struct('Subject',"subj_07",'AcquisitionID',"fixture_"+timepoint, ...
        'Timepoint',timepoint,'AcquisitionIndex',1,'RunID',Run.ID, ...
        'SourceHash',swir.hash_text("synthetic_fixture_"+timepoint), ...
        'Support',true(10,12),'AnalysisGridID',"fixture_shared_grid", ...
        'CrossTimeAligned',true,'Images',images);
    if timepoint=="five_min",P.AcquisitionIndex=6;post=P;end
    folder=fullfile(Run.ProcessedRoot,'images',P.Subject);if ~isfolder(folder),mkdir(folder);end
    file=fullfile(folder,timepoint+".mat");save(file,'P','-v7.3');
    records{end+1}=table(P.Subject,P.AcquisitionID,P.Timepoint,P.AcquisitionIndex, ...
        string(file),P.SourceHash,string(swir.hash_file(file)),"complete", ...
        'VariableNames',{'Subject','AcquisitionID','Timepoint','AcquisitionIndex', ...
        'ResultFile','SourceHash','ResultSHA256','Status'}); %#ok<AGROW>
end
Index=vertcat(records{:});
end
function Index=writeROIs(Run,post)
L=false(10,12);L(3:5,3:5)=true;B=false(10,12);B(7:9,8:10)=true;records={};
for reader=string(Run.Config.Readers(:))'
    Q=struct('Subject',post.Subject,'ReaderID',reader,'SourceKind',"human", ...
        'SourceHash',swir.hash_text("synthetic_roi_"+reader),'SourceDescription',"synthetic regression fixture", ...
        'SnapshotID',"fixture_snapshot_"+reader,'RevisionID',"fixture_revision_"+reader, ...
        'NominalVariantID',Run.Config.NominalVariantID,'ImageSize',[10 12], ...
        'CurrentRunID',Run.ID,'CurrentImageSourceHash',post.SourceHash, ...
        'AnalysisGridID',post.AnalysisGridID, ...
        'Variants',struct('ID',Run.Config.NominalVariantID,'LesionMask',L,'BackgroundMask',B));
    Q=swir.roi_validate(Q,post,[]);
    folder=fullfile(Run.ProcessedRoot,'rois',reader);mkdir(folder);
    file=fullfile(folder,post.Subject+".mat");save(file,'Q','-v7.3');
    records{end+1}=table(Q.Subject,Q.ReaderID,Q.SourceKind,string(file),"completed", ...
        string(swir.hash_file(file)),'VariableNames', ...
        {'Subject','ReaderID','SourceKind','ResultFile','Status','ResultSHA256'}); %#ok<AGROW>
end
Index=vertcat(records{:});
end
function cleanup(root,priorPath)
path(priorPath);rehash;
if isfolder(root),rmdir(root,'s');end
end
