function tests = test_roi_import
%TEST_ROI_IMPORT Synthetic integrity tests; no participant data are invented.
% Run in MATLAB: results=runtests('tests/test_roi_import.m');assertSuccess(results)
    tests=functiontests(localfunctions);
end
function setupOnce(t)
    root=fileparts(fileparts(mfilename('fullpath')));addpath(fullfile(root,'code'));addpath(fullfile(root,'code','vendor'));
    t.TestData.Root=root;
end
function setup(t)
    [P,Q,row,C]=fixture();t.TestData.P=P;t.TestData.Q=Q;t.TestData.Row=row;t.TestData.C=C;
    t.TestData.Folder=tempname;mkdir(t.TestData.Folder);
end
function teardown(t)
    if isfolder(t.TestData.Folder),rmdir(t.TestData.Folder,'s');end
end
function testCanonicalNominalPreserved(t)
    Q=t.TestData.Q;P=t.TestData.P;row=t.TestData.Row;
    Q=swir.roi_validate(Q,P,row);
    verifyEqual(t,Q.Variants.LesionMask,t.TestData.Q.Variants.LesionMask);
    verifyEqual(t,Q.Variants.BackgroundMask,t.TestData.Q.Variants.BackgroundMask);
    verifyFalse(t,Q.SensitivityAvailable);verifyEqual(t,Q.SensitivityStatus,"nominal_only");
    verifyEqual(t,numel(Q.SensitivityMissingIDs),104);
end
function testWrongIdentitiesRejected(t)
    Q=t.TestData.Q;P=t.TestData.P;row=t.TestData.Row;
    Q.Subject="subj_08";verifyError(t,@()swir.roi_validate(Q,P,row),'swir:ROISubject');
    Q=t.TestData.Q;Q.ReaderID="reader02";verifyError(t,@()swir.roi_validate(Q,P,row),'swir:ROIReader');
    Q=t.TestData.Q;Q.RevisionID="different";verifyError(t,@()swir.roi_validate(Q,P,row),'swir:ROIRevision');
    Q=t.TestData.Q;Q.SnapshotID="different";verifyError(t,@()swir.roi_validate(Q,P,row),'swir:ROISnapshot');
end
function testNoTransposeResizeOrSupportRepair(t)
    Q=t.TestData.Q;P=t.TestData.P;
    Q.ImageSize=fliplr(Q.ImageSize);verifyError(t,@()swir.roi_validate(Q,P,[]),'swir:ROIGrid');
    Q=t.TestData.Q;Q.Variants.LesionMask=double(Q.Variants.LesionMask);
    verifyError(t,@()swir.roi_validate(Q,P,[]),'swir:ROIGrid');
    Q=t.TestData.Q;Q.Variants.BackgroundMask(2,2)=true;
    verifyError(t,@()swir.roi_validate(Q,P,[]),'swir:ROIOverlap');
    Q=t.TestData.Q;P.Support(2,2)=false;
    verifyError(t,@()swir.roi_validate(Q,P,[]),'swir:ROISupport');
end
function testEmptySensitivityRetainedNominalRequired(t)
    Q=t.TestData.Q;P=t.TestData.P;
    Q.Variants(2)=Q.Variants(1);Q.Variants(2).ID="L_ERODE_10__BUF_G00_W80";
    Q.Variants(2).LesionMask(:)=false;
    out=swir.roi_validate(Q,P,[]);verifyEqual(t,numel(out.Variants),2);
    verifyFalse(t,any(out.Variants(2).LesionMask(:)));
    Q.Variants(1).LesionMask(:)=false;
    verifyError(t,@()swir.roi_validate(Q,P,[]),'swir:ROIEmptyNominal');
end
function testDuplicateVariantAndImageIdentityRejected(t)
    Q=t.TestData.Q;P=t.TestData.P;Q.Variants(2)=Q.Variants(1);
    verifyError(t,@()swir.roi_validate(Q,P,[]),'swir:ROIDuplicateVariant');
    Q=t.TestData.Q;Q.CurrentImageSourceHash="another_acquisition";
    verifyError(t,@()swir.roi_validate(Q,P,[]),'swir:ROIImageSource');
