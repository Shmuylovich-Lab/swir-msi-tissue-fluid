function T=measure_review_binding_report(projectRoot,runID)
%MEASURE_REVIEW_BINDING_REPORT Inspect source identities before review reuse.
% Writes candidate hashes for review; it NEVER fills Verified* metadata or
% changes an accepted review automatically. SourceHash covers original input
% files, independent of the new spectral encoding. A prior anatomical review
% can be reused without redrawing once the sources/revisions are verified.
Run=swir.read_run(projectRoot,runID);rows={};
for s=1:numel(Run.Subjects)
    subject=Run.Subjects(s);
    z=struct('Subject',subject,'CurrentPreSourceHash',"",'CurrentPostSourceHash',"", ...
        'CurrentPreRawOnlyLegacyFingerprint',"",'CurrentPostRawOnlyLegacyFingerprint',"", ...
        'CurrentPreSourceFiles',"",'CurrentPostSourceFiles',"",'Status',"unavailable",'Message',"");
    try
        [pre,a]=swir.measure_load(fullfile(Run.ProcessedRoot,'images',subject,'pre.mat'),'P',subject,'pre');
        [post,b]=swir.measure_load(fullfile(Run.ProcessedRoot,'images',subject,'five_min.mat'),'P',subject,'five_min');
        assert(strlength(a)==0&&strlength(b)==0,'swir:MissingInput','%s | %s',a,b);
        z.CurrentPreSourceHash=string(pre.SourceHash);z.CurrentPostSourceHash=string(post.SourceHash);
        z.CurrentPreRawOnlyLegacyFingerprint=rawhash(pre.RawMSI);
        z.CurrentPostRawOnlyLegacyFingerprint=rawhash(post.RawMSI);
        if isfield(pre,'SourceFiles'),z.CurrentPreSourceFiles=string(jsonencode(pre.SourceFiles));end
        if isfield(post,'SourceFiles'),z.CurrentPostSourceFiles=string(jsonencode(post.SourceFiles));end
        z.Status="requires_source_identity_verification";
        z.Message="Compare original review Context.SourceIdentity source folders/files and frozen raw fingerprints before entering Verified*SourceHash metadata. Encoded fingerprints are expected to change.";
    catch ME
        z.Message=string(ME.message);
    end
    rows{end+1}=struct2table(z); %#ok<AGROW>
end
T=vertcat(rows{:});writetable(T,fullfile(Run.WorkingRoot,'baseline_source_binding_candidates.csv'));
end
function h=rawhash(stack)
hashes=cell(6,1);for j=1:6,hashes{j}=r06_hash(double(stack(:,:,j)));end
h=string(r06_hash(strjoin(hashes,'|')));
end
