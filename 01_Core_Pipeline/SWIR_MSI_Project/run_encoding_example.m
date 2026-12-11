function result = run_encoding_example(projectRoot)
%RUN_ENCODING_EXAMPLE Reproduce pure encoding on supplied subject07 pre data.
% This is an encoding-only real-data smoke check; it is not the ROI/cohort audit.
% Does not require an iPhone image and produces no DeltaE/reader conclusions.
projectRoot=startup_swir(projectRoot);
folder=fullfile(projectRoot,'reference','validation_inputs','subj_07','pre','cropped_set_preprocess');
raw=[];names=[540 650 850 1200 1300 1600];
for k=1:6
    A=swir.load_numeric(fullfile(folder,sprintf('swirimg_%04d.mat',names(k))),"var","plane");
    if k==1,raw=zeros(size(A,1),size(A,2),6);end
    assert(isequal(size(A),[size(raw,1) size(raw,2)]),'swir:GridMismatch','Band dimensions differ.');
    raw(:,:,k)=double(A);
end
[signed,encoded,audit]=swir.encode_subtraction(raw);
uuid=char(java.util.UUID.randomUUID());out=fullfile(projectRoot,'logs',"encoding_example_"+string(uuid(1:8)));mkdir(out);
save(fullfile(out,'encoding_intermediates.mat'),'raw','signed','encoded','audit','-v7.3');
writetable(struct2table(audit),fullfile(out,'encoding_audit.csv'));
for k=[1 2 4 5 6],imwrite(encoded(:,:,k),fullfile(out,sprintf('encoded_%04d.png',names(k))),'BitDepth',16);end
result=struct('Subject',"subj_07",'Timepoint',"pre",'OutputFolder',out,'Status',"encoding_only",'PipelineVersion',"pure_subtraction_v1");
swir.write_json(fullfile(out,'example.json'),result);disp(result);
end
