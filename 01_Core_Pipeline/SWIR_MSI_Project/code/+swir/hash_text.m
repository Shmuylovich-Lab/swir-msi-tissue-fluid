function h = hash_text(value)
%HASH_TEXT SHA-256 of UTF-8 text.
md=java.security.MessageDigest.getInstance('SHA-256');
bytes=unicode2native(char(value),'UTF-8');md.update(typecast(bytes(:),'int8'));
h=lower(string(reshape(dec2hex(typecast(md.digest(),'uint8'),2).',1,[])));
end