end
function testCanonicalFileHashChecked(t)
    Q=t.TestData.Q;file=fullfile(t.TestData.Folder,'Q.mat');save(file,'Q');
    row=t.TestData.Row;row.Format="canonical";row.Path=string(file);row.ExpectedFileSHA256=repmat('0',1,64);
    verifyError(t,@()swir.roi_import(t.TestData.Root,row,t.TestData.P,t.TestData.C),'swir:ROISourceHash');
    row.ExpectedFileSHA256=string(swir.hash_file(file));
    out=swir.roi_import(t.TestData.Root,row,t.TestData.P,t.TestData.C);
    verifyEqual(t,out.Variants.LesionMask,Q.Variants.LesionMask);
    verifyEqual(t,out.CurrentImageSourceHash,t.TestData.P.SourceHash);
end
function testFrozenPolicyRetainsOldFingerprint(t)
    row=writeFrozenFixture(t);P=t.TestData.P;
    out=swir.roi_import(t.TestData.Root,row,P,t.TestData.C);
    verifyEqual(t,string(out.AcceptedRecord.DisplayFingerprint),"OLD_ARCHIVED_DISPLAY");
    verifyEqual(t,out.CurrentImageSourceHash,P.SourceHash);
    verifyEqual(t,out.Variants.LesionMask,t.TestData.Q.Variants.LesionMask);
    verifyEqual(t,out.Provenance.SpectralSourceVerification, ...
        "all six current raw planes match ORIGINAL spectral fingerprint");
    % Changing input pixels on the same dimensions must not silently attach
    % old annotations to a new crop/acquisition.
    P.RawMSI(1,1,1)=P.RawMSI(1,1,1)+1;
    verifyError(t,@()swir.roi_import(t.TestData.Root,row,P,t.TestData.C),'swir:ROISpectra');
end
function testFrozenPolicyTamperNeverFallsBack(t)
    row=writeFrozenFixture(t);row.Format="paper15_or_snapshot";
    Q=t.TestData.Q;save(row.Path,'Q'); % Different bytes; checkpoint still original.
    verifyError(t,@()swir.roi_import(t.TestData.Root,row,t.TestData.P,t.TestData.C),'swir:ROISourceHash');
end
function row=writeFrozenFixture(t)
    row=t.TestData.Row;row.Format="paper15";row.Path=string(fullfile(t.TestData.Folder,'policies.mat'));
    V=t.TestData.Q.Variants;common=t.TestData.P.Support;
    rec=struct('SubjectID',row.Subject,'ReaderID',row.ReaderID,'RevisionID',row.RevisionID, ...
        'ImageSize',size(common),'Status','final','CaseCode','C24','SubjectNumber',7,'PostNumSet',6, ...
        'ProtocolDigest','test_protocol','DisplayFingerprint','OLD_ARCHIVED_DISPLAY');
    hashes=cell(6,1);for j=1:6,hashes{j}=r06_hash(t.TestData.P.RawMSI(:,:,j));end
    rec.SpectralFingerprint=r06_hash(strjoin(hashes,'|'));
    save(row.Path,'V','rec','common');
    Case=struct('Subject',row.Subject,'ReaderID',row.ReaderID,'RevisionID',row.RevisionID, ...
        'SnapshotID',row.SnapshotID,'MaskSHA',char(swir.hash_file(row.Path)), ...
        'CommonSupportHash',r06_hash(common)); %#ok<NASGU>
    save(fullfile(t.TestData.Folder,'completed.mat'),'Case');
end
function [P,Q,row,C]=fixture()
    P=struct('Subject',"subj_07",'Timepoint',"five_min",'Support',true(8,11), ...
        'SourceHash',"SYNTHETIC_TEST_ACQUISITION",'RawMSI',reshape(1:528,[8 11 6]));
    L=false(8,11);L(2:3,2:3)=true;B=false(8,11);B(6:7,7:10)=true;
    Q=struct('Subject',"subj_07",'ReaderID',"reader01",'SourceKind',"human", ...
        'ImageSize',[8 11],'SnapshotID',"test_snapshot",'RevisionID',"test_revision", ...
        'NominalVariantID',"L_ORIGINAL__BUF_G00_W80",'Variants', ...
        struct('ID',"L_ORIGINAL__BUF_G00_W80",'LesionMask',L,'BackgroundMask',B));
    row=rmfield(Q,{'Variants','ImageSize'});row.Format="canonical";row.Path="";
    C=struct('PrimaryReader',"reader01",'NominalVariantID',"L_ORIGINAL__BUF_G00_W80");
end
