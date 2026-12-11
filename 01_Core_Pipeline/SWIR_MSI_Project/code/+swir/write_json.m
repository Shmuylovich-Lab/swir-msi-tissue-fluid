function write_json(path,value)
%WRITE_JSON Replace a working JSON file atomically; never used on locked files.
folder=fileparts(path); if ~isfolder(folder),mkdir(folder);end
body=jsonencode(value,'PrettyPrint',true);
tmp=string(tempname(folder))+".json";
fid=fopen(tmp,'w','n','UTF-8');
if fid<0,error('swir:Write','Cannot write %s',tmp);end
clean=onCleanup(@()fclose(fid));
bytes=unicode2native([body newline],'UTF-8');
fwrite(fid,bytes,'uint8'); clear clean
[ok,msg]=movefile(tmp,path,'f'); if ~ok,error('swir:Write','%s',msg);end
end
