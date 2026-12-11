function [Run,Index] = run_02_import_rois(projectRoot,runID)
%RUN_02_IMPORT_ROIS Import the accepted human/model masks into a new run.
% Update metadata/roi_sources.csv to identify original sources. No source
% files, archived fingerprints, old GUI caches, or prior results are changed.
    projectRoot=startup_swir(projectRoot);
    Run=swir.read_run(projectRoot,runID);
    assert(~isfolder(Run.LockedRoot),'swir:RunLocked','A locked run cannot be changed.');
    sources=swir.read_table(fullfile(projectRoot,'metadata','roi_sources.csv'));
    assert(all(ismember({'Subject','ReaderID','SourceKind','Format','Path','Enabled'}, ...
        sources.Properties.VariableNames)),'swir:ROIManifest','Missing required ROI manifest columns.');
    enabled=ismember(lower(string(sources.Enabled)),["1","true","yes"]);sources=sources(enabled,:);
    readers=string(Run.Config.Readers(:));
    if isfield(Run.Config,'ModelReaders'),readers=[readers;string(Run.Config.ModelReaders(:))];end
    assert(numel(unique(readers))==numel(readers),'swir:ROIReaders','Duplicate configured reader IDs.');
    rows=cell(numel(Run.Subjects)*numel(readers),1);n=0;
    for reader=readers'
        for subject=string(Run.Subjects(:))'
            n=n+1;
            item=struct('RunID',string(Run.ID),'Subject',subject,'ReaderID',reader, ...
                'SourceKind',"",'ResultFile',"",'Status',"missing",'Message',"", ...
                'SourceHash',"",'ResultSHA256',"",'SnapshotID',"",'RevisionID',"",'MaskFingerprint',"", ...
                'SensitivityStatus',"unavailable",'HasSeparateReference',false,'VariantCount',0);
            try
                take=sources.Subject==subject&sources.ReaderID==reader;
                assert(nnz(take)==1,'swir:ROIManifest', ...
                    'Expected exactly one enabled ROI source for %s / %s; found %d.',subject,reader,nnz(take));
                row=sources(take,:);item.SourceKind=string(row.SourceKind);
                expectedKind="human";
                if isfield(Run.Config,'ModelReaders')&&ismember(reader,string(Run.Config.ModelReaders)),expectedKind="model";end
                assert(item.SourceKind==expectedKind,'swir:ROISourceKind', ...
                    'Manifest SourceKind disagrees with the configured reader/model role.');
                pfile=fullfile(Run.ProcessedRoot,'images',subject,'five_min.mat');
                assert(isfile(pfile),'swir:ROIMissingImages','Processed five_min input missing: %s',pfile);
                z=load(pfile,'P');Q=swir.roi_import(projectRoot,row,z.P,Run.Config);
                Q.CurrentRunID=string(Run.ID);Q.CurrentImageFile=string(pfile);
                target=fullfile(Run.ProcessedRoot,'rois',reader);if ~isfolder(target),mkdir(target);end
                outfile=fullfile(target,subject+".mat");
                if isfile(outfile)
                    old=load(outfile,'Q');
                    assert(string(old.Q.CurrentRunID)==string(Run.ID)&& ...
                        string(old.Q.SourceHash)==string(Q.SourceHash)&& ...
                        string(old.Q.MaskFingerprint)==string(Q.MaskFingerprint), ...
                        'swir:ROIAlreadyImported', ...
                        'Existing ROI differs. Start a new run to change accepted annotations: %s',outfile);
                    Q=old.Q; % Idempotent partial-run continuation; no file rewrite.
                else
                    save(outfile,'Q','-v7.3');
                end
                item.ResultFile=string(outfile);item.Status="completed";
                item.ResultSHA256=string(swir.hash_file(outfile));
                item.Message=Q.SourceDescription;item.SourceHash=Q.SourceHash;
                item.SnapshotID=Q.SnapshotID;item.RevisionID=Q.RevisionID;
                item.MaskFingerprint=Q.MaskFingerprint;item.SensitivityStatus=Q.SensitivityStatus;
                item.HasSeparateReference=Q.HasSeparateReference;item.VariantCount=numel(Q.Variants);
            catch ME
                item.Status="failed";item.Message=string(ME.identifier)+": "+string(ME.message);
                fprintf(2,'ROI | %s | %s | %s\n',subject,reader,item.Message);
            end
            rows{n}=struct2table(item);
        end
    end
    Index=vertcat(rows{:});
    writetable(Index,fullfile(Run.ProcessedRoot,'rois_index.csv'));
    writetable(Index,fullfile(Run.LogRoot,'roi_import_status.csv'));
    if all(Index.Status=="completed")
        Run.Stages.ROIs="complete";
    else
        Run.Stages.ROIs="incomplete";
    end
    swir.save_run(Run);
    fprintf('ROI import: %d/%d cases completed. Inspect rois_index.csv for source and sensitivity status.\n', ...
        nnz(Index.Status=="completed"),height(Index));
end
