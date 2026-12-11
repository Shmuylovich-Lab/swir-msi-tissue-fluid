function [A,Report] = scan_swir_dataset_v2(projectRoot,datasetRoot,varargin)
%SCAN_SWIR_DATASET_V2 Discover real saline acquisition/image paths and origins.
%   [A,R]=scan_swir_dataset_v2(projectRoot,datasetRoot)
%   ...,'InspectArrays',true reads selected MAT headers and checks grids.
%   ...,'Write',false writes reports but leaves acquisitions.csv unchanged.
%
% Fast default lists files only; it avoids opening all Box-backed image data.
% Corrected source photographs and registered analysis crops are distinct.
% The LabArchives record documents corrected-photo ancestry for the later
% canonical workflow. An ordinal source-photo pairing remains a candidate.
projectRoot=swir.project(projectRoot);
if nargin<2||strlength(string(datasetRoot))==0
    datasetRoot=swir.resolve_path(projectRoot,"${dataset_root}");
end
datasetRoot=string(datasetRoot);
assert(isfolder(datasetRoot),'swir:DatasetRoot','Dataset root does not exist: %s',datasetRoot);
datasetRoot=string(char(java.io.File(char(datasetRoot)).getCanonicalPath()));
f=fullfile(projectRoot,'metadata','acquisitions.csv');A=swir.read_table(f);
% Validate the imported schema before reading A.Subject or another column.
% This also identifies a different/malformed CSV or a shadowed old reader.
baseCols=["Subject","Timepoint","AcquisitionIndex","AcquisitionID","AcquisitionFolder", ...
    "MSIFolder","IPhoneFile","BandVariable","IPhoneVariable","Notes","Status"];
found=string(A.Properties.VariableNames);
missingCols=setdiff(baseCols,found,'stable');
assert(isempty(missingCols),'swir:ManifestSchema', ...
    ['Cannot read the required acquisition columns from %s.\n' ...
     'Missing columns: %s\nImported columns: %s\nReader: %s'], ...
    f,strjoin(missingCols,', '),strjoin(found,', '),which('swir.read_table'));
assert(isnumeric(A.AcquisitionIndex),'swir:ManifestSchema', ...
    'AcquisitionIndex must be numeric in %s; inspect the CSV header and values.',f);
ip=inputParser;
addParameter(ip,'Write',true,@(x)islogical(x)&&isscalar(x));
addParameter(ip,'InspectArrays',false,@(x)islogical(x)&&isscalar(x));
addParameter(ip,'Subjects',unique(A.Subject,'stable'));parse(ip,varargin{:});o=ip.Results;
subjects=string(o.Subjects);subjects=subjects(:);
assert(all(ismember(subjects,A.Subject)),'swir:Subjects','Requested subjects must exist in acquisitions.csv.');
assert(any(isfolder(fullfile(datasetRoot,subjects))),'swir:DatasetRoot', ...
    'Select the Saline Dorsal Injections folder containing subj_07, subj_08, etc., not a timestamp or parent folder.');
if o.Write
    configured=swir.resolve_path(projectRoot,"${dataset_root}");
    configured=string(char(java.io.File(char(configured)).getCanonicalPath()));
    assert(strcmp(configured,datasetRoot),'swir:DatasetRoot', ...
        'Run configure_swir(projectRoot,''DatasetRoot'',datasetRoot) before writing metadata for this root.');
end
textCols=["MappingStatus","MSIStatus","IPhoneStatus","ArrayStatus","ScanMessage", ...
    "IPhoneCorrectedSourceFile","IPhoneCorrectedSourceFolder","IPhoneSourceCandidateFile", ...
    "IPhoneSourceMatchMethod","IPhoneColorCorrectionStatus","IPhoneProvenanceFile", ...
    "IPhoneSHA256","IPhoneCorrectedSourceSHA256","ScannedUTC"];
for name=textCols
    if ~ismember(name,string(A.Properties.VariableNames)),A.(name)=strings(height(A),1);
    else,A.(name)=string(A.(name));A.(name)(ismissing(A.(name))|A.(name)=="NaN")="";end
