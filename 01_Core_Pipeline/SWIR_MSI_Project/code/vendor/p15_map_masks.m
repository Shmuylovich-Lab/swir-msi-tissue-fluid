function pairs=p15_map_masks(A,T)
%P15_MAP_MASKS Move masks, never interpolate measured image intensities.
% Restrict paired post masks to baseline finite support mapped back to post.
% All losses are returned. Acquisition coverage, when reviewed, is part of support.
% No brightness threshold is used; genuinely dark tissue remains eligible.
    Rpost=imref2d(size(A.PostSupport));Rpre=imref2d(size(A.PreSupport));
    allowed=imwarp(A.PreSupport,invert(T),'nearest','OutputView',Rpost)&A.PostSupport;
    pairs=cell(4,1);
    for r=1:4
        m=A.PostMasks{r};L=m.LesionMask&allowed;B=m.BackgroundMask&allowed;
        preL=imwarp(L,T,'nearest','OutputView',Rpre)&A.PreSupport;
        preB=imwarp(B,T,'nearest','OutputView',Rpre)&A.PreSupport;
        assert(~any(L(:)&B(:))&&~any(preL(:)&preB(:)),'p15:TransferOverlap','Mapped lesion and background overlap.');
        pairs{r}=struct('PostLesion',L,'PostBackground',B,'PreLesion',logical(preL),'PreBackground',logical(preB), ...
            'VariantID',m.ID,'OriginalPostLesionPixels',nnz(m.LesionMask),'OriginalPostBackgroundPixels',nnz(m.BackgroundMask), ...
            'PairedPostLesionPixels',nnz(L),'PairedPostBackgroundPixels',nnz(B), ...
            'PreLesionPixels',nnz(preL),'PreBackgroundPixels',nnz(preB), ...
            'PostLesionRetainedFraction',nnz(L)/nnz(m.LesionMask), ...
            'PostBackgroundRetainedFraction',nnz(B)/nnz(m.BackgroundMask), ...
            'SupportPolicy',"paired anatomical masks restricted to shared finite and reviewed acquisition support; all losses audited");
    end
end
