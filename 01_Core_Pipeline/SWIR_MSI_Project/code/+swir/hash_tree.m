function [h,T] = hash_tree(projectRoot,kind)
%HASH_TREE Stable fingerprints of active source or input metadata, not outputs.
projectRoot=swir.project(projectRoot); paths=strings(0,1);
if kind=="code"
    folders=[projectRoot,fullfile(projectRoot,'code'),fullfile(projectRoot,'guis')];
    for k=1:numel(folders)
        if k==1,d=dir(fullfile(folders(k),'*.m'));else,d=dir(fullfile(folders(k),'**','*.m'));end
        for j=1:numel(d)
            f=string(fullfile(d(j).folder,d(j).name));
            if ~contains(f,filesep+"legacy"+filesep),paths(end+1,1)=f;end %#ok<AGROW>
        end
    end
elseif kind=="metadata"
    d=dir(fullfile(projectRoot,'metadata','**','*'));
    for j=1:numel(d)
        if ~d(j).isdir,paths(end+1,1)=string(fullfile(d(j).folder,d(j).name));end %#ok<AGROW>
    end
else,error('swir:Hash','Unknown tree kind %s.',kind);end
paths=sort(unique(paths)); Path=extractAfter(paths,strlength(projectRoot)+1);
SHA256=strings(numel(paths),1);Bytes=zeros(numel(paths),1);
for k=1:numel(paths),SHA256(k)=swir.hash_file(paths(k));info=dir(paths(k));Bytes(k)=info.bytes;end
T=table(Path,SHA256,Bytes);
h=swir.hash_text(join(Path+"|"+SHA256,newline));
end
