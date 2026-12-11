function folder=r06_export(cfg,study,reader,allowPartial)
%R06_EXPORT Immutable snapshot with geometry, binary masks, atlas, manifest.
    guard=r06_lock(fullfile(reader.Root,'reader_write.lock')); %#ok<NASGU>
    recs=cell(numel(study.SubjectNumbers),1);incomplete={};
    for j=1:numel(recs)
        recs{j}=r06_store('latest',fullfile(reader.Root,'cases',study.CaseCodes{j}));
        if isempty(recs{j})||strcmp(recs{j}.Status,'draft'),incomplete{end+1}=study.CaseCodes{j};end %#ok<AGROW>
    end
    assert(allowPartial||isempty(incomplete),'r06:IncompletePass', ...
        'Finish/finalize or mark ungradable before export. Incomplete cases: %s',strjoin(incomplete,', '));
    sid=r06_uid();folder=fullfile(study.Root,'exports',[reader.ID '_' sid]);mkdir(folder);
    mkdir(fullfile(folder,'records'));mkdir(fullfile(folder,'masks'));mkdir(fullfile(folder,'overlays'));
    rows={};annotationJSON={};sourceRows={};regionRows={};referenceAudits={};
    try
        for j=1:numel(recs)
            code=study.CaseCodes{j};rec=recs{j};
            row=struct('CaseCode',string(code),'Subject',string(sprintf('subj_%02d',study.SubjectNumbers(j))), ...
                'ReaderID',string(reader.ID),'Status',"missing",'RevisionID',"",'RecordFile',"", ...
                'Confidence',"",'Notes',"",'MeasuredLesionPixels',NaN,'NominalBackgroundPixels',NaN, ...
                'BackgroundRetainedFraction',NaN,'DisplayFingerprint',"",'AtlasStatus',"not exported", ...
                'AnnotationViewSet',"",'StretchedRGBShown',false,'StretchedRGBReviewed',false, ...
                'StretchedRGBFingerprint',"",'PhotoAuditStatus',"", ...
                'RegionAnnotationVersion',"legacy_no_region_review",'RegionReviewComplete',false, ...
                'IlluminationMarks',0,'IlluminationExclusions',0,'ReferenceRegions',0, ...
                'OtherAffectedRegions',0,'IndependentReferencePixels',NaN,'IndependentReferenceValid',false);
            if ~isempty(rec),row.Status=string(rec.Status);end
            if ~isempty(rec)&&ismember(rec.Status,{'final','ungradable'})
                data=r06_loadcase(cfg,study,j);
                sourceAudit=r06b_source(cfg,study,j,data);
                sourceRows{end+1}=struct2table(sourceAudit); %#ok<AGROW>
                row.PhotoAuditStatus=sourceAudit.Status;
                phase=r06b_phase(rec);row.AnnotationViewSet=phase.ViewSet;
                row.StretchedRGBShown=phase.ExtraShown;row.StretchedRGBReviewed=phase.ExtraReviewed;
                row.StretchedRGBFingerprint=phase.ExtraFingerprint;
                if phase.ExtraShown
                    view=r06b_views(cfg,study,j,data);
                    assert(strcmp(char(phase.ExtraFingerprint),view.Fingerprint), ...
                        'r06b:ExportView','Annotated additional display differs from the saved extension.');
                end
                assert(strcmp(rec.DisplayFingerprint,data.DisplayFingerprint),'r06:ExportDisplay','Cached displays changed.');
                [m,q,referenceAudit]=r06c_geom('evaluate',rec,data,cfg);
                regPhase=r06c_phase(rec);ff=fieldnames(regPhase);
                for f=1:numel(ff),row.(ff{f})=regPhase.(ff{f});end
                if isfield(q,'ReferenceBackgroundPixels')
                    row.IndependentReferencePixels=q.ReferenceBackgroundPixels;
                    row.IndependentReferenceValid=q.ReferenceValid;
                end
                rt=r06c_regiontable(rec);if ~isempty(rt),regionRows{end+1}=rt;end
                if ~isempty(referenceAudit)
                    referenceAudit.CaseCode=repmat(string(code),height(referenceAudit),1);
                    referenceAudits{end+1}=referenceAudit;
                end
                if strcmp(rec.Status,'final'),assert(isempty(q.Errors),'r06:FinalInvalid','Invalid final record.');end
                assert(isequaln(m,rec.Masks),'r06:ExportMask','Recomputed masks differ from the accepted revision.');
                row.RevisionID=string(rec.RevisionID);row.Confidence=string(rec.Confidence);
                row.Notes=string(rec.Notes);row.DisplayFingerprint=string(rec.DisplayFingerprint);
                row.RecordFile=string(fullfile('records',[code '.mat']));
                row.MeasuredLesionPixels=q.MeasuredLesionPixels;row.NominalBackgroundPixels=q.NominalBackgroundPixels;
                row.BackgroundRetainedFraction=q.NominalRetainedFraction;
                r06_atomic(fullfile(folder,char(row.RecordFile)),struct('Record',rec));
                fields=fieldnames(m);
                sub=fullfile(folder,'masks',code);mkdir(sub);
                for f=1:numel(fields),imwrite(logical(m.(fields{f})),fullfile(sub,[fields{f} '.png']));end
                % Plain geometry export contains no raster arrays, only definitions/provenance.
                info=rec;info=rmfield(info,{'Masks','GeometryQC'});
                annotationJSON{end+1}=info; %#ok<AGROW>
                try
                    r06_atlas(data,rec,fullfile(folder,'overlays',[code '.png']));row.AtlasStatus="saved";
                catch ME,row.AtlasStatus="failed: "+string(ME.message);end
            end
            rows{end+1}=struct2table(row); %#ok<AGROW>
        end
        index=vertcat(rows{:});writetable(index,fullfile(folder,'annotation_index.csv'));
        if ~isempty(regionRows),writetable(vertcat(regionRows{:}),fullfile(folder,'region_decisions_06c.csv'));end
        if ~isempty(referenceAudits),writetable(vertcat(referenceAudits{:}),fullfile(folder,'independent_reference_audit_06c.csv'));end
        if ~isempty(sourceRows),writetable(vertcat(sourceRows{:}),fullfile(folder,'photo_source_audit_06b.csv'));end
        snap=struct('SchemaVersion','ROI06_snapshot_v1','SnapshotID',sid,'ReaderID',reader.ID, ...
            'StudyID',study.StudyID,'ProtocolDigest',study.ProtocolDigest,'Protocol',study.Protocol, ...
            'CreatedUTC',r06_now(),'AllowPartial',logical(allowPartial), ...
            'SubjectNumbers',study.SubjectNumbers,'CaseCodes',{study.CaseCodes},'Index',index, ...
            'OriginalStudyRoot',study.Root,'AnalysisRoot',cfg.AnalysisRoot, ...
            'RegionExtensionNote','ROI06c: optional explicit illumination decisions and separate reference regions; inspect per-record phase; old finals unchanged', ...
            'DisplayExtensionNote','ROI06b is additive; inspect per-record AnnotationViewSet and StretchedRGBReviewed, including original finals');
        r06_atomic(fullfile(folder,'snapshot_06.mat'),struct('Snapshot',snap));
        writeText(fullfile(folder,'annotations_06.json'),jsonencode(annotationJSON));
        writeText(fullfile(folder,'README_snapshot_06.txt'),sprintf([ ...
            'Frozen annotation snapshot: %s\nReader: %s\nStudy: %s\n' ...
            'Binary masks are on the original cropped/co-registered grid.\n' ...
            'L = WhealMask minus ExclusionMask and invalid support.\n' ...
            'Buffer is the EXACT accepted filled exclusion, not the old outer polygon.\n' ...
            'Nominal B is generated by Euclidean outward distance from that buffer.\n' ...
            'Not independent fluid ground truth. Different policies/angles are not independent subjects.\n' ...
            'No old lesion/background files are overwritten. Do NOT copy masks into roi05_inputs as a substitute for this snapshot.\n' ...
            'ROI06b: original finals remain original-view annotations. Inspect AnnotationViewSet and review status before pooling readers.\n' ...
            'ROI06c: reference inclusion is separate from automatic annuli. Mark-only illumination does not remove pixels.\n' ...
            'Other affected envelopes protect background only. Region fields are absent in older annotations.\n'], ...
            sid,reader.ID,study.StudyID));
        makeHTML(folder,index,reader.ID);
        fprintf('Frozen annotation snapshot:\n%s\n',folder);
    catch ME
        writeText(fullfile(folder,'EXPORT_FAILED.txt'),getReport(ME,'extended','hyperlinks','off'));
        rethrow(ME);
    end
