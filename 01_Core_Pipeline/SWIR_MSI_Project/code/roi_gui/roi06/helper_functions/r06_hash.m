function value=r06_hash(varargin)
%R06_HASH SHA-256 of numeric/logical arrays or UTF-8 text, with type/size headers.
% Requires MATLAB JVM; no external connection or command is made.
    assert(usejava('jvm'),'ROI06 requires the MATLAB JVM for hashes and file locks.');
    md=java.security.MessageDigest.getInstance('SHA-256');
    for j=1:nargin
        a=varargin{j};
        if isstring(a),a=char(a);end
        if ischar(a)
            h=unicode2native(['char:' mat2str(size(a)) ':'],'UTF-8');
            b=unicode2native(a(:).','UTF-8');
        elseif isnumeric(a)||islogical(a)
            assert(isreal(a),'Complex arrays are not supported.');
            h=unicode2native([class(a) ':' mat2str(size(a)) ':'],'UTF-8');
            if islogical(a),b=uint8(a(:));else,b=typecast(a(:),'uint8');end
        else
            error('r06:HashType','Hash input must be text or real numeric/logical data.');
        end
        md.update(typecast(uint8(h(:)),'int8'));
        b=uint8(b(:));
        for k=1:1000000:numel(b)
            md.update(typecast(b(k:min(k+999999,numel(b))),'int8'));
        end
    end
    bytes=typecast(md.digest(),'uint8');
    value=lower(reshape(dec2hex(bytes,2).',1,[]));
end
