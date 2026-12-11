function Report = run_00_preflight(projectRoot,varargin)
%RUN_00_PREFLIGHT Inspect image grids and report saved annotation paths.
%   Report = run_00_preflight(projectRoot) performs the full image preflight.
%   Report = run_00_preflight(projectRoot,'CheckImages',false) checks annotation
%   paths without opening or resolving source image files. This targeted mode
%   is useful after index_swir_inputs(...,'InspectArrays',true) has completed.
%   It records earlier manifest status as information, never as a fresh pass:
%   image Status is not_rechecked and ProcessReady is false in this mode.
%
%   Progress appears before each file access and is appended to progress.log.
%   images.csv and annotations.csv retain completed checks if interrupted.
%   preflight.json is written only when this report has finished. No source
%   images, metadata, or ROI records are modified. Actual processing performs
%   full numerical input validation and records input byte hashes.
projectRoot=startup_swir(projectRoot);C=swir.config(projectRoot);
ip=inputParser;
addParameter(ip,'Subjects',C.Subjects);
addParameter(ip,'Timepoints',C.Timepoints);
addParameter(ip,'CheckImages',true,@(x)islogical(x)&&isscalar(x));
parse(ip,varargin{:});o=ip.Results;
subjects=string(o.Subjects(:));times=string(o.Timepoints(:));
assert(~isempty(subjects)&&~isempty(times),'swir:PreflightSelection', ...
    'Select at least one subject and time point.');

% Create the report location before inspecting any source array. A UUID
% prevents two quick runs from overwriting each other's diagnostic evidence.
stamp=string(datetime('now','TimeZone','UTC','Format','yyyyMMdd_HHmmss'));
id=char(java.util.UUID.randomUUID());
out=fullfile(projectRoot,'logs',"preflight_"+stamp+"_"+string(id(1:8)));
mkdir(out);progressFile=fullfile(out,'progress.log');started=tic;
note("Preflight v2.3; CheckImages="+string(o.CheckImages));
note("Report folder: "+out);
note("Reading acquisition metadata.");
A=swir.read_table(fullfile(projectRoot,'metadata','acquisitions.csv'));
rows=struct([]);n=0;priorChecked=0;total=numel(subjects)*numel(times);
hasPriorStatus=all(ismember(["Status","ArrayStatus"],string(A.Properties.VariableNames)));
if ~o.CheckImages
    note("Annotation-only diagnostic: source image checks will not be repeated.");
