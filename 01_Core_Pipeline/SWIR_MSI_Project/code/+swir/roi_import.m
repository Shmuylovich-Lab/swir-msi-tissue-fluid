function Q = roi_import(projectRoot,row,P,C)
%ROI_IMPORT Import immutable accepted ROI sources for the current images.
% Formats: paper15_or_snapshot, paper15, roi06_snapshot, roi06_record,
% canonical. Paths may use metadata/paths.json root tokens. A broken frozen
% file is an error; fallback is allowed only when the preferred file is absent.
    if istable(row), assert(height(row)==1); row=table2struct(row); end
    row=defaults(row,C);
    assert(string(P.Timepoint)=="five_min",'swir:ROITimepoint','Import ROIs against five_min images.');
    assert(string(P.Subject)==row.Subject,'swir:ROISubject','Image/manifest subject differs.');
    format=lower(row.Format);
    source=resolve(row.Path);
    if format=="paper15_or_snapshot"
        if isfile(source)
            format="paper15";
        else
            format="roi06_snapshot";
        end
    end
    switch format
        case "paper15"
            Q=paper15(source);
        case "roi06_snapshot"
            Q=snapshot();
        case "roi06_record"
            Q=recordBundle(source);
        case "canonical"
            Q=canonical(source);
        otherwise
            error('swir:ROIFormat','Unknown ROI source format: %s',format);
    end
    Q=swir.roi_validate(Q,P,row);
    Q.CurrentImageSourceHash=string(P.SourceHash);
    if isfield(P,'AnalysisGridID'), Q.AnalysisGridID=string(P.AnalysisGridID); end
    Q.ImportedUTC=string(datetime('now','TimeZone','UTC','Format',"yyyy-MM-dd'T'HH:mm:ss'Z'"));
    Q.ImportSchemaVersion="SWIR_ROI_v1";
    Q.ImportFormat=format;
    if Q.SourceKind=="model"
        % Importing a model output never constitutes new model inference.
        Q.ModelInferenceStatus="imported_existing_masks_not_rerun";
    else
        Q.ModelInferenceStatus="not_applicable";
    end

    function Q=paper15(file)
        requireFile(file);
        checkpoint=fullfile(fileparts(file),'completed.mat');requireFile(checkpoint);
        z=load(checkpoint,'Case');assert(isfield(z,'Case'),'swir:ROICheckpoint','Missing Case checkpoint.');
        K=z.Case;
        requireFields(K,{'ReaderID','Subject','SnapshotID','RevisionID','MaskSHA','CommonSupportHash'},'Case');
        checkIdentity(K,'Subject');
        digest=verifyFile(file,string(K.MaskSHA));
        verifyOptional(digest,row.ExpectedFileSHA256,'policies.mat');
        z=load(file,'V','G','RA','rec','common');
        requireFields(z,{'V','rec','common'},'policies.mat');
        checkRecord(z.rec);
        assert(islogical(z.common)&&isequal(size(z.common),size(P.Support)), ...
            'swir:ROIGrid','Frozen common support differs in type or grid.');
        assert(string(r06_hash(z.common))==string(K.CommonSupportHash), ...
            'swir:ROISourceHash','Frozen support checksum differs from its checkpoint.');
        assert(~any(z.common(:)&~P.Support(:)),'swir:ROISupport', ...
            'Current shared support excludes pixels in the frozen Paper15 common support.');
        Q=base();Q.Variants=z.V;Q.SourceHash=digest;
        Q.SourceDescription="Frozen Paper15 policies; original masks reused without geometry changes";
        Q.AcceptedRecord=z.rec;Q.SourceSupport=z.common;
        if isfield(z,'G'),Q.Geometry=z.G;end
        if isfield(z,'RA'),Q.ReferenceAudit=z.RA;end
        Q.Provenance=struct('SourceFile',file,'SourceSHA256',digest, ...
            'CheckpointFile',string(checkpoint),'CheckpointSHA256',string(swir.hash_file(checkpoint)), ...
            'OriginalCheckpoint',K,'OriginalRecord',z.rec, ...
            'FrozenMaskVerification',"exact SHA256 and support checksum verified", ...
            'OriginalDisplayVerification',"archived fingerprint retained; new encoding intentionally differs");
        Q.Provenance.SpectralSourceVerification=verifySpectra(z.rec);
        % Protocol is optional when masks are already frozen; no sensitivity
        % masks are regenerated from guessed default geometry settings.
        prov=fullfile(fileparts(fileparts(file)),'provenance_15_post.mat');
        if isfile(prov)
            w=load(prov,'cfg','snap','opt');
            if isfield(w,'snap')
                assert(string(w.snap.SnapshotID)==row.SnapshotID&&string(w.snap.ReaderID)==row.ReaderID, ...
                    'swir:ROISnapshot','Paper15 reader provenance identifies a different snapshot.');
            end
            if isfield(w,'cfg'),Q.GeometryConfig=w.cfg;end
            if isfield(w,'opt'),Q.GeometryOptions=w.opt;end
            Q.Provenance.ReaderProvenanceFile=string(prov);
            Q.Provenance.ReaderProvenanceSHA256=string(swir.hash_file(prov));
        end
    end

    function Q=snapshot()
        folder=resolve(row.SnapshotFolder);
        if strlength(folder)==0 && strlength(source)>0,folder=source;end
        if endsWith(folder,'.mat'),manifest=folder;folder=fileparts(folder);
        else,manifest=fullfile(folder,'snapshot_06.mat');end
        requireFile(manifest);manifestHash=verifyFile(manifest,row.SnapshotSHA256);
        z=load(manifest,'Snapshot');requireFields(z,{'Snapshot'},'snapshot_06.mat');snap=z.Snapshot;
        requireFields(snap,{'ReaderID','SnapshotID','Index','Protocol','ProtocolDigest'},'Snapshot');
        assert(string(snap.ReaderID)==row.ReaderID&&string(snap.SnapshotID)==row.SnapshotID, ...
            'swir:ROISnapshot','Snapshot reader or snapshot ID differs from the selected source.');
        verifyOptional(string(snap.ProtocolDigest),row.ProtocolDigest,'snapshot protocol');
        idx=snap.Index(string(snap.Index.Subject)==row.Subject,:);
        assert(height(idx)==1,'swir:ROISubject','Snapshot must contain one selected subject.');
        assert(string(idx.ReaderID)==row.ReaderID&&string(idx.RevisionID)==row.RevisionID&& ...
            string(idx.CaseCode)==row.CaseCode&&string(idx.Status)=="final", ...
            'swir:ROIRevision','Snapshot index does not identify the selected final reader revision.');
        recordFile=fullfile(folder,string(idx.RecordFile));requireFile(recordFile);
        recordHash=verifyFile(recordFile,row.RecordSHA256);
        z=load(recordFile,'Record');requireFields(z,{'Record'},'ROI record');rec=z.Record;checkRecord(rec);
        assert(string(rec.ProtocolDigest)==string(snap.ProtocolDigest), ...
            'swir:ROIProtocol','Record and snapshot protocols differ.');
        cfg=protocolConfig(snap.Protocol);
        [data,displayProof]=sourceData(rec,snap);
        [Q,M]=fromRecord(rec,data,cfg);
        assert(isfield(rec,'Masks')&&isequaln(M,rec.Masks),'swir:ROIGeometry', ...
            'Saved accepted masks do not reproduce from the frozen geometry and support.');
        Q.SourceHash=string(swir.hash_text(manifestHash+"|"+recordHash));
        Q.SourceDescription="Frozen ROI06 snapshot; geometry reproduced from the exact accepted record";
        Q.Provenance=struct('SnapshotFile',string(manifest),'SnapshotSHA256',manifestHash, ...
            'RecordFile',string(recordFile),'RecordSHA256',recordHash,'OriginalRecord',rec, ...
            'OriginalProtocol',snap.Protocol,'OriginalDisplayVerification',displayProof, ...
            'GeometryVerification',"accepted rec.Masks exactly reproduced", ...
            'SpectralSourceVerification',verifySpectra(rec));
    end

    function Q=recordBundle(file)
        % Portable alternative to a complete snapshot. Supply the original
        % Record, frozen Protocol, original Support and SnapshotID in one MAT.
        requireFile(file);digest=verifyFile(file,row.ExpectedFileSHA256);
        z=load(file);requireFields(z,{'Record','Protocol','Support','SnapshotID'},'ROI06 bundle');
        assert(string(z.SnapshotID)==row.SnapshotID,'swir:ROISnapshot','Bundle snapshot differs.');
        rec=z.Record;checkRecord(rec);cfg=protocolConfig(z.Protocol);
        assert(islogical(z.Support)&&isequal(size(z.Support),double(rec.ImageSize(:)')), ...
            'swir:ROIGrid','Portable original Support must match record ImageSize.');
        assert(string(r06_hash(z.Support))==string(rec.SupportFingerprint), ...
            'swir:ROISourceHash','Portable Support differs from the accepted record.');
        data=struct('ImageSize',double(rec.ImageSize(:)'),'Support',z.Support);
        [Q,M]=fromRecord(rec,data,cfg);
        assert(isfield(rec,'Masks')&&isequaln(M,rec.Masks),'swir:ROIGeometry', ...
            'Portable record does not reproduce its accepted masks.');
        Q.SourceHash=digest;Q.SourceDescription="Portable frozen ROI06 record and protocol";
        Q.Provenance=struct('SourceFile',file,'SourceSHA256',digest, ...
            'OriginalRecord',rec,'OriginalProtocol',z.Protocol, ...
            'OriginalDisplayVerification',"archived display not supplied; fingerprint preserved", ...
            'GeometryVerification',"accepted rec.Masks exactly reproduced", ...
            'SpectralSourceVerification',verifySpectra(rec));
    end

    function Q=canonical(file)
        requireFile(file);digest=verifyFile(file,row.ExpectedFileSHA256);
        z=load(file,'Q');requireFields(z,{'Q'},'canonical MAT');Q=z.Q;
        Q=swir.roi_validate(Q,P,row);
        original=struct();
        if isfield(Q,'Provenance'),original=Q.Provenance;end
        if isfield(Q,'SourceHash'),oldhash=string(Q.SourceHash);else,oldhash="";end
        Q.Provenance=struct('SourceFile',file,'SourceSHA256',digest, ...
            'UpstreamSourceHash',oldhash,'OriginalProvenance',original, ...
            'OriginalDisplayVerification',"canonical masks; no archival display verification claimed");
        Q.SourceHash=digest;Q.SourceDescription="Canonical MAT mask import";
        if ~isfield(Q,'SourceSupport'),Q.SourceSupport=P.Support;end
    end

    function [Q,M]=fromRecord(rec,data,cfg)
        assert(isequal(data.ImageSize,double(size(P.Support))), ...
            'swir:ROIGrid','Original annotation and current images differ in grid.');
        assert(~any(data.Support(:)&~P.Support(:)),'swir:ROISupport', ...
            'Current support excludes accepted annotation support; no silent mask intersection is allowed.');
        [M,~,~]=r06c_geom('evaluate',rec,data,cfg);
        hasReference=isfield(rec,'BackgroundTools')&& ...
            any(string({rec.BackgroundTools.Regions.Kind})=="reference");
        options=struct('LesionOffsets',[-.1 -.05 0 .05 .1], ...
            'IncludeCombinedReference',row.ReaderID==string(C.PrimaryReader)&&hasReference);
        [V,G,RA]=r06s_variants(rec,data,cfg,options);
        Q=base();Q.Variants=V;Q.Geometry=G;Q.ReferenceAudit=RA;
        Q.AcceptedRecord=rec;Q.GeometryConfig=cfg;Q.GeometryOptions=options;Q.SourceSupport=data.Support;
    end

    function [data,proof]=sourceData(rec,snap)
        cache=resolve(row.DisplayCachePath);
        if strlength(cache)==0 && isfield(snap,'OriginalStudyRoot')
            cache=fullfile(string(snap.OriginalStudyRoot),'display_cache',string(rec.CaseCode)+".mat");
        end
        if strlength(cache)>0 && isfile(cache)
            z=load(cache,'Data');requireFields(z,{'Data'},'display cache');data=z.Data;
            assert(data.SubjectNumber==rec.SubjectNumber&&data.PostNumSet==6&& ...
                string(data.CaseCode)==string(rec.CaseCode)&& ...
                string(data.ProtocolDigest)==string(rec.ProtocolDigest), ...
                'swir:ROIIdentity','Archived cache does not identify the accepted subject/protocol.');
            assert(string(data.DisplayFingerprint)==string(rec.DisplayFingerprint)&& ...
                string(data.DisplayFingerprint)==string(r06_hash(data.SWIR,data.Photo,data.Gray{:},data.Support,data.HasPhoto)), ...
                'swir:ROISourceHash','Archived display cache no longer matches its saved fingerprint.');
            assert(string(r06_hash(data.Support))==string(rec.SupportFingerprint), ...
                'swir:ROISourceHash','Archived support differs from the accepted record.');
            proof="original archived cache verified against its ORIGINAL fingerprint";
        else
            assert(string(r06_hash(P.Support))==string(rec.SupportFingerprint), ...
                'swir:ROISupportMissing', ['Archived display cache is unavailable and current support is not hash-identical ' ...
                'to accepted support. Supply DisplayCachePath or a portable Record/Protocol/Support bundle.']);
            data=struct('ImageSize',double(rec.ImageSize(:)'),'Support',P.Support);
            proof="display cache unavailable; original support hash matches; display fingerprint preserved but not reverified";
        end
    end

    function Q=base()
        Q=struct('Subject',row.Subject,'ReaderID',row.ReaderID,'SourceKind',row.SourceKind, ...
            'SnapshotID',row.SnapshotID,'RevisionID',row.RevisionID, ...
            'NominalVariantID',row.NominalVariantID,'ImageSize',double(size(P.Support)));
    end
    function checkRecord(rec)
        requireFields(rec,{'SubjectID','ReaderID','RevisionID','ImageSize','Status','CaseCode', ...
            'SubjectNumber','PostNumSet','ProtocolDigest'},'Record');
        checkIdentity(rec,'SubjectID');
        assert(string(rec.Status)=="final"&&rec.PostNumSet==6&& ...
            rec.SubjectNumber==str2double(extractAfter(row.Subject,'subj_')), ...
            'swir:ROIIdentity','Expected the final accepted five-minute record for this subject.');
        assert(isequal(double(rec.ImageSize(:)'),double(size(P.Support))), ...
            'swir:ROIGrid','Saved record and current image grids differ.');
        if strlength(row.CaseCode)>0
            assert(string(rec.CaseCode)==row.CaseCode,'swir:ROICase','Saved CaseCode differs.');
        end
        verifyOptional(string(rec.ProtocolDigest),row.ProtocolDigest,'record protocol');
    end
    function checkIdentity(s,subjectField)
        assert(string(s.(subjectField))==row.Subject,'swir:ROISubject','Source subject differs.');
        assert(string(s.ReaderID)==row.ReaderID,'swir:ROIReader','Source reader differs.');
        assert(string(s.RevisionID)==row.RevisionID,'swir:ROIRevision','Source revision differs.');
        if isfield(s,'SnapshotID')
            assert(string(s.SnapshotID)==row.SnapshotID,'swir:ROISnapshot','Source snapshot differs.');
        end
    end
    function proof=verifySpectra(rec)
        proof="original spectral fingerprint unavailable; identity/grid checks only";
        if isfield(rec,'SpectralFingerprint')&&strlength(string(rec.SpectralFingerprint))>0
            requireFields(P,{'RawMSI'},'P');
            assert(size(P.RawMSI,3)==6,'swir:ROISpectra','Six raw planes required for source verification.');
            h=cell(6,1);
            for j=1:6,h{j}=r06_hash(double(P.RawMSI(:,:,j)));end
            assert(string(r06_hash(strjoin(h,'|')))==string(rec.SpectralFingerprint), ...
                'swir:ROISpectra','Current cropped raw MSI arrays differ from the accepted annotation source.');
            proof="all six current raw planes match ORIGINAL spectral fingerprint";
        end
    end
    function cfg=protocolConfig(protocol)
        needed={'PostNumSet','NominalExtraGap','NominalWidth','GapFractions','WidthFractions', ...
            'HalfCentersDeg','BufferMarginFraction','RequireAutoBufferContainment', ...
            'MinRetainedFraction','MinLesionPixels','MinBackgroundPixels', ...
            'MinBackgroundToLesionRatio','MaxCanvasPixels','MaxCoordinateMarginFactor'};
        requireFields(protocol,needed,'frozen geometry Protocol');
        cfg=r06_config(projectRoot);names=fieldnames(protocol);
        for j=1:numel(names),cfg.(names{j})=protocol.(names{j});end
        assert(cfg.PostNumSet==6,'swir:ROITimepoint','Frozen protocol is not five-minute.');
        nominal=string(sprintf('L_ORIGINAL__BUF_G%02d_W%02d', ...
            round(100*cfg.NominalExtraGap),round(100*cfg.NominalWidth)));
        assert(nominal==row.NominalVariantID,'swir:ROINominal','Frozen protocol nominal policy differs.');
    end
    function out=resolve(value)
        if strlength(value)==0,out="";else,out=string(swir.resolve_path(projectRoot,value));end
    end
end

function row=defaults(row,C)
    required={'Subject','ReaderID','SourceKind','Format','Path','SnapshotID','RevisionID'};
    assert(isstruct(row)&&isscalar(row)&&all(isfield(row,required)), ...
        'swir:ROIManifest','ROI source manifest lacks required columns.');
    fields=[required,{'SnapshotFolder','CaseCode','ExpectedFileSHA256','SnapshotSHA256', ...
        'RecordSHA256','ProtocolDigest','DisplayCachePath','NominalVariantID'}];
    for k=1:numel(fields)
        f=fields{k};if ~isfield(row,f),row.(f)="";end
        if isnumeric(row.(f))&&isscalar(row.(f))&&isnan(row.(f)),row.(f)="";end
        row.(f)=string(row.(f));if ismissing(row.(f)),row.(f)="";end
        assert(isscalar(row.(f)),'swir:ROIManifest','Manifest fields must be scalar.');
    end
    if strlength(row.NominalVariantID)==0,row.NominalVariantID=string(C.NominalVariantID);end
end
function requireFile(file)
    assert(strlength(string(file))>0&&isfile(file),'swir:ROIMissingFile','ROI source file is missing: %s',string(file));
end
function requireFields(s,names,label)
    assert(isstruct(s)&&isscalar(s)&&all(isfield(s,names)), ...
        'swir:ROIFormat','%s is missing required fields: %s',label,strjoin(names(~isfield(s,names)),', '));
end
function digest=verifyFile(file,expected)
    digest=string(swir.hash_file(file));verifyOptional(digest,expected,'file SHA256');
end
function verifyOptional(actual,expected,label)
    if strlength(expected)>0
        assert(lower(string(actual))==lower(string(expected)),'swir:ROISourceHash', ...
            'Frozen %s differs from the recorded value.',label);
    end
end
