function tests=test_analysis_invariants
%TEST_ANALYSIS_INVARIANTS Numerical and provenance regressions for MATLAB.
% Run: results = runtests(fullfile(projectRoot,'tests','test_analysis_invariants.m'));
% These tests require MATLAB + Image Processing/Statistics toolboxes. They
% are provided for native execution; a syntax check is not a test execution.
tests=functiontests(localfunctions);
end
function setupOnce(testCase)
root=fileparts(fileparts(mfilename('fullpath')));startup_swir(root);
testCase.TestData.Options=struct('Seed',151510,'nBoot',200);
end
function testPairedBootstrapAlgebraAndTies(testCase)
pre=[1;4;2;3;5;2;4;1];post=[2;5;3;6;4;5;5;3];O=testCase.TestData.Options;
[a,fast]=swir.analysis_auc_bootstrap(pre,post,O);verifyEqual(testCase,a,.7578125,'AbsTol',1e-14);
stream=RandStream('mt19937ar','Seed',O.Seed);slow=zeros(O.nBoot,1);
for j=1:O.nBoot,k=randi(stream,8,8,1);slow(j)=p15_math('auc',pre(k),post(k));end
verifyEqual(testCase,fast,slow,'AbsTol',1e-14);
[a,~]=swir.analysis_auc_bootstrap(ones(4,1),zeros(4,1),O);
verifyEqual(testCase,a,0); % No direction flip when discrimination is reversed.
[a,~]=swir.analysis_auc_bootstrap(ones(4,1),ones(4,1),O);verifyEqual(testCase,a,.5);
end
function testHC3AndICCIndependentFixtures(testCase)
O=testCase.TestData.Options;
ita=[-45;-30;-12;2;17;28;40;52];y=[68;62;71;74;77;88;84;96];
s=p15_math('slope',ita,y,O);
% Constants independently calculated in NumPy/SciPy using the HC3 sandwich
% covariance, a centered ITA/10 design, and t critical value with six df.
verifyEqual(testCase,s.SlopePer10ITA,3.0461045364891546,'AbsTol',1e-11);
verifyEqual(testCase,[s.HC3CIL,s.HC3CIU],[.8163618002853248,5.275847272692984],'AbsTol',1e-10);
Y=repmat((1:8)',1,4);Y(:,4)=Y(:,4)+5;s=p15_math('icc',Y,O);
verifyEqual(testCase,s.ICC_A1,.4897959183673469,'AbsTol',1e-12);
verifyEqual(testCase,s.ICC_C1,1,'AbsTol',1e-12);
end
function testPrespecifiedContrastFamily(testCase)
C=swir.analysis_contrasts();verifyEqual(testCase,height(C),8);
verifyEqual(testCase,C.ConditionA(1),"Encoded_SWIR_historicalStretch");
verifyEqual(testCase,C.ConditionB(1),"iPhone_RGB");
q=p15_math('holm',[.01;.04;NaN;NaN;NaN;NaN;NaN;NaN]);
verifyEqual(testCase,q(1:2),[.08;.28],'AbsTol',1e-14);
end
function testSubjectJoinsAndDuplicateRejection(testCase)
T=table(["subj_09";"subj_07"],["reader01";"reader01"],["iPhone_RGB";"iPhone_RGB"], ...
    [9;7],["measured";"measured"],'VariableNames',{'Subject','ReaderID','ConditionName','DeltaE_CIE76','Status'});
y=swir.analysis_vector(T,["subj_07";"subj_08";"subj_09"],"reader01","iPhone_RGB","DeltaE_CIE76");
verifyEqual(testCase,y([1 3]),[7;9]);verifyTrue(testCase,isnan(y(2)));
verifyError(testCase,@()swir.analysis_vector([T;T(1,:)],"subj_09","reader01","iPhone_RGB","DeltaE_CIE76"), ...
    'swir:DuplicateMeasurement');
end
function testMeanLabMeasurementAndOnePixelBD(testCase)
rgb=zeros(2,2,3);rgb(1,1,:)=reshape([.8 .2 .1],1,1,3);rgb(2,2,:)=reshape([.2 .4 .7],1,1,3);
cache=r06_measure(rgb);L=false(2);L(1,1)=true;B=false(2);B(2,2)=true;
R=struct('ID',"fixture",'Config',struct('NominalVariantID',"nominal"));
V=struct('ID',"nominal",'LesionMask',L,'BackgroundMask',B);
z=swir.measure_row(R,"subj_07","reader01","iPhone_RGB","five_min",[],[],V,cache,true(2),"fixture","");
lab=rgb2lab(rgb);expected=norm(reshape(lab(1,1,:),1,3)-reshape(lab(2,2,:),1,3));
verifyEqual(testCase,z.DeltaE_CIE76,expected,'AbsTol',1e-12);
verifyEqual(testCase,z.LesionMeanL,lab(1,1,1),'AbsTol',1e-12);
verifyTrue(testCase,z.MeanColorComputable);verifyFalse(testCase,z.BDComputable);
verifyTrue(testCase,isnan(z.BhattacharyyaRGB));verifyEqual(testCase,z.Status,"partial");
end
function testTimeAndPolicyAreIndependentFilters(testCase)
T=table(repmat("subj_07",4,1),repmat("reader01",4,1),repmat("iPhone_RGB",4,1), ...
    ["pre";"five_min";"pre";"five_min"],["a";"a";"b";"b"],[1;2;3;4], ...
    repmat("measured",4,1),'VariableNames', ...
    {'Subject','ReaderID','ConditionName','Timepoint','VariantID','DeltaE_CIE76','Status'});
a=swir.analysis_vector(T,"subj_07","reader01","iPhone_RGB","DeltaE_CIE76","pre","b");
b=swir.analysis_vector(T,"subj_07","reader01","iPhone_RGB","DeltaE_CIE76","five_min","a");
verifyEqual(testCase,a,3);verifyEqual(testCase,b,2);
end
function testSameSizeDoesNotProveAlignment(testCase)
pre=struct('Support',true(5));post=pre;
[support,message]=swir.measure_grid(pre,post);verifyEmpty(testCase,support);verifyGreaterThan(testCase,strlength(message),0);
pre.AnalysisGridID="shared";post.AnalysisGridID="shared";
pre.CrossTimeAligned=true;post.CrossTimeAligned=true;post.Support(1,1)=false;
[support,message]=swir.measure_grid(pre,post);verifyEqual(testCase,message,"");verifyFalse(testCase,support(1,1));
post.AnalysisGridID="different";[support,~]=swir.measure_grid(pre,post);verifyEmpty(testCase,support);
end
function testAcceptedAffineMaskTransferDirection(testCase)
A=struct('PostSupport',true(30,40),'PreSupport',true(30,40),'PostMasks',{{}});
L=false(30,40);L(10:15,12:19)=true;B=false(30,40);B(20:24,25:30)=true;
for r=1:4,A.PostMasks{r}=struct('LesionMask',L,'BackgroundMask',B,'ID',"fixture");end
T=affine2d([1 0 0;0 1 0;3 -2 1]);pairs=p15_map_masks(A,T);
expected=false(30,40);expected(8:13,15:22)=true;
verifyEqual(testCase,pairs{1}.PreLesion,expected);
A.PreSupport(8:10,:)=false;pairs=p15_map_masks(A,T);
verifyLessThan(testCase,pairs{1}.PostLesionRetainedFraction,1);
verifyFalse(testCase,any(pairs{1}.PreLesion(:)&~A.PreSupport(:)));
verifyEqual(testCase,A.PostMasks{1}.LesionMask,L);
end
function testPilotNeverBecomesCompleteCohort(testCase)
Run=struct('Scope',"pilot",'Subjects',"subj_07",'Config',struct('ExpectedN',24));
[status,~,complete]=swir.analysis_completeness(1,1,Run,1);
verifyEqual(testCase,status,"complete_within_run");verifyFalse(testCase,complete);
end
