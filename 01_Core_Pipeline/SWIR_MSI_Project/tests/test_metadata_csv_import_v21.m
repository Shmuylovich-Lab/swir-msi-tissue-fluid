function tests = test_metadata_csv_import_v21
%TEST_METADATA_CSV_IMPORT_V21 Native fixtures for controlled metadata CSVs.
% Run with runtests after startup_swir(projectRoot). The tests create local
% temporary files only. They verify names, rows and values, independently of
% how a particular MATLAB version guesses import options. A successful
% static syntax check does not mean that these native tests have run.
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
projectRoot = fileparts(fileparts(mfilename('fullpath')));
startup_swir(projectRoot);
testCase.TestData.Project = string(projectRoot);
end

function setup(testCase)
folder = string(tempname);mkdir(folder);
testCase.TestData.Folder = folder;
end

function teardown(testCase)
folder = testCase.TestData.Folder;
if isfolder(folder),rmdir(folder,'s');end
end

function testAcquisitionHeaderAndFirstSparseRowsArePreserved(testCase)
% This is the supplied acquisition schema and its characteristic pattern:
% two mostly blank rows followed by a populated frozen five-minute row.
lines = acquisitionLines();
file = writeFixture(testCase,'acquisitions.csv',lines,false);
T = swir.read_table(file);
expectedNames = ["Subject","Timepoint","AcquisitionIndex","AcquisitionID", ...
    "AcquisitionFolder","MSIFolder","IPhoneFile","BandVariable", ...
    "IPhoneVariable","SupportFile","SupportVariable","AnalysisGridID", ...
    "CrossTimeAligned","Status","Notes"];
verifyEqual(testCase,string(T.Properties.VariableNames),expectedNames);
verifyEqual(testCase,height(T),3);
verifyEqual(testCase,T.Subject,repmat("subj_07",3,1));
verifyEqual(testCase,T.Timepoint,["pre";"one_min";"five_min"]);
verifyEqual(testCase,T.AcquisitionIndex,[1;2;6]);
verifyEqual(testCase,T.AcquisitionID,["";"";"05-17-08-17-31"]);
verifyEqual(testCase,T.IPhoneFile(3), ...
    "${dataset_root}/subj_07/05-17-08-17-31/iphone_registered/iphone_registered_crop.mat");
verifyEqual(testCase,T.Notes(1),"Ordinal 1=pre, 2=one minute, 6=five minutes.");
end

function testUTF8BOMDoesNotBecomePartOfSubjectHeader(testCase)
file = writeFixture(testCase,'with_bom.csv',acquisitionLines(),true);
T = swir.read_table(file);
verifyEqual(testCase,string(T.Properties.VariableNames{1}),"Subject");
verifyEqual(testCase,T.Subject,repmat("subj_07",3,1));
verifyEqual(testCase,T.AcquisitionIndex,[1;2;6]);
end

function testEntirelyBlankIdentifierColumnsRemainEmptyStrings(testCase)
lines = {
    'Subject,Timepoint,AcquisitionIndex,AcquisitionID,IPhoneFile,SupportFile,AnalysisGridID,Notes';
    'subj_07,pre,1,,,,,';
    'subj_07,one_min,2,,,,,'};
file = writeFixture(testCase,'empty_columns.csv',lines,false);
T = swir.read_table(file);
verifyEqual(testCase,width(T),8);
verifyEqual(testCase,height(T),2);
for name = ["AcquisitionID","IPhoneFile","SupportFile","AnalysisGridID","Notes"]
    verifyTrue(testCase,isstring(T.(name)),name+" must remain a text column.");
    verifyEqual(testCase,T.(name),strings(2,1));
end
verifyEqual(testCase,T.AcquisitionIndex,[1;2]);
end

function testAllTextRowsDoNotReplaceTheHeader(testCase)
lines = {
    'Subject,ReaderID,Timepoint,Notes';
    'subj_07,reader1,pre,First observation';
    'subj_07,reader2,five_min,Second observation'};
file = writeFixture(testCase,'all_text.csv',lines,false);
T = swir.read_table(file);
verifyEqual(testCase,string(T.Properties.VariableNames), ...
    ["Subject","ReaderID","Timepoint","Notes"]);
verifyEqual(testCase,height(T),2);
verifyEqual(testCase,T.ReaderID,["reader1";"reader2"]);
verifyEqual(testCase,T.Notes,["First observation";"Second observation"]);
end

