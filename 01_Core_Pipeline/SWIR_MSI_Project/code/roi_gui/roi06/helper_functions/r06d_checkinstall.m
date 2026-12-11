function release=r06d_checkinstall()
%R06D_CHECKINSTALL Read-only release/path consistency for encoded-view update.
    root=fileparts(fileparts(mfilename('fullpath')));
    p=fullfile(root,'release_06d.json');
    assert(exist(p,'file')==2,'r06d:Install','Missing release_06d.json. Merge the complete ROI06d update.');
    release=jsondecode(fileread(p));F=release.Files;
    for j=1:numel(F)
        expected=fullfile(root,F(j).Path);active=which(F(j).Function);
        assert(~isempty(active),'r06d:MissingHelper','Missing function %s. Expected %s',F(j).Function,expected);
        assert(strcmp(canonical(active),canonical(expected)),'r06d:ShadowedHelper', ...
            'Wrong active helper %s. Active: %s. Expected: %s. Run which %s -all.', ...
            F(j).Function,active,expected,F(j).Function);
        assert(strcmp(r06b_filehash(active),F(j).SHA256),'r06d:MixedInstall', ...
            'File %s is not the shipped 06d version. Merge ALL supplied files.',expected);
    end
end
function p=canonical(p)
    f=java.io.File(p);p=char(f.getCanonicalPath());
end
