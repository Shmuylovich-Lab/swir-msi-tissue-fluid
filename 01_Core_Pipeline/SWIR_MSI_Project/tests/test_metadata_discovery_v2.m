function tests = test_metadata_discovery_v2
%TEST_METADATA_DISCOVERY_V2 Native regression fixtures for dataset discovery.
% Run after startup_swir(projectRoot). These tests build a miniature dataset;
% they do not read or modify the real saline-injection data. MATLAB execution
% is required: a successful syntax parse is not an execution-test result.
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
projectRoot = fileparts(fileparts(mfilename('fullpath')));
startup_swir(projectRoot);
testCase.TestData.RealProject = string(projectRoot);
end

function setup(testCase)
base = string(tempname);
projectRoot = fullfile(base,'project');
datasetRoot = fullfile(base,'Saline Dorsal Injections');
mkdir(fullfile(projectRoot,'metadata'));
mkdir(datasetRoot);
% swir.project only requires this marker. The scanner does not derive the
% selected acquisition set from a guessed copy of the study configuration.
swir.write_json(fullfile(projectRoot,'metadata','study_config.json'),struct());
swir.write_json(fullfile(projectRoot,'metadata','paths.json'), ...
    struct('dataset_root',datasetRoot,'annotation_root',"", ...
    'model_root',"",'auxiliary_root',""));
ids = ["05-17-08-10-21";"05-17-08-13-34";"05-17-08-14-31"; ...
    "05-17-08-15-32";"05-17-08-16-32";"05-17-08-17-31"; ...
    "05-17-08-18-32";"05-17-08-19-40";"05-17-08-20-32"; ...
    "05-17-08-21-30";"05-17-08-22-29";"05-17-08-23-33"];
% Deliberately create folders in a nonchronological order. Finder order or
% modification timestamps must never become acquisition indices.
for j = [6 11 2 9 1 8 4 12 3 10 5 7]
    acquisition = fullfile(datasetRoot,'subj_07',ids(j));
    msi = fullfile(acquisition,'cropped_set_preprocess');mkdir(msi);
    for wavelength = [540 650 850 1200 1300 1600]
        value = reshape(1:72,8,9)/100 + wavelength/10000;
        saveVar(fullfile(msi,sprintf('swirimg_%04d.mat',wavelength)),value);
    end
    photo = fullfile(acquisition,'iphone_registered');mkdir(photo);
    saveVar(fullfile(photo,'iphone_registered_crop.mat'), ...
        uint8(repmat(reshape([64 128 192],1,1,3),8,9,1)));
end
T = baseManifest(ids);
writetable(T,fullfile(projectRoot,'metadata','acquisitions.csv'));
testCase.TestData.Base = base;
testCase.TestData.Project = projectRoot;
testCase.TestData.Dataset = datasetRoot;
testCase.TestData.IDs = ids;
testCase.TestData.Original = T;
end

function teardown(testCase)
base = testCase.TestData.Base;
if isfolder(base),rmdir(base,'s');end
end

function testChronologicalSelectionExcludesUnrelatedFolders(testCase)
P = testCase.TestData.Project;D = testCase.TestData.Dataset;
mkdir(fullfile(D,'subj_07','backup-old'));
mkdir(fullfile(D,'subj_07','05-17-08-11-00-backup'));
mkdir(fullfile(D,'subj_07','00-backup-old'));
[A,Report] = scan_swir_dataset_v2(P,D,'Write',false,'InspectArrays',false, ...
    'Subjects',"subj_07");
verifyEqual(testCase,A.AcquisitionID(A.Timepoint=="pre"),testCase.TestData.IDs(1));
verifyEqual(testCase,A.AcquisitionID(A.Timepoint=="one_min"),testCase.TestData.IDs(2));
verifyEqual(testCase,A.AcquisitionID(A.Timepoint=="five_min"),testCase.TestData.IDs(6));
verifyEqual(testCase,A.DiscoveredAcquisitionIndex,[1;2;6]);
verifyTrue(testCase,all(A.Status=="paths_found"));
required = ["all_acquisitions.csv","selected_acquisitions.csv", ...
    "iphone_candidates.csv","color_corrected_inventory.csv","issues.csv", ...
    "scan_summary.json"];
verifyTrue(testCase,all(isfile(fullfile(string(Report.OutputFolder),required))));
end

