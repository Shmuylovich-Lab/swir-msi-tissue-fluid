function view=r06b_views(cfg,study,index,data)
%R06B_VIEWS Add a separate, immutable unencoded stretched RGB display cache.
% The original Data struct on disk and its DisplayFingerprint are NEVER changed.
    r06b_checkinstall();
    root=fullfile(study.Root,'display_extensions','ROI06b');
    folder=fullfile(root,'views');if exist(folder,'dir')~=7,mkdir(folder);end
    file=fullfile(folder,[data.CaseCode '.mat']);
    if exist(file,'file')==2
        q=load(file,'View');view=q.View;verify(view,data);return
    end
    guard=r06_lock(fullfile(folder,[data.CaseCode '_write.lock'])); %#ok<NASGU>
    if exist(file,'file')==2,q=load(file,'View');view=q.View;verify(view,data);return;end
    [audit,raw]=r06b_source(cfg,study,index,data);
    builders=struct();
    if cfg.Demo
        rgb=zeros(size(data.SWIR),'single');
        % Demo-only visual stretch; not used for patient data or outcome analysis.
        for ch=1:3
            I=double(data.SWIR(:,:,ch));v=sort(I(isfinite(I)));
            q=[.005 .995];p=1+(numel(v)-1)*q;
            lo=floor(p);hi=ceil(p);lim=v(lo).'+(v(hi).'-v(lo).').*(p-lo);
            if lim(2)>lim(1),rgb(:,:,ch)=single(max(0,min(1,(I-lim(1))/(lim(2)-lim(1)))));end
        end
        method='SYNTHETIC demo-only per-channel percentile stretch';
    else
        ct=defineAblationConditions();j=find(string(ct.ConditionName)=="Raw_SWIR_historicalStretch");
        assert(numel(j)==1,'r06b:Conditions','Missing Raw_SWIR_historicalStretch condition.');
        ix=ct.RGBChannelIndices(j,:);if iscell(ix),ix=ix{1};end
        assert(isequal(double(ix(:).'),[4 5 6])&&logical(ct.ApplyHistoricalStretch(j)), ...
            'r06b:Conditions','Second RGB view must be raw bands [4 5 6] with display stretch ON.');
        if ismember('InputStack',ct.Properties.VariableNames)
            assert(string(ct.InputStack(j))=="raw",'r06b:Conditions','Encoded stack is not allowed in this view.');
        end
        names={'renderPseudocolorHistoricalStyle','normalizeRGB01','defineAblationConditions'};
        for k=1:numel(names)
            hp=which(names{k});assert(~isempty(hp),'r06b:Dependency','Missing %s.',names{k});
            builders.(names{k})=r06_hash(fileread(hp));
        end
        % One common builder recipe for all subjects/readers, stored separately.
        rg=r06_lock(fullfile(root,'recipe_write.lock'));
        recipePath=fullfile(root,'rendering_recipe.mat');
        if exist(recipePath,'file')==2
            old=load(recipePath,'Builders');assert(isequaln(old.Builders,builders), ...
                'r06b:RecipeChanged','Extra-view rendering helpers changed during this extension.');
        else,r06_atomic(recipePath,struct('Builders',builders));end
        clear rg
        rgb=renderPseudocolorHistoricalStyle(raw,[4 5 6],data.RenderParams,true);
        rgb=normalizeRGB01(rgb);rgb(~isfinite(rgb))=0;rgb=single(rgb);
        method='Raw_SWIR_historicalStretch; rawStack [4 5 6]; frozen case RenderParams; no 850 subtraction';
    end
    assert(isequal(size(rgb),size(data.SWIR)),'r06b:ExtraGrid','Extra RGB grid differs; no resizing allowed.');
    assert(all(isfinite(rgb(:)))&&all(rgb(:)>=0&rgb(:)<=1),'r06b:ExtraRange','Extra RGB must be finite in [0,1].');
    view=struct('Version','ROI06b_unencoded_stretch_v1','CaseCode',data.CaseCode, ...
        'BaseProtocolDigest',data.ProtocolDigest,'BaseDisplayFingerprint',data.DisplayFingerprint, ...
        'RGB',rgb,'Fingerprint',r06_hash(data.DisplayFingerprint,rgb,'Raw_SWIR_historicalStretch'), ...
        'Method',method,'CreatedUTC',r06_now(),'SourceAudit',audit,'Builders',builders);
    r06_atomic(file,struct('View',view));
    verify(view,data);
end
function verify(v,data)
    assert(strcmp(v.CaseCode,data.CaseCode)&&strcmp(v.BaseProtocolDigest,data.ProtocolDigest)&& ...
        strcmp(v.BaseDisplayFingerprint,data.DisplayFingerprint), ...
        'r06b:ExtraBase','Additional view belongs to different base data/study.');
    assert(isequal(size(v.RGB),size(data.SWIR))&& ...
        strcmp(v.Fingerprint,r06_hash(data.DisplayFingerprint,v.RGB,'Raw_SWIR_historicalStretch')), ...
        'r06b:ExtraChanged','Additional view cache changed/corrupted. Original cache not overwritten.');
    assert(ismember(char(v.SourceAudit.Status), ...
        {'VERIFIED','VERIFIED_TIMEPOINT_PHOTO_MISSING','SYNTHETIC_DEMO'}), ...
        'r06b:Unaudited','The additional view has no successful source audit.');
end
