function hash = figure2_file_sha256(path)
%FIGURE2_FILE_SHA256 Hash the actual source bytes when the JVM is available.
hash="";
if ~usejava('jvm'),return,end
fid=fopen(path,'rb');
assert(fid~=-1,'Figure2:Video','Could not open the source video: %s',path);
cleanup=onCleanup(@()fclose(fid)); %#ok<NASGU>
md=javaMethod('getInstance','java.security.MessageDigest','SHA-256');
while ~feof(fid)
    bytes=fread(fid,2^20,'*uint8');
    if ~isempty(bytes),md.update(typecast(bytes,'int8'));end
end
hash=string(lower(reshape(dec2hex(typecast(int8(md.digest()),'uint8'),2).',1,[])));
end