function testKnownAnchorConflictDoesNotFillEarlyAcquisitions(testCase)
P = testCase.TestData.Project;D = testCase.TestData.Dataset;
T = testCase.TestData.Original;
T.AcquisitionID(T.Timepoint=="five_min") = testCase.TestData.IDs(7);
writetable(T,fullfile(P,'metadata','acquisitions.csv'));
A = scan_swir_dataset_v2(P,D,'Write',false,'InspectArrays',false);
verifyEqual(testCase,A.AcquisitionID(A.Timepoint=="pre"),"");
verifyEqual(testCase,A.AcquisitionID(A.Timepoint=="one_min"),"");
verifyEqual(testCase,A.AcquisitionID(A.Timepoint=="five_min"),testCase.TestData.IDs(7));
verifyTrue(testCase,all(A.Status=="acquisition_mapping_conflict"));
end

function testMissingBandIsNotAReadyAcquisition(testCase)
P = testCase.TestData.Project;D = testCase.TestData.Dataset;
delete(fullfile(D,'subj_07',testCase.TestData.IDs(1), ...
    'cropped_set_preprocess','swirimg_1300.mat'));
A = scan_swir_dataset_v2(P,D,'Write',false,'InspectArrays',false);
k = A.Timepoint=="pre";
verifyEqual(testCase,A.Status(k),"missing_msi");
verifyTrue(testCase,contains(lower(A.MSIStatus(k)+" "+A.ScanMessage(k)),"1300") || ...
    contains(lower(A.MSIStatus(k)),"missing"));
verifyTrue(testCase,all(A.Status(~k)=="paths_found"));
end

function testWriteFalsePreservesMetadataAndInputBytes(testCase)
P = testCase.TestData.Project;D = testCase.TestData.Dataset;
metadataFile = fullfile(P,'metadata','acquisitions.csv');
pathsFile = fullfile(P,'metadata','paths.json');
inputFile = fullfile(D,'subj_07',testCase.TestData.IDs(1), ...
    'cropped_set_preprocess','swirimg_0850.mat');
before = [swir.hash_file(metadataFile),swir.hash_file(pathsFile),swir.hash_file(inputFile)];
[A,Report] = scan_swir_dataset_v2(P,D,'Write',false,'InspectArrays',true);
verifyEqual(testCase,[swir.hash_file(metadataFile),swir.hash_file(pathsFile), ...
    swir.hash_file(inputFile)],before);
verifyEqual(testCase,A.AcquisitionID(A.Timepoint=="pre"),testCase.TestData.IDs(1));
verifyTrue(testCase,isfile(fullfile(Report.OutputFolder,'selected_acquisitions.csv')));
end

function testExistingNotesSurviveMetadataWrite(testCase)
P = testCase.TestData.Project;D = testCase.TestData.Dataset;
A = scan_swir_dataset_v2(P,D,'Write',true,'InspectArrays',false);
saved = swir.read_table(fullfile(P,'metadata','acquisitions.csv'));
verifyEqual(testCase,A.Notes,testCase.TestData.Original.Notes);
verifyEqual(testCase,saved.Notes,testCase.TestData.Original.Notes);
verifyEqual(testCase,saved.AcquisitionID,A.AcquisitionID);
end

function testSubjectCorrectedJPEGIsNeverAnAnalysisSubstitute(testCase)
P = testCase.TestData.Project;D = testCase.TestData.Dataset;
id = testCase.TestData.IDs(1);
delete(fullfile(D,'subj_07',id,'iphone_registered','iphone_registered_crop.mat'));
corrected = fullfile(D,'subj_07','iphone_color_corrected');mkdir(corrected);
% Even an exact timestamp basename and matching pixel dimensions cannot
% establish that a subject-level JPEG is the registered analysis derivative.
imwrite(uint8(ones(8,9,3)*128),fullfile(corrected,id+'.jpg'));
A = scan_swir_dataset_v2(P,D,'Write',false,'InspectArrays',false);
k = A.Timepoint=="pre";
verifyEqual(testCase,A.Status(k),"missing_iphone");
verifyFalse(testCase,endsWith(lower(A.IPhoneFile(k)),[".jpg",".jpeg"]));
verifyFalse(testCase,contains(lower(A.IPhoneFile(k)),"iphone_color_corrected"));
end

