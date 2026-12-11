function view=r06d_views(cfg,study,index,data)
%R06D_VIEWS Add immutable encoded + stretched SWIR RGB annotation view.
% This is DISPLAY ONLY. It does not change masks, exclusions, or measurements.
% The original display cache and ROI06b unencoded-stretched cache remain intact.
    r06d_checkinstall();
    root=fullfile(study.Root,'display_extensions','ROI06d');
    folder=fullfile(root,'views');if exist(folder,'dir')~=7,mkdir(folder);end
    file=fullfile(folder,[data.CaseCode '.mat']);
    if exist(file,'file')==2
        q=load(file,'View');view=q.View;verify(view,data);return
    end
    guard=r06_lock(fullfile(folder,[data.CaseCode '_write.lock'])); %#ok<NASGU>
    if exist(file,'file')==2,q=load(file,'View');view=q.View;verify(view,data);return;end

    [audit,~]=r06b_source(cfg,study,index,data); % re-verifies subject/timepoint/photo provenance
    builders=struct();
    if cfg.Demo
        % Synthetic display only. Deliberately distinct from the unencoded demo view.
        rgb=single(data.SWIR);
        rgb(:,:,1)=single(max(0,min(1,double(data.SWIR(:,:,1)).^0.8)));
        rgb(:,:,2)=single(max(0,min(1,1-double(data.SWIR(:,:,2)))));
        rgb(:,:,3)=single(max(0,min(1,double(data.SWIR(:,:,3)).^1.2)));
        method='SYNTHETIC demo-only encoded-style display';
        encodedFingerprint='SYNTHETIC';
    else
        q=loadSubjectTimepoint(char(data.SourceFolder));
        assert(isfield(q,'encodedStack')&&iscell(q.encodedStack)&&numel(q.encodedStack)>=6, ...
            'r06d:EncodedData','Selected timepoint does not contain the expected encodedStack.');
        enc=q.encodedStack;
        hh=cell(6,1);
        for k=1:6
            assert(isequal(size(enc{k}),data.ImageSize),'r06d:Grid', ...
                'Encoded band %d is not registered to the frozen annotation grid.',k);
            hh{k}=r06_hash(double(enc{k}));
        end
        encodedFingerprint=r06_hash(strjoin(hh,'|'));

        ct=defineAblationConditions();
        j=find(string(ct.ConditionName)=="Encoded_SWIR_historicalStretch");
        assert(numel(j)==1,'r06d:Conditions','Missing Encoded_SWIR_historicalStretch condition.');
        ix=ct.RGBChannelIndices(j,:);if iscell(ix),ix=ix{1};end
        assert(isequal(double(ix(:).'),[4 5 6])&&logical(ct.ApplyHistoricalStretch(j)), ...
            'r06d:Conditions','Encoded annotation view must use channels [4 5 6] with historical stretch ON.');
        if ismember('InputStack',ct.Properties.VariableNames)
            assert(string(ct.InputStack(j))=="encoded",'r06d:Conditions', ...
                'Encoded annotation view must use encodedStack.');
        end
        names={'renderPseudocolorHistoricalStyle','normalizeRGB01','defineAblationConditions','loadSubjectTimepoint'};
        for k=1:numel(names)
            hp=which(names{k});assert(~isempty(hp),'r06d:Dependency','Missing %s.',names{k});
            builders.(names{k})=r06_hash(fileread(hp));
        end
        rg=r06_lock(fullfile(root,'recipe_write.lock')); %#ok<NASGU>
        recipePath=fullfile(root,'rendering_recipe.mat');
        if exist(recipePath,'file')==2
            old=load(recipePath,'Builders');assert(isequaln(old.Builders,builders), ...
                'r06d:RecipeChanged','Encoded-view rendering helpers changed during this extension.');
        else
            r06_atomic(recipePath,struct('Builders',builders));
        end
        clear rg
        rgb=renderPseudocolorHistoricalStyle(enc,[4 5 6],data.RenderParams,true);
        rgb=normalizeRGB01(rgb);rgb(~isfinite(rgb))=0;rgb=single(rgb);
        method=['Encoded_SWIR_historicalStretch; encodedStack [4 5 6]; frozen case RenderParams; ' ...
            'same registered num_set; display-only annotation reference'];
    end
    assert(isequal(size(rgb),size(data.SWIR)),'r06d:ExtraGrid','Encoded RGB grid differs; no resizing allowed.');
    assert(all(isfinite(rgb(:)))&&all(rgb(:)>=0&rgb(:)<=1),'r06d:ExtraRange','Encoded RGB must be finite in [0,1].');
    view=struct('Version','ROI06d_encoded_stretch_v1','CaseCode',data.CaseCode, ...
        'BaseProtocolDigest',data.ProtocolDigest,'BaseDisplayFingerprint',data.DisplayFingerprint, ...
        'RGB',rgb,'EncodedFingerprint',encodedFingerprint, ...
        'Fingerprint',r06_hash(data.DisplayFingerprint,rgb,encodedFingerprint,'Encoded_SWIR_historicalStretch'), ...
        'Method',method,'CreatedUTC',r06_now(),'SourceAudit',audit,'Builders',builders);
    r06_atomic(file,struct('View',view));
    verify(view,data);
end

function verify(v,data)
    assert(strcmp(v.CaseCode,data.CaseCode)&&strcmp(v.BaseProtocolDigest,data.ProtocolDigest)&& ...
        strcmp(v.BaseDisplayFingerprint,data.DisplayFingerprint), ...
        'r06d:ExtraBase','Encoded view belongs to different base data/study.');
    assert(isequal(size(v.RGB),size(data.SWIR))&& ...
        strcmp(v.Fingerprint,r06_hash(data.DisplayFingerprint,v.RGB,v.EncodedFingerprint,'Encoded_SWIR_historicalStretch')), ...
        'r06d:ExtraChanged','Encoded view cache changed/corrupted. Original cache and annotations were not overwritten.');
    assert(ismember(char(v.SourceAudit.Status), ...
        {'VERIFIED','VERIFIED_TIMEPOINT_PHOTO_MISSING','SYNTHETIC_DEMO'}), ...
        'r06d:Unaudited','Encoded view has no successful same-timepoint source audit.');
end
