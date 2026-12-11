function tests=test_shared_roi_v24
%TEST_SHARED_ROI_V24 Reuse accepted ROIs exactly on the aligned time series.
% Synthetic masks only: no real dataset, saved reviews, or source bindings.
% These are native MATLAB fixtures; static lint is not their execution.
tests=functiontests(localfunctions);
end

function setupOnce(testCase)
testCase.TestData.OriginalPath=path;
root=fileparts(fileparts(mfilename('fullpath')));startup_swir(root);
end

function teardownOnce(testCase)
path(testCase.TestData.OriginalPath);
end

function testFourReadersKeepTheirOwnAcceptedMasksAndMetadata(testCase)
[Run,pre,post,Q,readers]=fixture();
% No directory is created. A valid comparison must not depend on legacy
% baseline files or on entering new source hashes in an external table.
verifyFalse(testCase,isfolder(Run.ProjectRoot));
[pairs,message,audit]=swir.measure_pair_masks(Run,"subj_07",pre,post,Q,readers);
verifyEqual(testCase,message,"");
verifyEqual(testCase,audit.Status,"available");
verifyEqual(testCase,audit.Policy,"same_roi_all_timepoints");
verifyEqual(testCase,audit.PreSourceHash,pre.SourceHash);
verifyEqual(testCase,audit.PostSourceHash,post.SourceHash);
verifyEqual(testCase,audit.ReviewFile,"");
verifyEqual(testCase,audit.ContextFile,"");
verifyEqual(testCase,audit.ReviewID,"");
verifyEqual(testCase,audit.ReviewHash,"");
verifyEqual(testCase,numel(pairs),4);
for r=1:4
    % The nominal policy is deliberately the second variant in the fixture.
    accepted=Q{r}.Variants(2);p=pairs{r};
    verifyEqual(testCase,p.PreVariant,accepted);
    verifyEqual(testCase,p.PostVariant,accepted);
    verifyEqual(testCase,p.SupportPolicy,"same_roi_all_timepoints");
    verifyEqual(testCase,p.ReviewID,"");
    verifyEqual(testCase,p.ReviewHash,"");
    verifyEqual(testCase,[p.OriginalPostLesionPixels p.PairedPostLesionPixels p.PreLesionPixels], ...
        repmat(nnz(accepted.LesionMask),1,3));
    verifyEqual(testCase,[p.OriginalPostBackgroundPixels p.PairedPostBackgroundPixels p.PreBackgroundPixels], ...
        repmat(nnz(accepted.BackgroundMask),1,3));
    verifyEqual(testCase,p.PostLesionRetainedFraction,1);
    verifyEqual(testCase,p.PostBackgroundRetainedFraction,1);
end
verifyNotEqual(testCase,pairs{1}.PreVariant.LesionMask,pairs{4}.PreVariant.LesionMask);
% New source identities are logged as current inputs, not rejected because
% an old review has no matching manually populated source-binding fields.
pre.SourceHash="another-current-pre-hash";post.SourceHash="another-current-post-hash";
[again,message,audit]=swir.measure_pair_masks(Run,"subj_07",pre,post,Q,readers);
verifyEqual(testCase,message,"");
verifyEqual(testCase,audit.PreSourceHash,pre.SourceHash);
verifyEqual(testCase,again{1}.PreVariant,pairs{1}.PreVariant);
verifyFalse(testCase,isfolder(Run.ProjectRoot));
end

function testSupportHolesOutsideROIsDoNotChangeMasks(testCase)
[Run,pre,post,Q,readers]=fixture();
pre.Support(1,1)=false;post.Support(end,end)=false;
[pairs,message,audit]=swir.measure_pair_masks(Run,"subj_07",pre,post,Q,readers);
verifyEqual(testCase,message,"");
verifyEqual(testCase,audit.Status,"available");
for r=1:4
    accepted=Q{r}.Variants(2);
    verifyEqual(testCase,pairs{r}.PreVariant,accepted);
    verifyEqual(testCase,pairs{r}.PostVariant,accepted);
    verifyFalse(testCase,any(accepted.LesionMask(:)&~pairs{r}.PreSupport(:)));
    verifyFalse(testCase,any(accepted.BackgroundMask(:)&~pairs{r}.PostSupport(:)));