function testExplicitRegisteredPhotoIsPreserved(testCase)
P = testCase.TestData.Project;D = testCase.TestData.Dataset;
id = testCase.TestData.IDs(1);
folder = fullfile(D,'subj_07',id,'iphone_registered');
chosen = fullfile(folder,'accepted_custom_rgb.mat');
saveVar(chosen,uint8(ones(8,9,3)*150));
alternative = fullfile(D,'subj_07',id,'iphone_registered_color_corrected');mkdir(alternative);
saveVar(fullfile(alternative,'iphone_registered_crop.mat'),uint8(ones(8,9,3)*175));
T = testCase.TestData.Original;
T.IPhoneFile(T.Timepoint=="pre") = chosen;
T.IPhoneVariable(T.Timepoint=="pre") = "var";
writetable(T,fullfile(P,'metadata','acquisitions.csv'));
A = scan_swir_dataset_v2(P,D,'Write',false,'InspectArrays',false);
k = A.Timepoint=="pre";
verifyEqual(testCase,swir.resolve_path(P,A.IPhoneFile(k)),string(chosen));
verifyEqual(testCase,A.IPhoneVariable(k),"var");
end

function testArrayInspectionDetectsPhotoGridMismatch(testCase)
P = testCase.TestData.Project;D = testCase.TestData.Dataset;
saveVar(fullfile(D,'subj_07',testCase.TestData.IDs(1), ...
    'iphone_registered','iphone_registered_crop.mat'),uint8(ones(7,9,3)*128));
A = scan_swir_dataset_v2(P,D,'Write',false,'InspectArrays',true);
k = A.Timepoint=="pre";
verifyNotEqual(testCase,A.Status(k),"ready");
diagnostic = lower(A.ArrayStatus(k)+" "+A.ScanMessage(k));
verifyTrue(testCase,contains(diagnostic,"mismatch") || contains(diagnostic,"does not match"));
verifyTrue(testCase,all(A.Status(~k)=="ready"));
end

function testRGBVariableDiscoveryIgnoresScalarMATMetadata(testCase)
P = testCase.TestData.Project;D = testCase.TestData.Dataset;
file = fullfile(D,'subj_07',testCase.TestData.IDs(1), ...
    'iphone_registered','iphone_registered_crop.mat');
S = struct('rgb',uint8(ones(8,9,3)*128),'frameIndex',1,'operator','fixture');
save(file,'-struct','S','-v7');
A = scan_swir_dataset_v2(P,D,'Write',false,'InspectArrays',true);
k = A.Timepoint=="pre";
verifyTrue(testCase,all(A.Status=="ready"));
verifyEqual(testCase,A.IPhoneVariable(k),"rgb");
end

function testDocumentedWorkflowDoesNotInventIndividualSourceProof(testCase)
P = testCase.TestData.Project;D = testCase.TestData.Dataset;
mkdir(fullfile(P,'reference'));
evidence = fullfile(P,'reference','processing_note.txt');
fid = fopen(evidence,'w');assert(fid>=0);fwrite(fid,'Fixture workflow record.','char');fclose(fid);
swir.write_json(fullfile(P,'metadata','iphone_workflow.json'), ...
    struct('Status',"documented_corrected_workflow", ...
    'EvidenceFile',"reference/processing_note.txt"));
corrected = fullfile(D,'subj_07','iphone_color_corrected');mkdir(corrected);
for j=1:numel(testCase.TestData.IDs)
    imwrite(uint8(ones(8,9,3)*128), ...
        fullfile(corrected,sprintf('IMG_%04d_corrected.jpg',j)));
end
[A,Report] = scan_swir_dataset_v2(P,D,'Write',false,'InspectArrays',false);
verifyTrue(testCase,all(A.IPhoneColorCorrectionStatus=="documented_corrected_workflow"));
verifyEqual(testCase,Report.DocumentedCorrectedWorkflow,3);
verifyEqual(testCase,Report.CorrectedSourceConfirmed,0);
verifyTrue(testCase,all(strlength(A.IPhoneCorrectedSourceFile)==0));
verifyTrue(testCase,all(strlength(A.IPhoneSourceCandidateFile)>0));
verifyTrue(testCase,all(A.IPhoneSourceMatchMethod=="ordinal_candidate_only"));
end

