function [D,S] = run_07_compare_archive(projectRoot,runID,archiveFile)
%RUN_07_COMPARE_ARCHIVE Subject-by-subject shifts against frozen Paper15 values.
% This is a descriptive post-lock comparison. Archive values never feed the
% new processing, measurements, significance tests or primary figure tables.
% Every comparison checks the frozen ROI identity and both pixel counts.
projectRoot=startup_swir(projectRoot);Run=swir.read_run(projectRoot,runID,'locked');
if nargin<3||strlength(string(archiveFile))==0
    archiveFile=fullfile(projectRoot,'reference','prior_handoff','post','nominal_color_long.csv');
end
file=fullfile(Run.LockedRoot,'nominal_measurements.csv');L=swir.read_json(fullfile(Run.LockedRoot,'LOCK.json'));
X=struct('Run',Run,'Lock',L);swir.figure_verify_source(X,file);
N=swir.read_table(file);A=swir.read_table(archiveFile);
fields=["Subject","ReaderID","ConditionName","VariantID","SnapshotID","RevisionID", ...
    "LesionPixels","BackgroundPixels","DeltaE_CIE76","BhattacharyyaRGB"];
assert(all(ismember(fields,string(A.Properties.VariableNames))),'swir:ArchiveSchema','Archive lacks nominal comparison fields.');
rows=cell(height(N),1);tol=1e-8;
for k=1:height(N)
    n=N(k,:);match=A.Subject==n.Subject&A.ReaderID==n.ReaderID&A.ConditionName==n.ConditionName;
    z=struct('RunID',Run.ID,'Subject',n.Subject,'ReaderID',n.ReaderID,'ConditionName',n.ConditionName, ...
        'SnapshotID',n.SnapshotID,'RevisionID',n.RevisionID,'VariantID',n.VariantID, ...
        'ArchiveDeltaE',NaN,'NewDeltaE',n.DeltaE_CIE76,'DeltaEShift',NaN,'DeltaEPercentShift',NaN, ...
        'ArchiveBD',NaN,'NewBD',n.BhattacharyyaRGB,'BDShift',NaN, ...
        'SameROIIdentity',false,'SamePixelCounts',false,'ComparisonStatus',"missing_archive", ...
        'UnencodedDeltaEDriftFlag',false,'NewImageFingerprint',n.ImageFingerprint);
    if nnz(match)==1
        a=A(match,:);
        z.SameROIIdentity=a.VariantID==n.VariantID&&a.SnapshotID==n.SnapshotID&&a.RevisionID==n.RevisionID;
        z.SamePixelCounts=a.LesionPixels==n.LesionPixels&&a.BackgroundPixels==n.BackgroundPixels;
        z.ArchiveDeltaE=a.DeltaE_CIE76;z.ArchiveBD=a.BhattacharyyaRGB;
        z.DeltaEShift=n.DeltaE_CIE76-a.DeltaE_CIE76;z.BDShift=n.BhattacharyyaRGB-a.BhattacharyyaRGB;
        if isfinite(a.DeltaE_CIE76)&&a.DeltaE_CIE76~=0,z.DeltaEPercentShift=100*z.DeltaEShift/a.DeltaE_CIE76;end
        z.ComparisonStatus="different_ROI_identity_or_counts";
        if z.SameROIIdentity&&z.SamePixelCounts
            if all(isfinite([z.ArchiveDeltaE,z.NewDeltaE,z.ArchiveBD,z.NewBD])),z.ComparisonStatus="matched";
            else,z.ComparisonStatus="unavailable_metric";end
        end
        if z.ComparisonStatus=="matched"&&(n.ConditionName=="iPhone_RGB"||startsWith(n.ConditionName,"Raw_"))
            z.UnencodedDeltaEDriftFlag=abs(z.DeltaEShift)>tol;
        end
    elseif nnz(match)>1,z.ComparisonStatus="duplicate_archive_rows";end
    rows{k}=z;
end
D=struct2table(vertcat(rows{:}));summaries={};
for reader=Run.Config.Readers(:)'
    for condition=Run.Config.ConditionNames(:)'
        x=D(D.ReaderID==reader&D.ConditionName==condition,:);v=x(x.ComparisonStatus=="matched",:);
        q=struct('RunID',Run.ID,'ReaderID',reader,'ConditionName',condition,'ExpectedN',numel(Run.Subjects), ...
            'MatchedN',height(v),'ArchiveMeanDeltaE',mean(v.ArchiveDeltaE),'NewMeanDeltaE',mean(v.NewDeltaE), ...
            'MeanDeltaEShift',mean(v.DeltaEShift),'MedianDeltaEShift',median(v.DeltaEShift), ...
            'MaxAbsDeltaEShift',NaN,'ArchiveMedianBD',median(v.ArchiveBD),'NewMedianBD',median(v.NewBD), ...
            'MeanBDShift',mean(v.BDShift),'UnencodedDriftCases',nnz(v.UnencodedDeltaEDriftFlag));
        if ~isempty(v),q.MaxAbsDeltaEShift=max(abs(v.DeltaEShift));end
        summaries{end+1}=q; %#ok<AGROW>
    end
end
S=struct2table(vertcat(summaries{:}));out=fullfile(projectRoot,'tables','comparisons',Run.ID);
if ~isfolder(out),mkdir(out);end
writetable(D,fullfile(out,'subject_archive_shifts.csv'));writetable(S,fullfile(out,'archive_shift_summary.csv'));
P=struct('RunID',Run.ID,'Scope',Run.Scope,'NewTableSHA256',swir.hash_file(file), ...
    'ArchiveFile',string(archiveFile),'ArchiveSHA256',swir.hash_file(archiveFile), ...
    'CreatedUTC',swir.utc_now(),'MatchedRows',nnz(D.ComparisonStatus=="matched"), ...
    'UnencodedDeltaEDriftCases',nnz(D.UnencodedDeltaEDriftFlag),'DriftTolerance',tol, ...
    'Interpretation',"Descriptive comparison only. A matched ROI ID/count is required for summaries. Unencoded drift needs source/render/ROI investigation before attributing all changes to spectral encoding.");
swir.write_json(fullfile(out,'comparison_manifest.json'),P);
fprintf('Archive comparison: %d/%d rows matched. Unencoded DeltaE drift flags: %d.\n',P.MatchedRows,height(D),P.UnencodedDeltaEDriftCases);
end
