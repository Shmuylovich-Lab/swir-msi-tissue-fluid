function varargout = swir_presentation_io_v1(action,varargin)
%SWIR_PRESENTATION_IO_V1 Small file helpers for the standalone export package.
% No project metadata, processing output, or locked table is modified.
switch string(action)
    case "read"
        path=string(varargin{1});
        assert(isfile(path),'swirExport:MissingFile','Required file not found: %s',char(path));
        varargout{1}=readtable(char(path),'FileType','text','Delimiter',',', ...
            'ReadVariableNames',true,'TextType','string','VariableNamingRule','preserve');
    case "number"
        x=varargin{1};
        if isnumeric(x)||islogical(x),x=double(x);else,x=str2double(string(x));end
        varargout{1}=x;
    case "sha256"
        path=string(varargin{1});fid=fopen(char(path),'rb');
        assert(fid>=0,'swirExport:Read','Cannot open: %s',char(path));
        cl=onCleanup(@()fclose(fid));
        md=java.security.MessageDigest.getInstance('SHA-256');
        while ~feof(fid)
            bytes=fread(fid,1024*1024,'*uint8');
            if ~isempty(bytes),md.update(typecast(bytes,'int8'));end
        end
        digest=typecast(md.digest(),'uint8');
        varargout{1}=string(lower(reshape(dec2hex(digest,2).',1,[])));
        clear cl
    case "json"
        path=string(varargin{1});value=varargin{2};
        fid=fopen(char(path),'w','n','UTF-8');
        assert(fid>=0,'swirExport:Write','Cannot write: %s',char(path));
        cl=onCleanup(@()fclose(fid));
        fprintf(fid,'%s\n',jsonencode(value,'PrettyPrint',true));clear cl
    case "newfolder"
        parent=string(varargin{1});label=string(varargin{2});requested=string(varargin{3});
        if strlength(requested)>0
            out=requested;
        else
            [~,token]=fileparts(tempname);
            out=fullfile(parent,label+"_"+string(datetime('now','Format','yyyyMMdd_HHmmss'))+"_"+string(token(end-7:end)));
        end
        assert(~isfile(out),'swirExport:Output','Output path is a file: %s',char(out));
        if isfolder(out)
            d=dir(char(out));d=d(~ismember({d.name},{'.','..'}));
            assert(isempty(d),'swirExport:OutputExists', ...
                'Choose a new or empty output directory: %s',char(out));
        else
            [ok,msg]=mkdir(char(out));assert(ok,'swirExport:Output','%s',msg);
        end
        varargout{1}=out;
    otherwise
        error('swirExport:Action','Unknown file-helper action: %s',char(string(action)));
end
end
