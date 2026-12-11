function tests=test_reviewed_coverage_v26
tests=functiontests(localfunctions);
end
function testApprovedCoverageAndIdentity(t)
root=tempname;mkdir(root);mkdir(fullfile(root,'metadata'));
fid=fopen(fullfile(root,'metadata','study_config.json'),'w');fprintf(fid,'{}');fclose(fid);
cleanup=onCleanup(@()rmdir(root,'s')); %#ok<NASGU>
folder=fullfile(root,'acquisition');mkdir(folder);preFolder=fullfile(folder,'pre');postFolder=fullfile(folder,'post');
mkdir(preFolder);mkdir(postFolder);
preSource=fullfile(preFolder,'cropped_set_preprocess');postSource=fullfile(postFolder,'cropped_set_preprocess');
mkdir(preSource);mkdir(postSource);
reviewDir=fullfile(root,'review');mkdir(reviewDir);
reviewPath=fullfile(reviewDir,'subj_07_accepted.mat');contextPath=fullfile(reviewDir,'subj_07_context.mat');
Context=struct('SourceIdentity',struct('Subject',"subj_07",'PreNumSet',1,'PostNumSet',6, ...
    'PreSourceFolder',string(preFolder),'PostSourceFolder',string(postFolder)), ...
    'ReaderIDs',"reader01",'RevisionIDs',"revA",'PostMaskHashes',strings(1,2));
L=false(5);L(2:3,2:3)=true;B=false(5);B(4:5,4:5)=true;
Context.PostMaskHashes=[string(r06_hash(L)),string(r06_hash(B))];
ContextDigest="test-digest";save(contextPath,'Context','ContextDigest');
ePre=false(5);ePre(2,2)=true;ePost=false(5);ePost(4,4)=true;
Review=struct('Subject',"subj_07",'ReviewID',"accepted-1",'ContextDigest',ContextDigest, ...
    'Accepted',true,'PreInjectionConfirmed',true,'CoverageReviewed',true, ...
    'CoveragePolicy',"manual_missing_coverage_v1",'TransformT',eye(3), ...
    'PreAcquisitionExclusion',ePre,'PostAcquisitionExclusion',ePost, ...
    'PreExclusionHash',string(r06_hash(ePre)), ...
    'PostExclusionHash',string(r06_hash(ePost)));
save(reviewPath,'Review');
A=table("subj_07",string(reviewPath),string(contextPath), ...
    'VariableNames',{'Subject','ReviewFile','ContextFile'});
writetable(A,fullfile(root,'metadata','baseline_sources.csv'));
Run=struct('ProjectRoot',string(root));
base=struct('Subject',"subj_07",'SourceHash',"hash", ...
    'Support',true(5),'AnalysisGridID',"grid1",'CrossTimeAligned',true);
pre=base;post=base;
pre.InputManifestRow=struct('MSIFolder',string(preSource));
post.InputManifestRow=struct('MSIFolder',string(postSource));
V=struct('ID',"nom",'LesionMask',L,'BackgroundMask',B);
Q=struct('Variants',V,'NominalVariantID',"nom",'RevisionID',"revA");
[p,msg,audit]=swir.measure_pair_masks(Run,"subj_07",pre,post,{Q},"reader01");
verifyEqual(t,msg,"");verifyEqual(t,audit.Status,"available");
verifyEqual(t,p{1}.PreSupport,~(ePre|ePost));
verifyEqual(t,p{1}.PairedPostLesionPixels,3);
verifyEqual(t,p{1}.PairedPostBackgroundPixels,3);
verifyEqual(t,p{1}.OriginalPostLesionPixels,4);
verifyTrue(t,isequal(p{1}.PreVariant.LesionMask,L));
Review.PreAcquisitionExclusion(:)=false;save(reviewPath,'Review');
[p,msg]=swir.measure_pair_masks(Run,"subj_07",pre,post,{Q},"reader01");
verifyTrue(t,isempty(p{1}));verifyTrue(t,contains(msg,"swir:ReviewCoverageHash"));
end
