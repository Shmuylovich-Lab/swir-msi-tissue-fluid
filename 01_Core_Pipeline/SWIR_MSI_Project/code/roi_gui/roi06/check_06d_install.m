function report=check_06d_install(root)
%CHECK_06D_INSTALL Read-only preflight. Does not write study/cache/annotations.
    if nargin<1||isempty(root),root=fileparts(mfilename('fullpath'));end
    addpath(fullfile(root,'helper_functions'),'-begin');
    p=fullfile(root,'release_06d.json');
    assert(exist(p,'file')==2,'r06d:Install','Missing release_06d.json in %s.',root);
    r=jsondecode(fileread(p));F=r.Files;rows=cell(numel(F),4);
    for j=1:numel(F)
        expected=fullfile(root,F(j).Path);active=which(F(j).Function);
        ok=~isempty(active)&&strcmp(localCanonical(active),localCanonical(expected));
        if ok,ok=strcmp(localHash(active),F(j).SHA256);end
        rows(j,:)={string(F(j).Function),string(expected),string(active),ok};
    end
    report=cell2table(rows,'VariableNames',{'Function','ExpectedPath','ActivePath','MatchesRelease'});
    good=logical(report.MatchesRelease);
    if ~all(good)
        disp(report(~good,:));
        error('r06d:MixedInstall', ...
            ['Incomplete/shadowed install. Merge all ROI06d files into the EXISTING analysis/helper folder, ' ...
             'then run clear classes; clear r06_store; rehash. No study files were changed.']);
    end
    r06d_checkinstall();cfg=r06_config(root);protocol=r06_store('protocol',cfg); %#ok<NASGU>
    fprintf('PASS: %d matching active ROI06d release functions; read-only protocol action works.\n',numel(F));
    fprintf('Study target: %s\nNo annotations, caches, or study files were written.\n',fullfile(cfg.StoreRoot,cfg.StudyID));
end
function p=localCanonical(p),f=java.io.File(p);p=char(f.getCanonicalPath());end
function s=localHash(p)
    fid=fopen(p,'rb');assert(fid>=0,'Cannot open %s',p);c=onCleanup(@()fclose(fid)); %#ok<NASGU>
    md=java.security.MessageDigest.getInstance('SHA-256');
    while ~feof(fid),b=fread(fid,1e6,'*uint8');if ~isempty(b),md.update(typecast(b,'int8'));end;end
    b=typecast(md.digest(),'uint8');s=lower(reshape(dec2hex(b,2).',1,[]));
end