function testCanonicalRegisteredCropWinsOverGenericExports(testCase)
P = testCase.TestData.Project;D = testCase.TestData.Dataset;
folder = fullfile(D,'subj_07',testCase.TestData.IDs(1),'iphone_registered');
saveVar(fullfile(folder,'iphone_registered_crop_export.mat'),uint8(ones(8,9,3)*75));
A = scan_swir_dataset_v2(P,D,'Write',false,'InspectArrays',false);
k = A.Timepoint=="pre";
verifyEqual(testCase,A.Status(k),"paths_found");
verifyEqual(testCase,A.IPhoneStatus(k),"documented_analysis_filename");
verifyEqual(testCase,swir.resolve_path(P,A.IPhoneFile(k)), ...
    string(fullfile(folder,'iphone_registered_crop.mat')));
end

function testMultipleSubjectsAppendAllReportKindsWithStableSchemas(testCase)
P = testCase.TestData.Project;D = testCase.TestData.Dataset;
ids = testCase.TestData.IDs;
[ok,message] = copyfile(fullfile(D,'subj_07'),fullfile(D,'subj_08'));
assert(ok,'Cannot create the second fixture subject: %s',message);
second = testCase.TestData.Original;
second.Subject(:) = "subj_08";
for name = ["AcquisitionFolder","MSIFolder","IPhoneFile"]
    second.(name) = replace(second.(name),"subj_07","subj_08");
end
writetable([testCase.TestData.Original;second],fullfile(P,'metadata','acquisitions.csv'));
for subject = ["subj_07","subj_08"]
    corrected = fullfile(D,subject,'iphone_color_corrected');mkdir(corrected);
    for j = 1:2
        imwrite(uint8(ones(8,9,3)*(100+j)), ...
            fullfile(corrected,sprintf('IMG_%04d_corrected.jpg',j)));
    end
end
% Different selected acquisitions produce multiple issue records as well as
% populated acquisition, registered-RGB and corrected-photo inventories.
delete(fullfile(D,'subj_07',ids(1),'cropped_set_preprocess','swirimg_1300.mat'));
delete(fullfile(D,'subj_08',ids(2),'iphone_registered','iphone_registered_crop.mat'));
[A,Report] = scan_swir_dataset_v2(P,D,'Write',false,'InspectArrays',false);
schemas = reportSchemas();
acquisitions = readReport(testCase,Report,'all_acquisitions.csv',schemas.Acquisitions);
rgb = readReport(testCase,Report,'iphone_candidates.csv',schemas.RGB);
photos = readReport(testCase,Report,'color_corrected_inventory.csv',schemas.Photos);
issues = readReport(testCase,Report,'issues.csv',schemas.Issues);
verifyEqual(testCase,height(acquisitions),24);
verifyEqual(testCase,height(rgb),23);
verifyEqual(testCase,height(photos),4);
for subject = ["subj_07","subj_08"]
    verifyEqual(testCase,nnz(acquisitions.Subject==subject),12);
    verifyEqual(testCase,photos.OrdinalCandidate(photos.Subject==subject),[1;2]);
end
verifyEqual(testCase,Report.DiscoveredAcquisitions,height(acquisitions));
verifyEqual(testCase,Report.Issues,height(issues));
verifyGreaterThan(testCase,height(issues),1);
verifyTrue(testCase,any(issues.Subject=="subj_07" & issues.Status=="missing_msi"));
verifyTrue(testCase,any(issues.Subject=="subj_08" & issues.Status=="missing_iphone"));
verifyEqual(testCase,A.Status(A.Subject=="subj_07" & A.Timepoint=="pre"),"missing_msi");
verifyEqual(testCase,A.Status(A.Subject=="subj_08" & A.Timepoint=="one_min"),"missing_iphone");
end

function testEmptyReportsRetainHeadersWithoutInventingRows(testCase)
P = testCase.TestData.Project;D = testCase.TestData.Dataset;
mkdir(fullfile(P,'reference'));
evidence = fullfile(P,'reference','processing_note.txt');
fid = fopen(evidence,'w');assert(fid>=0);
fwrite(fid,'Fixture workflow record.','char');fclose(fid);
swir.write_json(fullfile(P,'metadata','iphone_workflow.json'), ...
    struct('Status',"documented_corrected_workflow", ...
    'EvidenceFile',"reference/processing_note.txt"));
