function cleanup=r06_lock(folder)
%R06_LOCK Single-filesystem advisory lock. NOT a distributed Box/Dropbox lock.
% A stale directory after a crash must be inspected/removed by the coordinator.
    parent=fileparts(folder);if exist(parent,'dir')~=7,mkdir(parent);end
    f=java.io.File(folder);
    assert(f.mkdir(),'r06:Locked', ...
        ['Workspace is locked: %s\nClose its other MATLAB session. If this is a stale ' ...
         'lock after a crash, remove ONLY this lock directory after checking.'],folder);
    cleanup=onCleanup(@() unlock(folder));
end
function unlock(p)
    if exist(p,'dir')==7,rmdir(p,'s');end
end