end
if ~ismember('DiscoveredAcquisitionIndex',A.Properties.VariableNames),A.DiscoveredAcquisitionIndex=nan(height(A),1);end
mapFile=fullfile(projectRoot,'metadata','iphone_source_map.csv');sourceMap=table();
if isfile(mapFile),sourceMap=swir.read_table(mapFile);end
workflowFile=fullfile(projectRoot,'metadata','iphone_workflow.json');workflow=struct();
if isfile(workflowFile),workflow=swir.read_json(workflowFile);end
stamp=string(datetime('now','TimeZone','UTC','Format','yyyyMMdd_HHmmss'));
uuid=char(java.util.UUID.randomUUID());out=fullfile(projectRoot,'logs',"input_scan_"+stamp+"_"+string(uuid(1:8)));mkdir(out);
% An empty struct([]) has no fields. Indexed assignment of the first report
% record can therefore fail before any data are written. Declare the exact
% report schemas up front, including for reports that remain empty.
allRows=struct('Subject',{},'AcquisitionID',{},'DiscoveredAcquisitionIndex',{}, ...
    'AcquisitionFolder',{},'MSIFolder',{},'MSIBandsFound',{},'MissingBands',{}, ...
    'RegisteredRGBCandidates',{},'ColorCorrectedPhotoCandidates',{});
rgbRows=struct('Subject',{},'AcquisitionID',{},'DiscoveredAcquisitionIndex',{}, ...
    'File',{},'NameSuggestsColorCorrection',{},'Role',{},'ProvenanceStatus',{});
photoRows=struct('Subject',{},'OrdinalCandidate',{},'File',{},'SourceFolder',{}, ...
    'CorrespondenceStatus',{},'Note',{});