end
end

function testSupportHoleInsideAcceptedROIRejectsInsteadOfTrimming(testCase)
[Run,pre,post,Q,readers]=fixture();original=Q;
location=find(Q{1}.Variants(2).LesionMask,1);
pre.Support(location)=false;
assertUnavailable(testCase,Run,pre,post,Q,readers);
verifyEqual(testCase,Q,original);
% The same rule applies to missing coverage in the post image.
pre.Support(:)=true;location=find(Q{2}.Variants(2).BackgroundMask,1);
post.Support(location)=false;
assertUnavailable(testCase,Run,pre,post,Q,readers);
verifyEqual(testCase,Q,original);
end

function testAlignmentDeclarationsAndImageGridMustAgree(testCase)
[Run,pre,post,Q,readers]=fixture();
bad=post;bad.CrossTimeAligned=false;
assertUnavailable(testCase,Run,pre,bad,Q,readers);
bad=post;bad.AnalysisGridID="a-different-grid";
assertUnavailable(testCase,Run,pre,bad,Q,readers);
bad=post;bad.AnalysisGridID="";
assertUnavailable(testCase,Run,pre,bad,Q,readers);
bad=post;bad.Support=true(20,23);
assertUnavailable(testCase,Run,pre,bad,Q,readers);
end

function testInvalidAcceptedMasksAreRejectedWithoutRepair(testCase)
[Run,pre,post,Q,readers]=fixture();
bad=Q;bad{1}.Variants(2).BackgroundMask=bad{1}.Variants(2).LesionMask;
assertUnavailable(testCase,Run,pre,post,bad,readers);
bad=Q;bad{1}.Variants(2).LesionMask=false(20,24);
assertUnavailable(testCase,Run,pre,post,bad,readers);
bad=Q;bad{1}.Variants(2).LesionMask=double(bad{1}.Variants(2).LesionMask);
assertUnavailable(testCase,Run,pre,post,bad,readers);
bad=Q;bad{1}.Variants(2).LesionMask=false(19,24);
assertUnavailable(testCase,Run,pre,post,bad,readers);
end

function assertUnavailable(testCase,Run,pre,post,Q,readers)
[pairs,message,audit]=swir.measure_pair_masks(Run,"subj_07",pre,post,Q,readers);
verifyGreaterThan(testCase,strlength(string(message)),0);
verifyEqual(testCase,audit.Status,"unavailable");
verifyTrue(testCase,all(cellfun(@isempty,pairs)));
verifyEqual(testCase,audit.ReviewFile,"");
verifyEqual(testCase,audit.ContextFile,"");
end

function [Run,pre,post,Q,readers]=fixture()
Run=struct('ProjectRoot',string(tempname),'ID',"synthetic_shared_roi", ...
    'Config',struct('NominalVariantID',"nominal"));
pre=struct('Support',true(20,24),'CrossTimeAligned',true, ...
    'AnalysisGridID',"subj_07_aligned",'SourceHash',"current-pre-input-hash");
post=pre;post.SourceHash="current-five-minute-input-hash";
readers=["reader01";"reader02";"reader03";"reader04"];Q=cell(4,1);
for r=1:4
    lesion=false(20,24);lesion(3:5,3+2*r:4+2*r)=true;
    background=false(20,24);background(12:15,3+r:6+r)=true;
    accepted=struct('ID',"nominal",'LesionMask',lesion,'BackgroundMask',background, ...
        'LesionPixels',nnz(lesion),'BackgroundPixels',nnz(background), ...
        'CustomLabel',"accepted-reader-"+string(r));
    alternative=accepted;alternative.ID="alternative";
    alternative.LesionMask=circshift(lesion,[1 0]);
    Q{r}=struct('Subject',"subj_07",'ReaderID',readers(r),'SourceKind',"human", ...
        'RevisionID',"frozen-revision-"+string(r),'NominalVariantID',"nominal", ...
        'Variants',[alternative accepted]);
end
end
