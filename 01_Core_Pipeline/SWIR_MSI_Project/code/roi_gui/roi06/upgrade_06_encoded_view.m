function report=upgrade_06_encoded_view(root)
%UPGRADE_06_ENCODED_VIEW Register encoded-view extension without rewriting existing work.
% CLOSE ALL ROI GUI sessions first.
    if nargin<1||isempty(root),root=fileparts(mfilename('fullpath'));end
    check_06d_install(root);cfg=r06_config(root);studyRoot=fullfile(cfg.StoreRoot,cfg.StudyID);
    p=fullfile(studyRoot,'study_06.mat');
    assert(exist(p,'file')==2,'r06d:NoStudy','Existing study not found. Keep your current StudyID/configuration.');
    locks=dir(fullfile(studyRoot,'**','*.lock'));
    assert(isempty(locks),'r06d:ActiveSession', ...
        'Close all GUI/coordinator sessions first. Inspect stale locks; never delete an active lock.');
    guard=r06_lock(fullfile(cfg.StoreRoot,[cfg.StudyID '_upgrade06d.lock'])); %#ok<NASGU>
    z=load(p,'Study');frozen=z.Study;current=r06_store('protocol',cfg);
    try,r06d_compat(frozen,current,studyRoot,false);
    catch ME
        if ~strcmp(ME.identifier,'r06d:UpgradeRequired'),rethrow(ME);end
    end
    before=r06b_inventory(studyRoot);
    backup=fullfile(root,'roi06_backups',[cfg.StudyID '_before06d_' r06_uid()]);mkdir(backup);
    [ok,msg]=copyfile(studyRoot,fullfile(backup,'study'));assert(ok,'r06d:Backup','Backup failed: %s',msg);
    copy=r06b_inventory(fullfile(backup,'study'),before.RelativePath);
    assert(isequaln(before,copy),'r06d:Backup','Backup hashes differ; extension not registered.');
    writetable(before,fullfile(backup,'original_files_sha256.csv'));
    r06d_compat(frozen,current,studyRoot,true);
    st=r06_store('study',cfg); %#ok<NASGU>
    after=r06b_inventory(studyRoot,before.RelativePath);
    same=before.Exists&after.Exists&before.SHA256==after.SHA256;
    report=table(before.RelativePath,same,'VariableNames',{'OriginalFile','Unchanged'});
    writetable(report,fullfile(backup,'post_upgrade_preservation.csv'));
    assert(all(same),'r06d:UnexpectedChange','An original file changed. Stop and inspect the verified backup.');
    fprintf('Verified backup:\n%s\n',backup);
    fprintf('Original files unchanged: %d.\n',height(report));
    fprintf('Resume launch_06_roi with the SAME reader ID. Existing finals remain final.\n');
    fprintf('The RGB selector now adds encoded + stretched SWIR; annotation masks remain common across all image constructions.\n');
end