issueRows=struct('Subject',{},'Timepoint',{},'Status',{},'Message',{});
created=swir.utc_now();bands=[540 650 850 1200 1300 1600];
for subject=subjects'
    fprintf('Scanning %s...\n',subject);
    chosen=find(A.Subject==subject);
    folder=fullfile(datasetRoot,subject);
    for i=chosen'
        A.ScannedUTC(i)=created;A.ScanMessage(i)="";A.ArrayStatus(i)="not_checked";
        A.MappingStatus(i)="unresolved";A.MSIStatus(i)="not_checked";A.IPhoneStatus(i)="not_checked";
        A.IPhoneSourceCandidateFile(i)="";A.DiscoveredAcquisitionIndex(i)=NaN;
        A.IPhoneColorCorrectionStatus(i)="unverified";
        % Rebuild derived provenance on every scan; a removed source-map row
        % must not leave an old photograph attribution or hash behind.
        for col=["IPhoneCorrectedSourceFile","IPhoneCorrectedSourceFolder", ...
                "IPhoneSourceMatchMethod","IPhoneProvenanceFile", ...
                "IPhoneSHA256","IPhoneCorrectedSourceSHA256"]
            A.(col)(i)="";
        end
    end
    if ~isfolder(folder)
        for i=chosen'
            fail(i,"missing_subject","Subject folder missing: "+folder);
            issueRows(end+1)=issue(subject,A.Timepoint(i),A.Status(i),A.ScanMessage(i)); %#ok<AGROW>
        end
        continue
    end
    d=dir(folder);d=d([d.isdir]);names=string({d.name})';
    names=sort(names(arrayfun(@validTimestamp,names))); % Explicit acquisition-name ordering.
    % A saved five-minute identity is a stronger anchor than directory order.
    anchorRows=chosen(A.Timepoint(chosen)=="five_min"&strlength(A.AcquisitionID(chosen))>0);
    anchorOK=true;anchorMessage="";
    for a=anchorRows'
        rank=find(names==A.AcquisitionID(a));
        if numel(rank)~=1||rank~=A.AcquisitionIndex(a)
            anchorOK=false;anchorMessage="Saved five-minute acquisition "+A.AcquisitionID(a)+ ...
                " does not occupy recorded ordinal "+A.AcquisitionIndex(a)+". Early timepoints were not inferred.";
        end
    end
    entries=dir(fullfile(folder,'**','*'));entries=entries(~[entries.isdir]);
    allFiles=string(fullfile({entries.folder},{entries.name}))';
    allFiles=allFiles(arrayfun(@visibleFile,allFiles));
    photos=correctedPhotos(datasetRoot,subject,allFiles);
    for j=1:numel(photos)
        photoRows(end+1)=struct('Subject',subject,'OrdinalCandidate',j,'File',portable(photos(j)), ...
            'SourceFolder',portable(string(fileparts(photos(j)))),'CorrespondenceStatus',"candidate_only", ...
            'Note',"Filename ordering does not prove timepoint correspondence or origin of a registered crop."); %#ok<AGROW>
    end
    for rank=1:numel(names)
        af=fullfile(folder,names(rank));mf=fullfile(af,'cropped_set_preprocess');missing=strings(0,1);
        for wave=bands
            if ~isfile(fullfile(mf,sprintf('swirimg_%04d.mat',wave))),missing(end+1)=string(wave);end %#ok<AGROW>
        end
        files=allFiles(startsWith(allFiles,af+filesep));candidates=files(arrayfun(@registeredCandidate,files));
        for j=1:numel(candidates)
            rgbRows(end+1)=struct('Subject',subject,'AcquisitionID',names(rank),'DiscoveredAcquisitionIndex',rank, ...
                'File',portable(candidates(j)),'NameSuggestsColorCorrection',correctedName(candidates(j)), ...
                'Role',"registered_crop_candidate",'ProvenanceStatus',"not_established_by_filename"); %#ok<AGROW>
        end
        allRows(end+1)=struct('Subject',subject,'AcquisitionID',names(rank),'DiscoveredAcquisitionIndex',rank, ...
            'AcquisitionFolder',portable(af),'MSIFolder',portable(mf),'MSIBandsFound',6-numel(missing), ...
            'MissingBands',strjoin(missing,';'),'RegisteredRGBCandidates',numel(candidates), ...
            'ColorCorrectedPhotoCandidates',numel(photos)); %#ok<AGROW>
    end
    for i=chosen'
        try
            idx=A.AcquisitionIndex(i);explicit=strlength(A.AcquisitionID(i))>0;
            if explicit
                rank=find(names==A.AcquisitionID(i));
                assert(numel(rank)==1,'swir:Mapping','Recorded timestamp folder is absent or ambiguous: %s',A.AcquisitionID(i));
                assert(rank==idx,'swir:Mapping','Recorded acquisition %s is ordinal%d locally, expected%d.',A.AcquisitionID(i),rank,idx);
                A.MappingStatus(i)="matched_recorded_identity";
            else
                assert(anchorOK,'swir:Mapping','%s',anchorMessage);
                assert(idx>=1&&idx<=numel(names)&&idx==fix(idx),'swir:Mapping','Acquisition ordinal%g absent.',idx);
                rank=idx;A.AcquisitionID(i)=names(rank);A.MappingStatus(i)="timestamp_order_with_anchor_check";
            end
            A.DiscoveredAcquisitionIndex(i)=rank;af=fullfile(folder,names(rank));
            % Replace paths only when absent. Keep a custom existing directory.
            A.AcquisitionFolder(i)=portable(af);
            mf=resolve(A.MSIFolder(i));defaultMSI=fullfile(af,'cropped_set_preprocess');
            if strlength(mf)==0||~isfolder(mf),mf=defaultMSI;A.MSIFolder(i)=portable(mf);end
            missing=strings(0,1);
            for wave=bands
                if ~isfile(fullfile(mf,sprintf('swirimg_%04d.mat',wave))),missing(end+1)=string(wave);end %#ok<AGROW>
            end
            if isempty(missing),A.MSIStatus(i)="six_files_found";
            else,A.MSIStatus(i)="missing_msi";appendMessage(i,"Missing MSI bands: "+strjoin(missing,', '));end
            files=allFiles(startsWith(allFiles,af+filesep));candidates=files(arrayfun(@registeredCandidate,files));
            pf=resolve(A.IPhoneFile(i));map=table();
            if ~isempty(sourceMap)
                required=["Subject","AcquisitionID","IPhoneFile","IPhoneCorrectedSourceFile","ColorCorrectionStatus","MatchMethod"];
                assert(all(ismember(required,string(sourceMap.Properties.VariableNames))),'swir:PhotoMap','iphone_source_map.csv lacks required columns.');
                map=sourceMap(sourceMap.Subject==subject&sourceMap.AcquisitionID==A.AcquisitionID(i),:);
                assert(height(map)<=1,'swir:PhotoMap','Duplicate source-map rows for this acquisition.');
            end
            if height(map)==1
                mapped=resolve(map.IPhoneFile);
                assert(isfile(mapped),'swir:PhotoMap','Mapped registered photo is absent: %s',mapped);
                pf=mapped;A.IPhoneFile(i)=portable(pf);A.IPhoneStatus(i)="selected_by_explicit_source_map";
                if ismember('IPhoneVariable',map.Properties.VariableNames),A.IPhoneVariable(i)=map.IPhoneVariable;end
                cf=resolve(map.IPhoneCorrectedSourceFile);
                assert(isfile(cf),'swir:PhotoMap','Mapped corrected source photograph is absent: %s',cf);
                A.IPhoneCorrectedSourceFile(i)=portable(cf);A.IPhoneCorrectedSourceFolder(i)=portable(string(fileparts(cf)));
                A.IPhoneColorCorrectionStatus(i)=string(map.ColorCorrectionStatus);
                A.IPhoneSourceMatchMethod(i)=string(map.MatchMethod);
                for pair={ {'EvidenceFile','IPhoneProvenanceFile'}, {'IPhoneSHA256','IPhoneSHA256'}, {'CorrectedSourceSHA256','IPhoneCorrectedSourceSHA256'} }
                    p=pair{1};if ismember(p{1},map.Properties.VariableNames),A.(p{2})(i)=string(map.(p{1}));end
                end
            elseif strlength(pf)>0&&isfile(pf)
                A.IPhoneStatus(i)="existing_explicit_path";
                if numel(candidates)>1,appendMessage(i,"Additional registered RGB candidates found; existing explicit path retained. See iphone_candidates.csv.");end
            elseif isfile(fullfile(af,'iphone_registered','iphone_registered_crop.mat'))
                pf=fullfile(af,'iphone_registered','iphone_registered_crop.mat');
                A.IPhoneFile(i)=portable(pf);A.IPhoneStatus(i)="documented_analysis_filename";
            elseif numel(candidates)==1
                pf=candidates(1);A.IPhoneFile(i)=portable(pf);A.IPhoneStatus(i)="unique_registered_crop";
            elseif isempty(candidates)
                A.IPhoneStatus(i)="missing_iphone";appendMessage(i,"No registered/cropped RGB found. A full-resolution corrected JPEG is not substituted.");
                pf="";
            else
                A.IPhoneStatus(i)="ambiguous_iphone";appendMessage(i,"Multiple registered RGB candidates; specify IPhoneFile or an explicit source-map row.");pf="";
            end
            if height(map)==0
                if numel(photos)==numel(names)&&rank<=numel(photos)
                    A.IPhoneSourceCandidateFile(i)=portable(photos(rank));
                    A.IPhoneSourceMatchMethod(i)="ordinal_candidate_only";
                elseif ~isempty(photos)
                    A.IPhoneSourceMatchMethod(i)="subject_directory_inventory_only";
                else,A.IPhoneSourceMatchMethod(i)="no_corrected_source_found";end
                if ~isempty(photos)
                    folders=strings(numel(photos),1);
                    for k=1:numel(photos),folders(k)=portable(string(fileparts(photos(k))));end
                    A.IPhoneCorrectedSourceFolder(i)=strjoin(unique(folders),';');
                end
                canonical=fullfile(af,'iphone_registered','iphone_registered_crop.mat');
                if pf==canonical&&isfield(workflow,'Status')&& ...
                        string(workflow.Status)=="documented_corrected_workflow"&& ...
                        isfield(workflow,'EvidenceFile')&&isfile(resolve(workflow.EvidenceFile))
                    A.IPhoneColorCorrectionStatus(i)="documented_corrected_workflow";
                    A.IPhoneProvenanceFile(i)=string(workflow.EvidenceFile);
                    appendMessage(i,"LabArchives documents corrected-photo input to the later registered/cropped workflow. A source-photo ordinal is a correspondence candidate only.");
                else
                    appendMessage(i,"No documented corrected-photo workflow match for this selection; see the candidate inventory and source-map template.");
                end
            end
            if A.MSIStatus(i)=="missing_msi",A.Status(i)="missing_msi";
            elseif ismember(A.IPhoneStatus(i),["missing_iphone","ambiguous_iphone"]),A.Status(i)=A.IPhoneStatus(i);
            else,A.Status(i)="paths_found";end
            if o.InspectArrays&&A.Status(i)=="paths_found"
                sz=[];vars=strings(6,1);
                for j=1:6
                    [s,vars(j)]=inspect(fullfile(mf,sprintf('swirimg_%04d.mat',bands(j))),A.BandVariable(i),"plane");
                    if isempty(sz),sz=s;else,assert(isequal(s,sz),'swir:GridMismatch','MSI plane dimensions differ.');end
                end
                if numel(unique(vars))==1,A.BandVariable(i)=vars(1);end
                [s,variable]=inspect(pf,A.IPhoneVariable(i),"rgb");
                assert(isequal(s,[sz 3]),'swir:GridMismatch','Registered RGB dimensions differ from the six MSI bands.');
                A.IPhoneVariable(i)=variable;A.ArrayStatus(i)="grid_checked";A.Status(i)="ready";
            end
        catch ME
            if string(ME.identifier)=="swir:Mapping",status="acquisition_mapping_conflict";A.MappingStatus(i)="conflict";
            elseif string(ME.identifier)=="swir:GridMismatch",status="grid_mismatch";A.ArrayStatus(i)="grid_mismatch";
            elseif string(ME.identifier)=="swir:PhotoMap",status="iphone_source_map_error";
            else,status="scan_error";A.ArrayStatus(i)="read_failed";end
            fail(i,status,string(ME.identifier)+": "+string(ME.message));
        end
        if ~ismember(A.Status(i),["paths_found","ready"])
            issueRows(end+1)=issue(subject,A.Timepoint(i),A.Status(i),A.ScanMessage(i)); %#ok<AGROW>
        end
        if ~ismember(A.IPhoneColorCorrectionStatus(i),["confirmed_corrected","verified_processing_record","documented_corrected_workflow"])
            issueRows(end+1)=issue(subject,A.Timepoint(i),"iphone_source_unverified", ...
                "This selection does not match the documented corrected-photo workflow or an explicit source map."); %#ok<AGROW>
        end
    end