end
function writeText(path,s)
    fid=fopen(path,'w');assert(fid>=0,'Cannot write %s',path);c=onCleanup(@()fclose(fid));fprintf(fid,'%s',s);
end
function makeHTML(folder,index,reader)
    text=['<!doctype html><meta charset="utf-8"><title>ROI annotation atlas</title>' ...
        '<style>body{font:16px system-ui;margin:32px;max-width:1500px}img{width:100%;border:1px solid #aaa}' ...
        'section{margin:28px 0;page-break-after:always}</style><h1>Independent annotation atlas: ' reader '</h1>' ...
        '<p>Red: target wheal. Gold: buffer. Magenta: blood. Cyan: automatic annulus. Green: independent reference (dashed requested; solid retained). Purple: illumination (dashed mark-only; solid exclude). Brown: other affected plus buffer. No outcome metrics.</p>'];
    for j=1:height(index)
        code=char(index.CaseCode(j));text=[text '<section><h2>' code ' — ' char(index.Status(j)) '</h2>']; %#ok<AGROW>
        if index.AtlasStatus(j)=="saved",text=[text '<img src="overlays/' code '.png" alt="Annotation ' code '">'];end %#ok<AGROW>
        text=[text '</section>']; %#ok<AGROW>
    end
    writeText(fullfile(folder,'atlas_06.html'),text);
end
