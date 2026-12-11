function out=r06_store(action,varargin)
%R06_STORE Study protocol, own-reader worklist, revision graph, safe append-only saves.
    switch action
        case 'protocol'
            out=spec(varargin{1}); % read-only coordinator compatibility check
        case 'study'
            cfg=varargin{1};validateID(cfg.StudyID);r06d_checkinstall();
            root=fullfile(cfg.StoreRoot,cfg.StudyID);
            if exist(root,'dir')~=7,mkdir(root);end
            protocol=spec(cfg);digest=r06_hash(jsonencode(protocol));
            path=fullfile(root,'study_06.mat');
            guard=r06_lock(fullfile(root,'study_write.lock'));
            if exist(path,'file')==2
                t=load(path,'Study');out=t.Study;
                if ~strcmp(out.ProtocolDigest,digest)
                    % Narrow, explicitly registered region-tools extension. The original
                    % study/reader/cache/annotation protocol digests remain intact.
                    r06d_compat(out,protocol,root,false);
                end
            else
                rs=RandStream('mt19937ar','Seed',cfg.CaseCodeSeed);
                numbers=cfg.SubjectNumbers(:);perm=randperm(rs,numel(numbers));numbers=numbers(perm);
                codes=arrayfun(@(k)sprintf('C%02d',k),(1:numel(numbers))','UniformOutput',false);
                out=struct('StudyID',cfg.StudyID,'Protocol',protocol,'ProtocolDigest',digest, ...
                    'CreatedUTC',r06_now(),'SubjectNumbers',numbers,'CaseCodes',{codes});
                r06_atomic(path,struct('Study',out));
            end
            out.Root=root;clear guard
        case 'reader'
            cfg=varargin{1};st=varargin{2};reader=char(varargin{3});validateID(reader);
            root=fullfile(st.Root,'readers',reader);if exist(root,'dir')~=7,mkdir(root);end
            guard=r06_lock(fullfile(root,'reader_write.lock'));
            path=fullfile(root,'reader_06.mat');
            if exist(path,'file')==2
                q=load(path,'Reader');out=q.Reader;
                assert(strcmp(out.ProtocolDigest,st.ProtocolDigest),'r06:ReaderProtocol','Reader protocol mismatch.');
            else
                order=1:numel(st.SubjectNumbers);
                if cfg.RandomizeReaderOrder
                    h=r06_hash(reader,st.ProtocolDigest);seed=hex2dec(h(1:8));
                    rs=RandStream('mt19937ar','Seed',seed);order=randperm(rs,numel(order));
                end
                out=struct('ID',reader,'ProtocolDigest',st.ProtocolDigest,'Order',order, ...
                    'CreatedUTC',r06_now());
                r06_atomic(path,struct('Reader',out));
            end
            out.Root=root;clear guard
        case 'latest'
            out=latest(varargin{1});
        case 'save'
            cfg=varargin{1};st=varargin{2};reader=varargin{3};rec=varargin{4};data=varargin{5};
            assert(strcmp(rec.ReaderID,reader.ID)&&strcmp(rec.ProtocolDigest,st.ProtocolDigest), ...
                'r06:RecordOwner','Wrong reader or protocol for save.');
            assert(strcmp(rec.DisplayFingerprint,data.DisplayFingerprint),'r06:CaseChanged','Case display changed.');
            folder=fullfile(reader.Root,'cases',rec.CaseCode);if exist(folder,'dir')~=7,mkdir(folder);end
            guard=r06_lock(fullfile(reader.Root,'reader_write.lock'));
            last=latest(folder);
            old='';if ~isempty(last),old=last.RevisionID;end
            assert(strcmp(old,rec.RevisionID),'r06:ConcurrentEdit', ...
                'This case changed in another session. Nothing overwritten. Reopen and resolve the revision history.');
            assert(ismember(rec.Status,{'draft','final','ungradable'}),'r06:Status','Invalid record status.');
            if strcmp(rec.Status,'ungradable')
                assert(~isempty(strtrim(rec.UngradableReason)),'r06:UngradableReason','Give an ungradable-case reason.');
            end
            rec.ParentRevisionID=old;rec.RevisionID=r06_uid();rec.SavedUTC=r06_now();
            [m,q]=r06c_geom('evaluate',rec,data,cfg);
            if strcmp(rec.Status,'final')
                if isfield(rec,'AdditionalView')
                    assert(rec.AdditionalView.EverShown && rec.AdditionalView.Reviewed, ...
                        'r06b:ReviewRequired','Review the unencoded stretched view before submitting this new final revision.');
                end
                if isfield(rec,'EncodedView')
                    assert(rec.EncodedView.EverShown && rec.EncodedView.Reviewed, ...
                        'r06d:ReviewRequired','Review the encoded + stretched SWIR view before submitting this new final revision.');
                end
                assert(isempty(q.Errors),'r06:InvalidFinal','Cannot finalize: %s',strjoin(q.Errors,'; '));
            end
            rec.Masks=m;rec.GeometryQC=q;
            filename=['rev_' rec.RevisionID '.mat'];
            r06_atomic(fullfile(folder,filename),struct('Record',rec));
            out=rec;clear guard
        otherwise,error('r06:StoreAction','Unknown store action: %s',action);
    end
end
function out=latest(folder)
    out=[];files=dir(fullfile(folder,'rev_*.mat'));if isempty(files),return;end
    ids=cell(numel(files),1);parents=ids;
    for j=1:numel(files)
        t=load(fullfile(folder,files(j).name),'Record');
        ids{j}=t.Record.RevisionID;parents{j}=t.Record.ParentRevisionID;
    end
    assert(numel(unique(ids))==numel(ids),'r06:DuplicateRevision','Duplicate revision IDs.');
    assert(all(cellfun(@isempty,parents)|ismember(parents,ids)), ...
        'r06:IncompleteSync','A parent revision is missing; allow file sync to finish.');
    heads=find(~ismember(ids,parents));
    assert(numel(heads)==1,'r06:RevisionConflict', ...
        ['Multiple revision branches exist in %s. Do not select the newest by clock time. ' ...
         'Coordinator must resolve the conflicting files explicitly.'],folder);
    t=load(fullfile(folder,files(heads).name),'Record');out=t.Record;
end
function validateID(s)
    assert(ischar(s)||isstring(s),'ID must be text.');
    assert(~isempty(regexp(char(s),'^[A-Za-z][A-Za-z0-9_-]{0,31}$','once')), ...
        'r06:ID','Use 1-32 characters, starting with a letter; letters/numbers/underscore/hyphen only.');
end
function s=spec(cfg)
    names={'StudyID','ProtocolVersion','SubjectNumbers','PostNumSet','Demo','CaseCodeSeed', ...
        'RandomizeReaderOrder','GrayQuantiles','BufferMarginFraction','RequireAutoBufferContainment', ...
        'NominalExtraGap','NominalWidth','GapFractions','WidthFractions','HalfCentersDeg', ...
        'MinRetainedFraction','MinLesionPixels','MinBackgroundPixels', ...
        'MinBackgroundToLesionRatio','MaxCanvasPixels','MaxCoordinateMarginFactor'};
    s=struct();for j=1:numel(names),s.(names{j})=cfg.(names{j});end
    codeNames={'Roi06App','r06_geom','r06_loadcase','r06_store','r06_hash','r06_record'};
    s.CodeDigests=struct();
    for k=1:numel(codeNames)
        source=which(codeNames{k});assert(~isempty(source),'Missing ROI06 helper.');
        s.CodeDigests.(codeNames{k})=r06_hash(fileread(source));
    end
    s.AnnotationInputs='Unencoded SWIR (no historical display stretch), photo, raw 540, raw SWIR grayscale';
    s.StudyPurpose='Post-hoc multimodal annotation; not independent fluid ground truth';
end