end
selected=A(ismember(A.Subject,subjects),:);
writeStruct(allRows,'all_acquisitions.csv',{'Subject','AcquisitionID','DiscoveredAcquisitionIndex','AcquisitionFolder','MSIFolder','MSIBandsFound','MissingBands','RegisteredRGBCandidates','ColorCorrectedPhotoCandidates'});
writeStruct(rgbRows,'iphone_candidates.csv',{'Subject','AcquisitionID','DiscoveredAcquisitionIndex','File','NameSuggestsColorCorrection','Role','ProvenanceStatus'});
writeStruct(photoRows,'color_corrected_inventory.csv',{'Subject','OrdinalCandidate','File','SourceFolder','CorrespondenceStatus','Note'});
writeStruct(issueRows,'issues.csv',{'Subject','Timepoint','Status','Message'});
writetable(selected,fullfile(out,'selected_acquisitions.csv'));
T=table(selected.Subject,selected.AcquisitionID,selected.IPhoneFile,selected.IPhoneVariable, ...
    selected.IPhoneSourceCandidateFile,repmat("unverified",height(selected),1), ...
    repmat("candidate_only",height(selected),1),strings(height(selected),1),strings(height(selected),1), ...
    strings(height(selected),1),selected.Notes,'VariableNames',{'Subject','AcquisitionID','IPhoneFile','IPhoneVariable', ...
    'IPhoneCorrectedSourceFile','ColorCorrectionStatus','MatchMethod','EvidenceFile','IPhoneSHA256','CorrectedSourceSHA256','Notes'});
