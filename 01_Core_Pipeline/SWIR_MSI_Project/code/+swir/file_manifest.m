function T = file_manifest(paths,base)
%FILE_MANIFEST Hash existing files with paths relative to a declared root.
paths=string(paths(:));base=string(base);paths=sort(unique(paths));
Path=strings(numel(paths),1);SHA256=Path;Bytes=zeros(numel(paths),1);
for k=1:numel(paths)
    if ~startsWith(paths(k),base+filesep),error('swir:ManifestPath','Path outside declared root: %s.',paths(k));end
    Path(k)=replace(extractAfter(paths(k),strlength(base)+1),filesep,"/");
    SHA256(k)=swir.hash_file(paths(k));d=dir(paths(k));Bytes(k)=d.bytes;
end
T=table(Path,SHA256,Bytes);
end
