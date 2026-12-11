function tests = test_preflight_progress_v23
%TEST_PREFLIGHT_PROGRESS_V23 Keep partial diagnostics distinct from validation.
% These fixtures use small temporary inputs only. They exercise annotation-
% only reporting, actual image-grid checks, and separate completed run logs.
tests=functiontests(localfunctions);
end

function testAnnotationOnlyDoesNotReadImagesOrClaimReadiness(testCase)
[project,cleanup]=makeFixture(); %#ok<ASGLU>
A=fixtureManifest(project);
% One acquisition has an unconfigured root; another has corrupt MAT files.
% Neither source should be resolved or opened by an annotation-only run.
A.MSIFolder(1)="${unconfigured_dataset}/pre";
A.IPhoneFile(1)="${unconfigured_dataset}/pre/iphone.mat";
bad=fullfile(project,'bad_arrays');mkdir(bad);
for name=["swirimg_0540.mat","swirimg_0650.mat","swirimg_0850.mat", ...
        "swirimg_1200.mat","swirimg_1300.mat","swirimg_1600.mat","iphone.mat"]
    writeText(fullfile(bad,name),'This is not a MAT-file.');
end
A.MSIFolder(2)=bad;A.IPhoneFile(2)=fullfile(bad,'iphone.mat');
A.Status=repmat("ready",2,1);A.ArrayStatus=repmat("grid_checked",2,1);
% Evidence for an unrequested subject must not inflate the requested count.
A(3,:)=A(1,:);A.Subject(3)="subj_08";
writetable(A,fullfile(project,'metadata','acquisitions.csv'));
writeAnnotationFixture(project);

Report=run_00_preflight(project,'Subjects',"subj_07", ...
    'Timepoints',["pre","five_min"],'CheckImages',false);
verifyFalse(testCase,Report.ImageChecksPerformed);
verifyFalse(testCase,Report.ProcessReady);
verifyEqual(testCase,Report.ReadyAcquisitions,0);
verifyEqual(testCase,Report.PriorGridCheckedAcquisitions,2);
verifyTrue(testCase,Report.Completed);
images=swir.read_table(fullfile(Report.OutputFolder,'images.csv'));
verifyEqual(testCase,height(images),2);
verifyTrue(testCase,all(images.Status=="not_rechecked"));
verifyTrue(testCase,all(isnan(images.Height)));
verifyTrue(testCase,all(isnan(images.Width)));
verifyEqual(testCase,string(images.Properties.VariableNames), ...
    ["Subject","Timepoint","Status","Height","Width","Message"]);
annotations=swir.read_table(fullfile(Report.OutputFolder,'annotations.csv'));
verifyEqual(testCase,string(annotations.Properties.VariableNames), ...
    ["Subject","ReaderID","Field","Path","Exists","Message"]);
verifyEqual(testCase,height(annotations),2);
verifyEqual(testCase,annotations.ReaderID,["reader01";"reader02"]);
exists=ismember(lower(string(annotations.Exists)),["1","true"]);
verifyEqual(testCase,exists,[true;false]);

% Older manifests have no prior-scan columns. That is missing evidence,
% rather than an error or an implicit positive image-validation result.
A(:,["Status","ArrayStatus"])=[];
writetable(A,fullfile(project,'metadata','acquisitions.csv'));
Legacy=run_00_preflight(project,'Subjects',"subj_07", ...
    'Timepoints',["pre","five_min"],'CheckImages',false);
verifyEqual(testCase,Legacy.PriorGridCheckedAcquisitions,0);
verifyFalse(testCase,Legacy.ProcessReady);
verifyTrue(testCase,Legacy.Completed);
end

function testFreshChecksReadDimensionsAndRejectPhotoMismatch(testCase)
[project,cleanup]=makeFixture(); %#ok<ASGLU>
A=fixtureManifest(project);
writeAcquisition(A.MSIFolder(1),A.IPhoneFile(1),[4 5],[4 5]);
writeAcquisition(A.MSIFolder(2),A.IPhoneFile(2),[4 5],[4 6]);
writetable(A,fullfile(project,'metadata','acquisitions.csv'));

Report=run_00_preflight(project,'Subjects',"subj_07", ...
    'Timepoints',["pre","five_min"]);
verifyTrue(testCase,Report.ImageChecksPerformed);
verifyFalse(testCase,Report.ProcessReady);
verifyEqual(testCase,Report.ReadyAcquisitions,1);
verifyTrue(testCase,Report.Completed);
images=swir.read_table(fullfile(Report.OutputFolder,'images.csv'));
pre=images(images.Timepoint=="pre",:);
post=images(images.Timepoint=="five_min",:);
verifyEqual(testCase,pre.Status,"ready");
verifyEqual(testCase,[pre.Height pre.Width],[4 5]);
verifyEqual(testCase,post.Status,"failed");
verifyTrue(testCase,contains(post.Message,"swir:GridMismatch"));
end

