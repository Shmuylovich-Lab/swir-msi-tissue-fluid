function Run = run_01_process(projectRoot,varargin)
%RUN_01_PROCESS Create a NEW run and process every requested acquisition.
% Run=run_01_process(p) processes all24 subjects x3 declared timepoints.
% Run=run_01_process(p,'Subjects',"subj_07") creates an explicit pilot run.
% Outputs: full precision P.mat intermediates + previews + source/index logs.
projectRoot=startup_swir(projectRoot);C=swir.config(projectRoot);
ip=inputParser;addParameter(ip,'Subjects',C.Subjects);addParameter(ip,'Timepoints',C.Timepoints);
addParameter(ip,'WritePreviews',true,@islogical);parse(ip,varargin{:});
Run=swir.new_run(projectRoot,ip.Results.Subjects,ip.Results.Timepoints);
A=swir.read_table(fullfile(projectRoot,'metadata','acquisitions.csv'));
rows=struct([]);n=0;
for subject=Run.Subjects'
    for timepoint=Run.Timepoints'
        n=n+1;r=struct('Subject',subject,'AcquisitionID',"",'Timepoint',timepoint, ...
            'AcquisitionIndex',NaN,'ResultFile',"",'SourceHash',"",'ResultSHA256',"",'Status',"failed",'Message',"");
        try
            ix=find(A.Subject==subject&A.Timepoint==timepoint);
            assert(numel(ix)==1,'swir:Manifest','Expected exactly one manifest row for %s/%s.',subject,timepoint);
            row=A(ix,:);r.AcquisitionID=row.AcquisitionID;r.AcquisitionIndex=row.AcquisitionIndex;
            P=swir.build_acquisition(projectRoot,row,C);P.RunID=Run.ID;
            out=fullfile(Run.ProcessedRoot,'images',subject);if ~isfolder(out),mkdir(out);end
            f=fullfile(out,timepoint+".mat");save(f,'P','-v7.3');
            r.ResultFile=string(f);r.SourceHash=P.SourceHash;r.ResultSHA256=swir.hash_file(f);r.Status="complete";
            if ip.Results.WritePreviews
                preview=fullfile(Run.ProcessedRoot,'previews',subject,timepoint);mkdir(preview);
                for j=1:numel(P.Images),imwrite(P.Images(j).RGB,fullfile(preview,P.Images(j).Name+".png"),'BitDepth',16);end
            end
            fprintf('%s / %s: processed\n',subject,timepoint);
        catch ME
            r.Status="failed";
            r.Message=string(ME.identifier)+": "+string(ME.message);
            fprintf(2,'%s / %s: %s\n',subject,timepoint,r.Message);
        end
        % Seed the field schema before any indexed whole-record assignment.
        if isempty(rows),rows=r;else,rows(n)=r;end %#ok<AGROW>
        writetable(struct2table(rows),fullfile(Run.ProcessedRoot,'images_index.csv'));
    end
end
T=struct2table(rows);good=all(T.Status=="complete");
if good,Run.Stages.Processing="complete";Run.Status="processed";
else,Run.Stages.Processing="incomplete";Run.Status="processing_incomplete";end
Run.ProcessingCounts=struct('Expected',height(T),'Complete',nnz(T.Status=="complete"),'Failed',nnz(T.Status~="complete"));
swir.save_run(Run);
fprintf('RunID: %s; %d/%d acquisitions complete.\n',Run.ID,nnz(T.Status=="complete"),height(T));
end