schemas = reportSchemas();
% Every selected canonical image is valid and has workflow documentation:
% there are no issues and no full-resolution corrected-photo candidates.
[A,Report] = scan_swir_dataset_v2(P,D,'Write',false,'InspectArrays',false);
verifyTrue(testCase,all(A.Status=="paths_found"));
photos = readReport(testCase,Report,'color_corrected_inventory.csv',schemas.Photos);
issues = readReport(testCase,Report,'issues.csv',schemas.Issues);
verifyEqual(testCase,height(photos),0);
verifyEqual(testCase,height(issues),0);
verifyEqual(testCase,Report.Issues,0);
% An existing subject folder with no timestamp acquisitions must still
% produce all inventory headers. Its missing acquisitions become issues.
for id = testCase.TestData.IDs'
    rmdir(fullfile(D,'subj_07',id),'s');
end
[~,Report] = scan_swir_dataset_v2(P,D,'Write',false,'InspectArrays',false);
acquisitions = readReport(testCase,Report,'all_acquisitions.csv',schemas.Acquisitions);
rgb = readReport(testCase,Report,'iphone_candidates.csv',schemas.RGB);
photos = readReport(testCase,Report,'color_corrected_inventory.csv',schemas.Photos);
issues = readReport(testCase,Report,'issues.csv',schemas.Issues);
verifyEqual(testCase,height(acquisitions),0);
verifyEqual(testCase,height(rgb),0);
verifyEqual(testCase,height(photos),0);
verifyEqual(testCase,Report.DiscoveredAcquisitions,0);
verifyEqual(testCase,nnz(issues.Status=="acquisition_mapping_conflict"),3);
end

function schemas = reportSchemas()
schemas.Acquisitions = ["Subject","AcquisitionID","DiscoveredAcquisitionIndex", ...
    "AcquisitionFolder","MSIFolder","MSIBandsFound","MissingBands", ...
    "RegisteredRGBCandidates","ColorCorrectedPhotoCandidates"];
schemas.RGB = ["Subject","AcquisitionID","DiscoveredAcquisitionIndex", ...
    "File","NameSuggestsColorCorrection","Role","ProvenanceStatus"];
schemas.Photos = ["Subject","OrdinalCandidate","File","SourceFolder", ...
    "CorrespondenceStatus","Note"];
schemas.Issues = ["Subject","Timepoint","Status","Message"];
end

function T = readReport(testCase,report,name,expectedNames)
file = fullfile(report.OutputFolder,name);
assertTrue(testCase,isfile(file));
T = swir.read_table(file);
assertEqual(testCase,string(T.Properties.VariableNames),expectedNames);
end

function T = baseManifest(ids)
Subject = repmat("subj_07",3,1);
Timepoint = ["pre";"one_min";"five_min"];
AcquisitionIndex = [1;2;6];
AcquisitionID = ["";"";ids(6)];
AcquisitionFolder = strings(3,1);MSIFolder = strings(3,1);IPhoneFile = strings(3,1);
base = "${dataset_root}/subj_07/"+ids(6);
AcquisitionFolder(3) = base;MSIFolder(3) = base+"/cropped_set_preprocess";
IPhoneFile(3) = base+"/iphone_registered/iphone_registered_crop.mat";
BandVariable = repmat("var",3,1);IPhoneVariable = strings(3,1);
SupportFile = strings(3,1);SupportVariable = strings(3,1);
AnalysisGridID = strings(3,1);CrossTimeAligned = repmat("false",3,1);
Status = ["awaiting_local_index";"awaiting_local_index";"path_from_v3_audit"];
Notes = ["Preserve the original pre-injection note."; ...
    "Preserve the one-minute note, including this comma."; ...
    "Frozen five-minute identity from the prior audit."];
T = table(Subject,Timepoint,AcquisitionIndex,AcquisitionID,AcquisitionFolder, ...
    MSIFolder,IPhoneFile,BandVariable,IPhoneVariable,SupportFile,SupportVariable, ...
    AnalysisGridID,CrossTimeAligned,Status,Notes);
end

function saveVar(path,value)
S = struct('var',value);
save(path,'-struct','S','-v7');
end