end
for subject=subjects'
    for tp=times'
        n=n+1;rowStarted=tic;
        r=struct('Subject',subject,'Timepoint',tp,'Status',"failed", ...
            'Height',NaN,'Width',NaN,'Message',"");
        note(sprintf('[%d/%d] %s / %s',n,total,subject,tp));
        try
            ix=find(A.Subject==subject&A.Timepoint==tp);
            assert(numel(ix)==1,'swir:Manifest','Missing/duplicate acquisition manifest row.');
            row=A(ix,:);previouslyChecked=false;
            if hasPriorStatus
                previouslyChecked=string(row.Status)=="ready"&&string(row.ArrayStatus)=="grid_checked";
            end
            priorChecked=priorChecked+double(previouslyChecked);
            if ~o.CheckImages
                r.Status="not_rechecked";
                r.Message="Image inspection omitted in this annotation-only diagnostic.";
                if previouslyChecked
                    r.Message=r.Message+" Manifest records an earlier grid_checked scan.";
                end
            else
                note("  Resolving MSI folder: "+string(row.MSIFolder));
                folder=swir.resolve_path(projectRoot,row.MSIFolder);
                if strlength(folder)==0,error('swir:MissingInput','Run index_swir_inputs to set MSIFolder.');end
                dims=[];
                for wave=[540 650 850 1200 1300 1600]
                    file=fullfile(folder,sprintf('swirimg_%04d.mat',wave));
                    sz=inspect(file,string(row.BandVariable),2);
                    if isempty(dims),dims=sz;
                    else,assert(isequal(sz,dims),'swir:GridMismatch','MSI band dimensions differ.');end
                end
                note("  Resolving registered iPhone file: "+string(row.IPhoneFile));
                file=swir.resolve_path(projectRoot,row.IPhoneFile);
                [~,~,ext]=fileparts(file);
                if strcmpi(ext,".mat")
                    sz=inspect(file,string(row.IPhoneVariable),3);
                else
                    note("  Inspect RGB image: "+file);
                    if ~isfile(file),error('swir:MissingInput','Registered photo absent: %s',file);end
                    im=imfinfo(file);sz=[im.Height im.Width 3];
                    if ~strcmpi(im.ColorType,'truecolor'),error('swir:InputShape','Photo must be RGB.');end
                end
                assert(isequal(sz,[dims 3]),'swir:GridMismatch','Registered photo does not match MSI grid.');
                if strlength(row.SupportFile)>0
                    note("  Resolving support file: "+string(row.SupportFile));
                    supportPath=swir.resolve_path(projectRoot,row.SupportFile);
                    [~,~,supportExt]=fileparts(supportPath);
                    if strcmpi(supportExt,".mat")
                        sz=inspect(supportPath,string(row.SupportVariable),2);
                    else
                        note("  Read support image: "+supportPath);
                        mask=imread(supportPath);sz=size(mask);
                        assert(ismatrix(mask),'swir:InputShape','Support must be a single-plane mask.');
                    end
                    assert(isequal(sz,dims),'swir:GridMismatch','Support dimensions differ.');
                end
                r.Height=dims(1);r.Width=dims(2);r.Status="ready";
            end
        catch ME
            r.Message=string(ME.identifier)+": "+string(ME.message);
        end
        if isempty(rows),rows=r;else,rows(n)=r;end %#ok<AGROW>
        % Keep the completed rows even if a later file access is interrupted.
        writetable(struct2table(rows),fullfile(out,'images.csv'));
        note(sprintf('  %s (%.1f s)',r.Status,toc(rowStarted)));
        if r.Status=="failed",note("  "+r.Message);end
    end
end
T=struct2table(rows);
mode="inspect_arrays";if ~o.CheckImages,mode="annotations_only";end
Report=struct('Version',"preflight_v2.3",'CreatedUTC',swir.utc_now(), ...
    'ProjectRoot',projectRoot,'OutputFolder',out,'ProgressFile',progressFile, ...
    'Mode',mode,'ImageChecksPerformed',logical(o.CheckImages), ...
    'ProcessReady',logical(o.CheckImages)&&all(T.Status=="ready"), ...
    'ExpectedAcquisitions',height(T),'ReadyAcquisitions',nnz(T.Status=="ready"), ...
    'PriorGridCheckedAcquisitions',priorChecked,'Completed',false);

% Annotation availability is a separate diagnostic. The ROI import stage
% subsequently validates the actual saved records, hashes, and geometry.
roiFile=fullfile(projectRoot,'metadata','roi_sources.csv');
note("Checking annotation metadata: "+roiFile);
ann=struct('Subject',{},'ReaderID',{},'Field',{},'Path',{},'Exists',{},'Message',{});
q=0;uniqueChecks=0;cache=containers.Map('KeyType','char','ValueType','any');
Report.AnnotationMetadataFound=isfile(roiFile);
if Report.AnnotationMetadataFound
    note("Reading annotation metadata.");R=swir.read_table(roiFile);
    R=R(ismember(R.Subject,subjects),:);
    cols=string(R.Properties.VariableNames);
    pathCols=cols(endsWith(cols,'File')|endsWith(cols,'Path')|endsWith(cols,'Folder'));
    for k=1:height(R)
        note(sprintf('ROI record [%d/%d] %s / %s',k,height(R),R.Subject(k),R.ReaderID(k)));
        for col=pathCols
            val=string(R.(col)(k));if ismissing(val)||strlength(val)==0,continue;end
            q=q+1;
            a=struct('Subject',R.Subject(k),'ReaderID',R.ReaderID(k),'Field',col, ...
                'Path',val,'Exists',false,'Message',"");
            key=char(val);
            if isKey(cache,key)
                cached=cache(key);a.Path=cached.Path;a.Exists=cached.Exists;a.Message=cached.Message;
                note("  "+col+": reused this run's path check.",false);
            else
                note("  "+col+": "+val);uniqueChecks=uniqueChecks+1;
                try
                    a.Path=swir.resolve_path(projectRoot,val);
                    note("  Checking resolved path: "+a.Path,false);
                    a.Exists=isfile(a.Path)||isfolder(a.Path);
                catch ME
                    a.Message=string(ME.message);
                end
                cache(key)=struct('Path',a.Path,'Exists',a.Exists,'Message',a.Message);
                note("  Exists="+string(a.Exists));
            end
            ann(q)=a; %#ok<AGROW>
        end
        if ~isempty(ann),writetable(struct2table(ann),fullfile(out,'annotations.csv'));end
    end
