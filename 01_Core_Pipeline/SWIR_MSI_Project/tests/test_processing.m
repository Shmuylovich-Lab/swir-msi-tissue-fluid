function tests=test_processing
%TEST_PROCESSING Protect sign, min/max domain, reference passthrough and input class.
tests=functiontests(localfunctions);
end
function setupOnce(testCase)
p=fileparts(fileparts(mfilename('fullpath')));startup_swir(p);testCase.TestData.Project=p;
end
function testNegativeSubtractionIsRetained(testCase)
R=zeros(2,3,6);R(:,:,3)=[.1 .5 .9;.2 .6 1];
R(:,:,1)=[.8 .4 .2;.7 .5 .3];R(:,:,2)=.65;R(:,:,4)=.5;R(:,:,5)=.3;R(:,:,6)=.7;
[D,E,A]=swir.encode_subtraction(R);
verifyEqual(testCase,D(:,:,1),R(:,:,3)-R(:,:,1),'AbsTol',1e-15);
verifyLessThan(testCase,min(D(:,:,1),[],'all'),0);
verifyEqual(testCase,[min(E(:,:,1),[],'all') max(E(:,:,1),[],'all')],[0 1],'AbsTol',1e-15);
% A negative difference still has an interior rank; replacing negatives by
% zero would incorrectly tie these two distinct pixels.
verifyNotEqual(testCase,E(1,1,1),E(2,1,1));
verifyFalse(testCase,any([A.EncodingOutlierReplacement]));
verifyFalse(testCase,any([A.EncodingClipping]));
end
function testReferencePassthroughAndIndependentRanges(testCase)
[x,y]=meshgrid(1:7,1:5);R=zeros(5,7,6);
R(:,:,3)=.2+.01*x+.02*y;
for k=[1 2 4 5 6],R(:,:,k)=.1*k+.013*x.^2+.007*k*y;end
[D,E]=swir.encode_subtraction(R);
verifyEqual(testCase,D(:,:,3),zeros(5,7));
verifyEqual(testCase,E(:,:,3),R(:,:,3));
for k=[1 2 4 5 6]
 d=D(:,:,k);a=min(d(:));b=max(d(:));
 verifyEqual(testCase,E(:,:,k)*(b-a)+a,d,'AbsTol',2e-15);
 verifyEqual(testCase,[min(E(:,:,k),[],'all') max(E(:,:,k),[],'all')],[0 1],'AbsTol',1e-15);
end
end
function testRealBaselineBands(testCase)
p=testCase.TestData.Project;f=fullfile(p,'reference','validation_inputs','subj_07','pre','cropped_set_preprocess');
R=zeros(601,601,6);waves=[540 650 850 1200 1300 1600];
for k=1:6,R(:,:,k)=swir.load_numeric(fullfile(f,sprintf('swirimg_%04d.mat',waves(k))),"var","plane");end
[D,E,A]=swir.encode_subtraction(R);
verifyEqual(testCase,size(R),[601 601 6]);
verifyEqual(testCase,[A.NegativePixelCount],[1 302742 0 143 3695 33]);
for k=[1 2 4 5 6]
 d=D(:,:,k);lo=min(d(:));hi=max(d(:));
 verifyEqual(testCase,E(:,:,k)*(hi-lo)+lo,d,'AbsTol',3e-15);
end
end
function testAmbiguousMatAndNonfiniteAreRejected(testCase)
f=string(tempname)+".mat";clean=onCleanup(@()delete(f)); %#ok<NASGU>
a=ones(5);b=zeros(5);save(f,'a','b');
verifyError(testCase,@()swir.load_numeric(f,"","plane"),'swir:AmbiguousVariable');
a(2,2)=NaN;save(f,'a');
verifyError(testCase,@()swir.load_numeric(f,"a","plane"),'swir:NonfiniteInput');
end
function testIntegerPhotoScaleIsPreserved(testCase)
f=string(tempname)+".mat";clean=onCleanup(@()delete(f)); %#ok<NASGU>
photo=uint16(repmat(reshape([0 32768 65535],1,1,3),4,5,1));save(f,'photo');
x=swir.load_numeric(f,"photo","rgb");verifyClass(testCase,x,'uint16');
rgb=normalizeRGB01(x);
verifyEqual(testCase,reshape(rgb(1,1,:),1,3),[0 32768/65535 1],'AbsTol',1e-15);
end
function testHashesAreSensitiveToClassShapeAndBytes(testCase)
a=reshape(1:6,2,3);
verifyNotEqual(testCase,swir.hash_array(a),swir.hash_array(a'));
verifyNotEqual(testCase,swir.hash_array(a),swir.hash_array(single(a)));
verifyEqual(testCase,swir.hash_text("abc"),"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
end

function testJSONUnicodeRoundTrip(testCase)
f=string(tempname)+".json";clean=onCleanup(@()delete(f)); %#ok<NASGU>
x=struct('Label',"ΔE / µm",'Path',"example/α.mat",'Value',.125);
swir.write_json(f,x);y=swir.read_json(f);
verifyEqual(testCase,string(y.Label),x.Label);verifyEqual(testCase,string(y.Path),x.Path);
verifyEqual(testCase,y.Value,x.Value);
end
