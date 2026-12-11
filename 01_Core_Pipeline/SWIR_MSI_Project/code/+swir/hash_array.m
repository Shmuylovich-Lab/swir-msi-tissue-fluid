function h = hash_array(A)
%HASH_ARRAY SHA-256 of class/shape + canonical little-endian column-major bytes.
assert((isnumeric(A)||islogical(A))&&isreal(A),'swir:Hash','Expected real numeric array.');
md=java.security.MessageDigest.getInstance('SHA-256');
header=char(string(class(A))+"|"+join(string(size(A)),",")+"|little-endian|");
hb=unicode2native(header,'UTF-8');md.update(typecast(hb(:),'int8'));
if islogical(A),bytes=uint8(A(:));else
    [~,~,endian]=computer;
    if endian=='B',A=swapbytes(A);end
    bytes=typecast(A(:),'uint8');
end
md.update(typecast(bytes(:),'int8'));
h=lower(string(reshape(dec2hex(typecast(md.digest(),'uint8'),2).',1,[])));
end
