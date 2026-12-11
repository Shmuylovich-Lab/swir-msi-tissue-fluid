function r06d_viewevent(reader,rec,view,action)
%R06D_VIEWEVENT Log encoded-view exposure without rewriting a finalized annotation.
    folder=fullfile(reader.Root,'view_events_06d',rec.CaseCode);
    if exist(folder,'dir')~=7,mkdir(folder);end
    event=struct('UTC',r06_now(),'ReaderID',reader.ID,'CaseCode',rec.CaseCode, ...
        'RevisionBeingViewed',rec.RevisionID,'Status',rec.Status, ...
        'BaseDisplayFingerprint',rec.DisplayFingerprint, ...
        'EncodedViewFingerprint',view.Fingerprint,'Action',action);
    r06_atomic(fullfile(folder,['event_' r06_uid() '.mat']),struct('Event',event));
end
