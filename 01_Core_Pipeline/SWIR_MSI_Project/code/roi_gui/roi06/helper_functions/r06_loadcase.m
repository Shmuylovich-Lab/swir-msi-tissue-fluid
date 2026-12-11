function data=r06_loadcase(cfg,study,index)
%R06_LOADCASE Freeze annotation displays once, identically for every reader.
% NEVER loads a historical ROI, contrast table, ITA, or another reader's mask.
    number=study.SubjectNumbers(index);code=study.CaseCodes{index};
    folder=fullfile(study.Root,'display_cache');if exist(folder,'dir')~=7,mkdir(folder);end
    path=fullfile(folder,[code '.mat']);
    if exist(path,'file')==2
        z=load(path,'Data');data=z.Data;
        verifyCache(data,study);
        return
    end
    guard=r06_lock(fullfile(folder,[code '_write.lock']));
    if exist(path,'file')==2,z=load(path,'Data');data=z.Data;verifyCache(data,study);clear guard;return;end
    if cfg.Demo
        [raw,photo]=synthetic(number);sourceFolder='SYNTHETIC';params=struct();
        swir=cat(3,raw{4},raw{5},raw{6});swir=max(0,min(1,swir));loadText='';helpers=struct();
    else
        deps={'getHistoricalTimestampFolders','loadSubjectTimepoint','loadIPhoneRGB', ...
            'getHistoricalRenderParams','renderPseudocolorHistoricalStyle','normalizeRGB01','defineAblationConditions'};
        helpers=struct();
        for k=1:numel(deps)
            hp=which(deps{k});assert(~isempty(hp),'r06:MissingHelper','Missing existing helper: %s',deps{k});
            helpers.(deps{k})=struct('Path',hp,'Digest',r06_hash(fileread(hp)));
        end
        id=sprintf('subj_%02d',number);
        loadText=evalc('ts=getHistoricalTimestampFolders(fullfile(cfg.SubjectRoot,id));');
        assert(height(ts)>=cfg.PostNumSet,'r06:MissingTime','Requested timepoint unavailable.');
        if iscell(ts.FullPath),sourceFolder=char(string(ts.FullPath{cfg.PostNumSet}));
        else,sourceFolder=char(string(ts.FullPath(cfg.PostNumSet)));end
        loadText=[loadText evalc('q=loadSubjectTimepoint(sourceFolder);')];
        raw=q.rawStack;
        assert(iscell(raw)&&numel(raw)>=6,'r06:DataSchema','rawStack must contain the six registered image bands.');
        params=getHistoricalRenderParams(string(id),cfg.PostNumSet,number-7+1);
        ct=defineAblationConditions();j=find(string(ct.ConditionName)=="Raw_SWIR_noStretch");
        assert(numel(j)==1,'r06:Conditions','Missing unencoded/unstretched SWIR condition.');
        ix=ct.RGBChannelIndices(j,:);if iscell(ix),ix=ix{1};end
        assert(~ct.ApplyHistoricalStretch(j),'r06:Display','Annotation SWIR must not use historical stretch.');
        swir=renderPseudocolorHistoricalStyle(raw,ix,params,false);
        swir=normalizeRGB01(swir);
        try
            loadText=[loadText evalc('photo=loadIPhoneRGB(sourceFolder);')];
            if ~isempty(photo),photo=normalizeRGB01(photo);end
        catch ME
            photo=[];loadText=[loadText newline 'Photo unavailable: ' ME.message];
        end
    end
    sz=size(raw{1});assert(numel(sz)==2,'r06:ImageGrid','Expected 2D raw bands.');
    support=true(sz);rawHashes=cell(6,1);
    for k=1:6
        assert(isequal(size(raw{k}),sz),'r06:GridMismatch','Raw bands differ in image grid; no resizing is allowed.');
        rawHashes{k}=r06_hash(double(raw{k}));support=support&isfinite(raw{k});
    end
    assert(isequal([size(swir,1) size(swir,2)],sz)&&size(swir,3)==3,'r06:GridMismatch','SWIR display grid mismatch.');
    support=support&all(isfinite(swir),3);
    hasPhoto=~isempty(photo);
    if hasPhoto
        assert(isequal([size(photo,1) size(photo,2)],sz)&&size(photo,3)==3, ...
            'r06:PhotoGrid','Photo is not registered to the spectral grid; do not resize to fit.');
        support=support&all(isfinite(photo),3);
    else
        photo=zeros([sz 3]);
    end
    supportNote='Finite pixels only; zero-valued pixels retained';
    sp=fullfile(cfg.SharedSupportDir,sprintf('subj_%02d.mat',number));
    if exist(sp,'file')==2
        s=load(sp);assert(isfield(s,'validMask')&&all(ismember(fieldnames(s),{'validMask','Notes'})), ...
            'r06:SupportInput','Shared input accepts only validMask and Notes.');
        assert(isequal(size(s.validMask),sz)&&all(isfinite(s.validMask(:)))&& ...
            all(s.validMask(:)==0|s.validMask(:)==1),'r06:SupportInput','Invalid acquisition support.');
        support=support&logical(s.validMask);supportNote=['Documented support: ' sp];
        if isfield(s,'Notes'),supportNote=[supportNote ' | ' char(strjoin(string(s.Notes),' '))];end
    end
    gray=cell(4,1);limits=zeros(4,2);bands=[1 4 5 6];
    for j=1:4
        [gray{j},limits(j,:)]=grayMap(raw{bands(j)},cfg.GrayQuantiles);
    end
    swir(~isfinite(swir))=0;photo(~isfinite(photo))=0;
    data=struct('CaseCode',code,'SubjectNumber',number,'SubjectID',sprintf('subj_%02d',number), ...
        'PostNumSet',cfg.PostNumSet,'ProtocolDigest',study.ProtocolDigest,'ImageSize',sz, ...
        'SWIR',single(swir),'Photo',single(photo),'HasPhoto',hasPhoto,'Gray',{gray}, ...
        'GrayLimits',limits,'GrayBandsNm',[540 1200 1300 1600], ...
        'Support',support,'SupportNote',supportNote,'SourceFolder',sourceFolder, ...
        'SpectralFingerprint',r06_hash(strjoin(rawHashes,'|')), ...
        'DisplayFingerprint','','LoadedUTC',r06_now(),'SourceHelpers',helpers, ...
        'RenderParams',params,'LoaderLog',loadText);
    data.DisplayFingerprint=r06_hash(data.SWIR,data.Photo,data.Gray{:},support,hasPhoto);
    r06_atomic(path,struct('Data',data));clear guard