writetable(T,fullfile(out,'iphone_source_map_template.csv'));
backup="";
if o.Write
    backup=fullfile(out,'acquisitions_before.csv');copyfile(f,backup);
    tmp=string(tempname(fileparts(f)))+".csv";writetable(A,tmp);[ok,msg]=movefile(tmp,f,'f');
    assert(ok,'swir:MetadataWrite','Cannot save acquisitions.csv: %s',msg);
end
Report=struct('Version',"metadata_discovery_v2.2",'CreatedUTC',created,'DatasetRoot',datasetRoot, ...
    'OutputFolder',out,'MetadataWritten',logical(o.Write),'BackupFile',backup,'InspectArrays',logical(o.InspectArrays), ...
    'SelectedRows',height(selected),'DiscoveredAcquisitions',numel(allRows), ...
    'PathsFound',nnz(ismember(selected.Status,["paths_found","ready"])), ...
    'ArraysChecked',nnz(selected.ArrayStatus=="grid_checked"),'Issues',numel(issueRows), ...
    'CorrectedSourceConfirmed',nnz(ismember(selected.IPhoneColorCorrectionStatus,["confirmed_corrected","verified_processing_record"])), ...
    'DocumentedCorrectedWorkflow',nnz(selected.IPhoneColorCorrectionStatus=="documented_corrected_workflow"), ...
    'ReportZip',fullfile(out,'input_scan_report.zip'), ...
    'Policy',"Strict timestamp-name ordering; saved acquisition identities preserved; corrected JPEG is not substituted for registered RGB. LabArchives documents the canonical corrected-photo workflow; individual source-photo ordinal pairings remain candidates.");
