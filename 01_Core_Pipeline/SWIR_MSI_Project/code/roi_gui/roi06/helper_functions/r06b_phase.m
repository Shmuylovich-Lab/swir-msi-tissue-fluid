function m=r06b_phase(rec)
%R06B_PHASE Read-only phase classification, including records saved before update.
    m=struct('ViewSet',"original_four_views",'ExtraAvailable',false, ...
        'ExtraShown',false,'ExtraReviewed',false,'ExtraFingerprint',"");
    if isfield(rec,'AdditionalView')
        a=rec.AdditionalView;m.ExtraAvailable=logical(a.Available);
        m.ExtraShown=logical(a.EverShown);m.ExtraReviewed=logical(a.Reviewed);
        m.ExtraFingerprint=string(a.Fingerprint);
        if a.EverShown,m.ViewSet="original_plus_unencoded_stretch";
        else,m.ViewSet="extra_available_not_viewed";end
    end
end
