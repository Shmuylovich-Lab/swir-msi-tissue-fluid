function tests = test_runtime_record_construction_v22
%TEST_RUNTIME_RECORD_CONSTRUCTION_V22 Missing-input reporting must still work.
% A small preflight exercises first and subsequent image/annotation records.
% No real dataset input is read, written, or inferred by this fixture.
tests=functiontests(localfunctions);
end

function testPreflightReportsMultipleMissingImagesAndAnnotations(testCase)
realProject=string(fileparts(fileparts(mfilename('fullpath'))));
startup_swir(realProject);
originalPath=path;
restorePath=onCleanup(@()path(originalPath)); %#ok<NASGU>
project=string(tempname);mkdir(project);
removeFixture=onCleanup(@()rmdir(project,'s')); %#ok<NASGU>
for folder=["metadata","logs","code","code/vendor","code/figures","guis"]
    mkdir(fullfile(project,folder));
end
copyfile(fullfile(realProject,'metadata','study_config.json'), ...
    fullfile(project,'metadata','study_config.json'));
swir.write_json(fullfile(project,'metadata','paths.json'), ...
    struct('dataset_root',project,'annotation_root',project, ...
    'model_root',"",'auxiliary_root',""));
Subject=repmat("subj_07",2,1);Timepoint=["pre";"five_min"];
MSIFolder=[fullfile(project,'absent_pre');fullfile(project,'absent_post')];
IPhoneFile=[fullfile(project,'absent_pre_photo.mat');fullfile(project,'absent_post_photo.mat')];
BandVariable=repmat("var",2,1);IPhoneVariable=BandVariable;
SupportFile=strings(2,1);SupportVariable=strings(2,1);
A=table(Subject,Timepoint,MSIFolder,IPhoneFile,BandVariable,IPhoneVariable, ...
    SupportFile,SupportVariable);
writetable(A,fullfile(project,'metadata','acquisitions.csv'));
ReaderID=["reader01";"reader02"];
Path=[fullfile(project,'absent_reader01.mat');fullfile(project,'absent_reader02.mat')];
R=table(Subject,ReaderID,Path);
writetable(R,fullfile(project,'metadata','roi_sources.csv'));
Report=run_00_preflight(project,'Subjects',"subj_07", ...
    'Timepoints',["pre","five_min"]);
verifyFalse(testCase,Report.ProcessReady);
verifyEqual(testCase,Report.ExpectedAcquisitions,2);
verifyEqual(testCase,Report.ReadyAcquisitions,0);
images=swir.read_table(fullfile(Report.OutputFolder,'images.csv'));
verifyEqual(testCase,height(images),2);
verifyEqual(testCase,images.Timepoint,["pre";"five_min"]);
verifyTrue(testCase,all(images.Status=="failed"));
verifyTrue(testCase,all(contains(images.Message,"swir:MissingInput")));
annotations=swir.read_table(fullfile(Report.OutputFolder,'annotations.csv'));
verifyEqual(testCase,height(annotations),2);
verifyEqual(testCase,annotations.ReaderID,ReaderID);
verifyTrue(testCase,all(ismember(lower(string(annotations.Exists)),["0","false"])));
verifyEqual(testCase,string(annotations.Properties.VariableNames), ...
    ["Subject","ReaderID","Field","Path","Exists","Message"]);
end