swir.write_json(fullfile(out,'scan_summary.json'),Report);
reports=[dir(fullfile(out,'*.csv'));dir(fullfile(out,'*.json'))];
zip(Report.ReportZip,{reports.name},out);
fprintf('Scan complete: %d/%d selected rows have image paths; %d match the documented corrected-photo workflow.\n',Report.PathsFound,Report.SelectedRows,Report.DocumentedCorrectedWorkflow);
fprintf('Shareable report (tables only): %s\n',Report.ReportZip);
fprintf('Reports: %s\n',out);disp(selected(:,{'Subject','Timepoint','AcquisitionID','Status','IPhoneColorCorrectionStatus'}));
    function p=resolve(p)
        p=string(p);if ismissing(p)||p=="NaN",p="";end
        if startsWith(p,"${dataset_root}"),p=datasetRoot+extractAfter(p,strlength("${dataset_root}"));
        elseif strlength(p)>0,p=swir.resolve_path(projectRoot,p);end
        p=replace(p,"/",filesep);
    end
    function p=portable(p)
        p=string(p);
        if startsWith(p,datasetRoot+filesep),p="${dataset_root}/"+replace(extractAfter(p,strlength(datasetRoot)+1),filesep,"/");end
    end
    function appendMessage(i,msg)
        if strlength(A.ScanMessage(i))==0,A.ScanMessage(i)=msg;else,A.ScanMessage(i)=A.ScanMessage(i)+" | "+msg;end
    end
    function fail(i,status,msg)
        A.Status(i)=status;appendMessage(i,msg);
    end
    function writeStruct(rows,name,fields)
        if isempty(rows),T=cell2table(cell(0,numel(fields)),'VariableNames',fields);else,T=struct2table(rows);end
        writetable(T,fullfile(out,name));
    end
