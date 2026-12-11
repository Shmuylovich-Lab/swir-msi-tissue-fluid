function h = hash_file(path)
%HASH_FILE Streaming SHA-256 of file bytes, without invoking a shell.
fid=fopen(path,'rb');if fid<0,error('swir:MissingFile','Cannot read %s',path);end
clean=onCleanup(@()fclose(fid));
md=java.security.MessageDigest.getInstance('SHA-256');
while true
    bytes=fread(fid,1048576,'*uint8');if isempty(bytes),break;end
    md.update(typecast(bytes(:),'int8'));
end
h=lower(string(reshape(dec2hex(typecast(md.digest(),'uint8'),2).',1,[])));
end