function testDefaultChecksProduceSeparateCompletedLogs(testCase)
[project,cleanup]=makeFixture(); %#ok<ASGLU>
A=fixtureManifest(project);A=A(1,:);
writeAcquisition(A.MSIFolder,A.IPhoneFile,[3 7],[3 7]);
writetable(A,fullfile(project,'metadata','acquisitions.csv'));

% Calls made close together must not overwrite a prior diagnostic report.
First=run_00_preflight(project,'Subjects',"subj_07",'Timepoints',"pre");
Second=run_00_preflight(project,'Subjects',"subj_07",'Timepoints',"pre");
verifyNotEqual(testCase,string(First.OutputFolder),string(Second.OutputFolder));
for Report=[First Second]
    verifyTrue(testCase,Report.ImageChecksPerformed);
    verifyTrue(testCase,Report.ProcessReady);
    verifyEqual(testCase,Report.ReadyAcquisitions,1);
    verifyTrue(testCase,Report.Completed);
    verifyTrue(testCase,isfield(Report,'ProgressFile'));
    progress=fullfile(Report.OutputFolder,'progress.log');
    verifyTrue(testCase,isfile(progress));
    verifyGreaterThan(testCase,strlength(string(fileread(progress))),0);
    final=swir.read_json(fullfile(Report.OutputFolder,'preflight.json'));
    verifyTrue(testCase,final.Completed);
    verifyTrue(testCase,final.ProcessReady);
    images=swir.read_table(fullfile(Report.OutputFolder,'images.csv'));
    verifyEqual(testCase,[images.Height images.Width],[3 7]);
end
end

function [project,cleanup]=makeFixture()
realProject=string(fileparts(fileparts(mfilename('fullpath'))));
startup_swir(realProject);originalPath=path;
project=string(tempname);mkdir(project);
cleanup=onCleanup(@()removeFixture(project,originalPath));
for folder=["metadata","logs","code","code/vendor","code/figures","guis"]
    mkdir(fullfile(project,folder));
end
copyfile(fullfile(realProject,'metadata','study_config.json'), ...
    fullfile(project,'metadata','study_config.json'));
swir.write_json(fullfile(project,'metadata','paths.json'), ...
    struct('dataset_root',"",'annotation_root',project, ...
    'model_root',"",'auxiliary_root',""));
end

function A=fixtureManifest(project)
Subject=repmat("subj_07",2,1);Timepoint=["pre";"five_min"];
MSIFolder=[fullfile(project,'pre_bands');fullfile(project,'post_bands')];
IPhoneFile=[fullfile(project,'pre_photo.mat');fullfile(project,'post_photo.mat')];
BandVariable=repmat("band",2,1);IPhoneVariable=repmat("iphoneCropped",2,1);
SupportFile=strings(2,1);SupportVariable=strings(2,1);
A=table(Subject,Timepoint,MSIFolder,IPhoneFile,BandVariable,IPhoneVariable, ...
    SupportFile,SupportVariable);
end

function writeAcquisition(folder,photoPath,msiSize,photoSize)
mkdir(folder);band=ones(msiSize,'single'); %#ok<NASGU>
for wave=[540 650 850 1200 1300 1600]
    save(fullfile(folder,sprintf('swirimg_%04d.mat',wave)),'band');
end
iphoneCropped=zeros([photoSize 3],'single'); %#ok<NASGU>
save(photoPath,'iphoneCropped');
end

function writeAnnotationFixture(project)
Subject=repmat("subj_07",2,1);ReaderID=["reader01";"reader02"];
Path=["${annotation_root}/present_roi.mat";"${annotation_root}/absent_roi.mat"];
% Preflight checks existence only; the ROI import stage validates contents.
writeText(fullfile(project,'present_roi.mat'),'Annotation existence fixture.');
writetable(table(Subject,ReaderID,Path), ...
    fullfile(project,'metadata','roi_sources.csv'));
end

function writeText(file,value)
fid=fopen(file,'w');assert(fid~=-1,'swir:Fixture','Cannot create fixture.');
closeFile=onCleanup(@()fclose(fid)); %#ok<NASGU>
fprintf(fid,'%s',value);
end

function removeFixture(project,originalPath)
path(originalPath);
if isfolder(project),rmdir(project,'s');end
end