end
function good=validTimestamp(name)
t=regexp(char(name),'^(\d{2})-(\d{2})-(\d{2})-(\d{2})-(\d{2})$','tokens','once');good=false;
if isempty(t),return;end
v=str2double(t);days=[31 29 31 30 31 30 31 31 30 31 30 31];
good=v(1)>=1&&v(1)<=12&&v(2)>=1&&v(2)<=days(v(1))&&v(3)<=23&&v(4)<=59&&v(5)<=59;
end
function good=visibleFile(path)
parts=split(replace(string(path),"\","/"),"/");good=~any(startsWith(parts,".")|parts=="__MACOSX");
end
function yes=registeredCandidate(path)
[parent,name,ext]=fileparts(lower(string(path)));
local=string(parent)+filesep+string(name);
yes=ismember(ext,[".mat",".jpg",".jpeg",".png",".tif",".tiff"]) && ...
    contains(local,"iphone")&&contains(local,"register")&&contains(name,"crop")&& ...
    ~contains(name,["mask","lesion_avg","background_avg","thumb","preview"]);
end
function yes=correctedName(path)
p=lower(string(path));yes=contains(p,["color_correct","colour_correct","color-correct","colour-correct","_corrected"]);
end
function photos=correctedPhotos(root,subject,subjectFiles)
files=subjectFiles;
% The recovered older code has a separate root/iphone imgs/subj_XX tree.
parents=["iphone imgs","iphone images","iphone_imgs","iphone_images","iPhone"];
for parent=parents
    folder=fullfile(root,parent,subject);
    if isfolder(folder)
        d=dir(fullfile(folder,'**','*'));d=d(~[d.isdir]);files=[files;string(fullfile({d.folder},{d.name}))']; %#ok<AGROW>
    end
    folder=fullfile(root,parent,'color_corrected',subject);
    if isfolder(folder)
        d=dir(fullfile(folder,'**','*'));d=d(~[d.isdir]);files=[files;string(fullfile({d.folder},{d.name}))']; %#ok<AGROW>
    end
end
files=unique(files);keep=false(size(files));
for k=1:numel(files)
    [~,~,ext]=fileparts(files(k));p=lower(files(k));
    keep(k)=visibleFile(files(k))&&ismember(lower(ext),[".jpg",".jpeg",".png",".tif",".tiff"])&& ...
        correctedName(p)&&~contains(p,["register","preview","mask","thumbnail"]);
end
photos=sort(files(keep));
end
function [sz,variable]=inspect(file,variable,kind)
variable=string(variable);if ismissing(variable)||variable=="NaN",variable="";end
[~,~,ext]=fileparts(file);
if strcmpi(ext,'.mat')
    d=whos('-file',file);
    names=string({d.name});names=names(:);
    numeric=ismember(string({d.class}),["double","single","uint8","uint16","uint32","int8","int16","int32","logical"]);
    numeric=numeric(:);
    if strlength(variable)>0,ix=find(names==variable & numeric);
    else
        good=false(numel(d),1);for k=1:numel(d)
            if kind=="plane",good(k)=numel(d(k).size)==2;
            else,good(k)=numel(d(k).size)==3&&d(k).size(3)==3;end
        end
        ix=find(numeric & good);
    end
    assert(numel(ix)==1,'swir:ArrayVariable','Specify one unambiguous image variable in %s.',file);
    variable=string(d(ix).name);sz=d(ix).size;
else
    info=imfinfo(file);assert(isscalar(info),'swir:ArrayVariable','Multi-frame image input is ambiguous: %s',file);
    assert(strcmpi(info.ColorType,'truecolor'),'swir:GridMismatch','Analysis photo is not RGB: %s',file);
    sz=[info.Height info.Width 3];variable="";
end
if kind=="plane",assert(numel(sz)==2,'swir:GridMismatch','Expected an MSI plane.');
else,assert(numel(sz)==3&&sz(3)==3,'swir:GridMismatch','Expected RGB image.');end
end
function s=issue(subject,timepoint,status,message)
s=struct('Subject',subject,'Timepoint',timepoint,'Status',status,'Message',message);
end