function testNumericLookingIdentifiersKeepLeadingZeroes(testCase)
lines = {
    'Subject,ReaderID,AcquisitionID,IPhoneSHA256,File,AcquisitionIndex,ITA';
    '07,001,00042,00012345678901234567890,00012,1,-30.5'};
file = writeFixture(testCase,'identifier_types.csv',lines,false);
T = swir.read_table(file);
verifyEqual(testCase,T.Subject,"07");
verifyEqual(testCase,T.ReaderID,"001");
verifyEqual(testCase,T.AcquisitionID,"00042");
verifyEqual(testCase,T.IPhoneSHA256,"00012345678901234567890");
verifyEqual(testCase,T.File,"00012");
verifyEqual(testCase,T.AcquisitionIndex,1);
verifyEqual(testCase,T.ITA,-30.5);
end

function testQuotedCommasAndEscapedQuotesStayInOneField(testCase)
lines = {
    'Subject,Timepoint,AcquisitionIndex,Notes';
    'subj_07,pre,1,"Review says ""use corrected"", keep this note."';
    'subj_07,one_min,2,"Second note, still one field."'};
file = writeFixture(testCase,'quoted_notes.csv',lines,false);
T = swir.read_table(file);
verifyEqual(testCase,width(T),4);
verifyEqual(testCase,height(T),2);
verifyEqual(testCase,T.Notes(1),string('Review says "use corrected", keep this note.'));
verifyEqual(testCase,T.Notes(2),"Second note, still one field.");
end

function testHeaderOnlyCSVRetainsItsSchema(testCase)
file = writeFixture(testCase,'no_rows.csv', ...
    {'Subject,Timepoint,AcquisitionIndex,IPhoneFile,Notes'},false);
T = swir.read_table(file);
verifyEqual(testCase,height(T),0);
verifyEqual(testCase,string(T.Properties.VariableNames), ...
    ["Subject","Timepoint","AcquisitionIndex","IPhoneFile","Notes"]);
verifyTrue(testCase,isstring(T.Subject));
verifyTrue(testCase,isstring(T.IPhoneFile));
end

function testNonCSVTabDelimiterDetectionIsPreserved(testCase)
tab = char(9);
lines = { ...
    ['Subject' tab 'AcquisitionIndex' tab 'Notes']; ...
    ['subj_07' tab '1' tab 'A note with a comma, in a tab-delimited file']; ...
    ['subj_08' tab '2' tab 'Another note']};
file = writeFixture(testCase,'non_csv_input.txt',lines,false);
T = swir.read_table(file);
verifyEqual(testCase,string(T.Properties.VariableNames), ...
    ["Subject","AcquisitionIndex","Notes"]);
verifyEqual(testCase,T.Subject,["subj_07";"subj_08"]);
verifyEqual(testCase,T.AcquisitionIndex,[1;2]);
verifyEqual(testCase,T.Notes(1),"A note with a comma, in a tab-delimited file");
end

function lines = acquisitionLines()
lines = {
    'Subject,Timepoint,AcquisitionIndex,AcquisitionID,AcquisitionFolder,MSIFolder,IPhoneFile,BandVariable,IPhoneVariable,SupportFile,SupportVariable,AnalysisGridID,CrossTimeAligned,Status,Notes';
    'subj_07,pre,1,,,,,var,,,,,false,awaiting_local_index,"Ordinal 1=pre, 2=one minute, 6=five minutes."';
    'subj_07,one_min,2,,,,,var,,,,,false,awaiting_local_index,"Ordinal 1=pre, 2=one minute, 6=five minutes."';
    'subj_07,five_min,6,05-17-08-17-31,${dataset_root}/subj_07/05-17-08-17-31,${dataset_root}/subj_07/05-17-08-17-31/cropped_set_preprocess,${dataset_root}/subj_07/05-17-08-17-31/iphone_registered/iphone_registered_crop.mat,var,,,,,false,path_from_v3_audit,"Ordinal 1=pre, 2=one minute, 6=five minutes."'};
end

function file = writeFixture(testCase,name,lines,withBOM)
file = fullfile(testCase.TestData.Folder,name);
eol = char([13 10]);
content = strjoin(string(lines),eol)+string(eol);
bytes = unicode2native(char(content),'UTF-8');bytes=bytes(:)';
if withBOM,bytes=[uint8([239 187 191]) bytes];end
fid=fopen(file,'wb');assert(fid>=0,'Cannot create native CSV fixture.');
closeFile=onCleanup(@()fclose(fid)); %#ok<NASGU>
fwrite(fid,bytes,'uint8');
end