else
    note("Annotation metadata file was not found.");
end
if isempty(ann)
    emptyAnnotations=table(strings(0,1),strings(0,1),strings(0,1),strings(0,1), ...
        false(0,1),strings(0,1),'VariableNames', ...
        {'Subject','ReaderID','Field','Path','Exists','Message'});
    writetable(emptyAnnotations,fullfile(out,'annotations.csv'));
end
Report.AnnotationRows=q;Report.UniqueAnnotationPathChecks=uniqueChecks;
Report.ExistingAnnotationRows=nnz([ann.Exists]);
Report.MissingAnnotationRows=q-Report.ExistingAnnotationRows;
Report.ElapsedSeconds=toc(started);Report.Completed=true;
note("Writing final preflight report.");
swir.write_json(fullfile(out,'preflight.json'),Report);
note(sprintf('Finished: %d fresh image passes; %d earlier grid checks recorded; %d annotation rows.', ...
    Report.ReadyAcquisitions,priorChecked,q));
if ~o.CheckImages
    note("ProcessReady=false means images were not rechecked in this diagnostic; it is not a new image failure.");
end
disp(T);disp(Report);

    function sz=inspect(file,variable,ndimsExpected)
        % Log both operations before performing them. If MATLAB is interrupted,
        % the last progress.log line distinguishes isfile from whos('-file').
        note("  Inspect MAT: "+file);
        note("  Checking file existence: "+file,false);
        if strlength(file)==0||~isfile(file)
            error('swir:MissingInput','Missing input: %s',file);
        end
        note("  Reading MAT metadata with whos: "+file,false);
        D=whos('-file',file);
        if strlength(variable)>0
            variableIndex=find(string({D.name})==variable);
        else
            variableIndex=find(ismember(string({D.class}), ...
                ["double","single","uint8","uint16","logical","int16","uint32","int32"]));
        end
        assert(numel(variableIndex)==1,'swir:Variable','Set an unambiguous MAT variable for %s.',file);
        sz=D(variableIndex).size;
        assert(numel(sz)==ndimsExpected,'swir:InputShape','Unexpected array dimensions: %s.',file);
        if ndimsExpected==3,assert(sz(3)==3,'swir:InputShape','Expected RGB array: %s.',file);end
        note("  MAT metadata checked: "+file,false);
    end

    function note(message,echo)
        if nargin<2,echo=true;end
        line=sprintf('[%8.1f s] %s\n',toc(started),char(message));
        % Opening and closing each append retains the last completed write if
        % a subsequent Box/file-system call waits indefinitely or is stopped.
        if echo,fprintf('%s',line);end
        fid=fopen(progressFile,'at');
        if fid==-1
            warning('swir:ProgressLog','Cannot append to %s.',progressFile);
        else
            closeLog=onCleanup(@()fclose(fid)); %#ok<NASGU>
            fprintf(fid,'%s',line);
        end
    end
end