end
function [out,lim]=grayMap(I,q)
    I=double(I);v=sort(I(isfinite(I)));assert(~isempty(v),'r06:EmptyBand','Band has no finite pixels.');
    pos=1+(numel(v)-1)*q;lo=floor(pos);hi=ceil(pos);lim=v(lo).'+(v(hi).'-v(lo).').*(pos-lo);
    if lim(2)<=lim(1),lim=[min(v) max(v)];end
    if lim(2)<=lim(1),out=zeros(size(I),'single');return;end
    out=single(max(0,min(1,(I-lim(1))/(lim(2)-lim(1)))));out(~isfinite(out))=0;
end
function [raw,photo]=synthetic(number)
% Deterministic technical phantom, not a patient or biological simulation.
    rs=RandStream('mt19937ar','Seed',number);sz=[480 640];[x,y]=meshgrid(1:sz(2),1:sz(1));
    th=(number-7)*3;u=(x-340)*cosd(th)+(y-235)*sind(th);v=-(x-340)*sind(th)+(y-235)*cosd(th);
    spot=exp(-((u/90).^2+(v/50).^2)*2);blood=exp(-((x-300).^2+(y-215).^2)/30);
    vein=exp(-((y-215-.2*(x-280))/5).^2);illum=.60+.10*x/sz(2)-.05*y/sz(1);
    raw=cell(6,1);
    for k=1:6
        raw{k}=illum+0.014*randn(rs,sz)-(.005+.035*(k>=4))*spot*3 ...
            -.16*(k<=2)*blood-.045*vein;
    end
    photo=cat(3,illum+.18,illum+.04,illum-.03);
    photo(:,:,1)=photo(:,:,1)-.02*spot;photo(:,:,2)=photo(:,:,2)-.13*blood;
    photo(:,:,3)=photo(:,:,3)-.12*blood;photo=max(0,min(1,photo));
end

function verifyCache(data,study)
    assert(strcmp(data.ProtocolDigest,study.ProtocolDigest),'r06:CacheProtocol','Wrong display cache protocol.');
    digest=r06_hash(data.SWIR,data.Photo,data.Gray{:},data.Support,data.HasPhoto);
    assert(strcmp(digest,data.DisplayFingerprint),'r06:CacheChanged', ...
        'Cached reference pixels were modified or corrupted; do not annotate until resolved.');
end
