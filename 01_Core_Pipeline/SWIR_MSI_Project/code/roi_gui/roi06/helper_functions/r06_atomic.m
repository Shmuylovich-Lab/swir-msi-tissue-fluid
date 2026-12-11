function r06_atomic(path,payload)
%R06_ATOMIC Save a new MAT file via a same-directory temporary file. Never overwrite.
    assert(exist(path,'file')~=2,'r06:Exists','Refusing to overwrite %s',path);
    folder=fileparts(path);if exist(folder,'dir')~=7,mkdir(folder);end
    temp=fullfile(folder,['pending_' r06_uid() '.mat']);
    clean=onCleanup(@() removeTemp(temp));
    save(temp,'-struct','payload','-v7');
    assert(exist(path,'file')~=2,'r06:Exists','Destination appeared during save: %s',path);
    [ok,msg]=movefile(temp,path);assert(ok,'r06:Write','Save failed: %s',msg);
    clear clean
end
function removeTemp(p)
    if exist(p,'file')==2,delete(p);end
end
