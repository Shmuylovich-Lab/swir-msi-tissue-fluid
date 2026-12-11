function A=p15_apply_review_support(A,Review)
%P15_APPLY_REVIEW_SUPPORT Explicit acquisition-coverage exclusions, never brightness thresholds.
    fields={'CoveragePolicy','CoverageReviewed','PreAcquisitionExclusion','PostAcquisitionExclusion', ...
        'PreExclusionHash','PostExclusionHash'};
    assert(all(isfield(Review,fields))&&string(Review.CoveragePolicy)=="manual_missing_coverage_v1"&& ...
        Review.CoverageReviewed,'p15:CoverageReview','Repeat anatomical review and explicitly confirm missing-image coverage.');
    pre=Review.PreAcquisitionExclusion;post=Review.PostAcquisitionExclusion;
    assert(islogical(pre)&&islogical(post)&&isequal(size(pre),size(A.PreSupport))&& ...
        isequal(size(post),size(A.PostSupport)),'p15:CoverageMask','Coverage mask grids differ from source images.');
    assert(string(r06_hash(pre))==string(Review.PreExclusionHash)&& ...
        string(r06_hash(post))==string(Review.PostExclusionHash),'p15:CoverageHash','Saved coverage exclusions changed.');
    A.PreSupport=A.PreSupport&~pre;A.PostSupport=A.PostSupport&~post;
    A.CoveragePolicy=string(Review.CoveragePolicy);
    A.PreAcquisitionExcludedPixels=nnz(pre);A.PostAcquisitionExcludedPixels=nnz(post);
end
