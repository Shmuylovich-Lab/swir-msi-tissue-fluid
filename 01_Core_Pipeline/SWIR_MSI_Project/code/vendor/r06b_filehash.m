function digest=r06b_filehash(path)
%R06B_FILEHASH SHA-256 of exact file bytes, for nondestructive upgrade audits.
    fid=fopen(path,'rb');assert(fid>=0,'r06b:Read','Cannot read %s',path);
    clean=onCleanup(@()fclose(fid)); %#ok<NASGU>
    md=java.security.MessageDigest.getInstance('SHA-256');
    while true
        bytes=fread(fid,1048576,'*uint8');if isempty(bytes),break;end
        md.update(typecast(bytes(:),'int8'));
    end
    bytes=typecast(md.digest(),'uint8');
    digest=lower(reshape(dec2hex(bytes,2).',1,[]));
end
