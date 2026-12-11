function [audit,raw]=r06b_source(cfg,study,index,data)
%R06B_SOURCE Verify alias -> subject -> requested ordinal -> frozen source.
% Photo is checked against the exact iphone_registered/iphone_registered_crop.mat
% in the SAME selected spectral timepoint folder, never a neighboring timepoint.
% Checks the registered MAT's normalized pixels, not independent camera capture
% time. A file misfiled upstream cannot be authenticated without capture metadata.
    n=study.SubjectNumbers(index);code=char(study.CaseCodes{index});
    requested=study.Protocol.PostNumSet;
    assert(cfg.PostNumSet==requested && data.PostNumSet==requested && ...
        data.SubjectNumber==n && strcmp(data.CaseCode,code) && ...
        strcmp(data.SubjectID,sprintf('subj_%02d',n)), ...
        'r06b:CaseIdentity','Cached case/subject/timepoint identity differs from the frozen worklist.');
    audit=struct('CaseCode',string(code),'SubjectID',string(data.SubjectID), ...
        'RequestedNumSet',requested,'CheckedUTC',string(r06_now()), ...
        'Status',"",'SelectedTimestamp',"",'SelectedFolder',"", ...
        'FrozenFolder',string(data.SourceFolder),'PhotoPath',"", ...
        'PhotoFileHash',"",'CachedPhotoFingerprint',string(r06_hash(data.Photo)), ...
        'DirectPhotoFingerprint',"",'HasPhoto',logical(data.HasPhoto), ...
        'SourceFolderMatches',false,'ChronologicalRowMatches',false, ...
        'RawSpectraMatch',false,'UnstretchedDisplayMatches',false, ...
        'PhotoPixelsMatch',false,'TimestampFoldersCount',0, ...
        'PhotoLoaderPath',"",'PhotoLoaderDigest',"",'Message',"", ...
        'CaptureTimeVerified',false, ...
        'Scope',"Verified registered timepoint-folder provenance and displayed pixels, not camera capture time");
    raw=[];
    if cfg.Demo
        audit.Status="SYNTHETIC_DEMO";audit.Message="No patient photograph or actual timepoint to verify";
        return
    end
    folder=fullfile(cfg.SubjectRoot,sprintf('subj_%02d',n));
    helper=which('getHistoricalTimestampFolders');
    assert(~isempty(helper),'r06b:Dependency','Missing getHistoricalTimestampFolders.');
    unused=evalc('ts=getHistoricalTimestampFolders(folder);'); %#ok<NASGU>
    assert(istable(ts)&&ismember('FullPath',ts.Properties.VariableNames)&&height(ts)>=requested, ...
        'r06b:Timepoint','Requested timestamp row is unavailable.');
    if iscell(ts.FullPath),selected=char(string(ts.FullPath{requested}));
    else,selected=char(string(ts.FullPath(requested)));end
    selected=canonical(selected);cached=canonical(data.SourceFolder);
    audit.SelectedFolder=string(selected);audit.SourceFolderMatches=strcmp(selected,cached);
    assert(audit.SourceFolderMatches,'r06b:Timepoint', ...
        ['Current requested timepoint folder differs from the frozen cache. Nothing was replaced.\n' ...
         'Requested row: %d\nSelected: %s\nFrozen: %s'],requested,selected,cached);
    [~,name]=fileparts(selected);audit.SelectedTimestamp=string(name);
    % Independently check the documented MM-dd-HH-mm-ss chronological ordering.
    dd=dir(folder);keep=[dd.isdir] & ~cellfun('isempty', ...
        regexp({dd.name},'^\d{2}-\d{2}-\d{2}-\d{2}-\d{2}$','once'));
    names=string({dd(keep).name});names=names(:);
    assert(~isempty(names),'r06b:TimestampSchema','No timestamp folders match MM-dd-HH-mm-ss.');
    dt=datetime(names,'InputFormat','MM-dd-HH-mm-ss');[~,ord]=sort(dt);names=names(ord);
    audit.TimestampFoldersCount=numel(names);
    assert(numel(names)>=requested,'r06b:Timepoint','Requested ordinal exceeds timestamp directories.');
    audit.ChronologicalRowMatches=strcmp(canonical(fullfile(folder,char(names(requested)))),selected);
    assert(audit.ChronologicalRowMatches,'r06b:TimestampOrder', ...
        'Timestamp helper row %d disagrees with independent chronological folder ordering.',requested);
    unused=evalc('q=loadSubjectTimepoint(selected);'); %#ok<NASGU>
    raw=q.rawStack;assert(iscell(raw)&&numel(raw)>=6,'r06b:Data','Expected six raw bands.');
    hh=cell(6,1);
    for k=1:6
        assert(isequal(size(raw{k}),data.ImageSize),'r06b:Grid','Source grid changed; no resizing allowed.');
        hh{k}=r06_hash(double(raw{k}));
    end
    audit.RawSpectraMatch=strcmp(r06_hash(strjoin(hh,'|')),data.SpectralFingerprint);
    assert(audit.RawSpectraMatch,'r06b:SpectraMismatch','Spectra differ from the annotation cache.');
    rgb=renderPseudocolorHistoricalStyle(raw,[4 5 6],data.RenderParams,false);
    rgb=normalizeRGB01(rgb);rgb(~isfinite(rgb))=0;
    audit.UnstretchedDisplayMatches=isequaln(single(rgb),data.SWIR);
    assert(audit.UnstretchedDisplayMatches,'r06b:OriginalDisplayMismatch', ...
        'Original unencoded SWIR display no longer reproduces the frozen cache.');
    p=fullfile(selected,'iphone_registered','iphone_registered_crop.mat');
    audit.PhotoPath=string(p);
    hp=which('loadIPhoneRGB');audit.PhotoLoaderPath=string(hp);
    if ~isempty(hp),audit.PhotoLoaderDigest=string(r06_hash(fileread(hp)));end
    if exist(p,'file')~=2
        assert(~data.HasPhoto,'r06b:PhotoUnavailable', ...
            ['The GUI contains a photograph but the exact registered photo file is unavailable.\n' ...
             'Allow cloud sync/download; do not substitute another timepoint.\n%s'],p);
        audit.Status="VERIFIED_TIMEPOINT_PHOTO_MISSING";
        audit.Message="No cached photograph and no file at selected timepoint; no substitute used";
        return
    end
    assert(data.HasPhoto,'r06b:NewPhoto', ...
        'A photo now exists, but the frozen case had no photograph. No cached view was changed.');
    % This is the established source-file convention from the existing pipeline.
    value=importdata(p);
    if isstruct(value)
        fn=fieldnames(value);assert(numel(fn)==1,'r06b:PhotoSchema','Photo MAT has ambiguous variables.');
        value=value.(fn{1});
    end
    assert(isnumeric(value)||islogical(value),'r06b:PhotoSchema','Photo MAT must contain numeric RGB data.');
    photo=double(squeeze(value));
    assert(isequal([size(photo,1) size(photo,2)],data.ImageSize)&&ndims(photo)==3&&size(photo,3)==3, ...
        'r06b:PhotoGrid','Registered photo dimensions do not match; no resizing is allowed.');
    photo=normalizeRGB01(photo);photo(~isfinite(photo))=0;photo=single(photo);
    audit.DirectPhotoFingerprint=string(r06_hash(photo));audit.PhotoFileHash=string(r06b_filehash(p));
    audit.PhotoPixelsMatch=isequaln(photo,data.Photo);
    assert(audit.PhotoPixelsMatch,'r06b:PhotoMismatch', ...
        ['The displayed cached photograph does not equal the registered photo in timepoint %d.\n' ...
         'No cache or annotation was overwritten. Inspect source assignment.\n%s'],requested,p);
    audit.Status="VERIFIED";
    audit.Message="Same requested timestamp folder; raw spectra, original SWIR display, and direct registered photo all match";
end
function p=canonical(p)
    f=java.io.File(char(p));p=char(f.getCanonicalPath());
end
