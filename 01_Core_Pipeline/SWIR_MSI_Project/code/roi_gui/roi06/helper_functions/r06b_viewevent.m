function r06b_viewevent(reader,rec,view,action)
%R06B_VIEWEVENT Log exposure without rewriting a finalized annotation.
    folder=fullfile(reader.Root,'view_events_06b',rec.CaseCode);
    if exist(folder,'dir')~=7,mkdir(folder);end
    event=struct('UTC',r06_now(),'ReaderID',reader.ID,'CaseCode',rec.CaseCode, ...
        'RevisionBeingViewed',rec.RevisionID,'Status',rec.Status, ...
        'BaseDisplayFingerprint',rec.DisplayFingerprint, ...
        'AdditionalViewFingerprint',view.Fingerprint,'Action',action);
    r06_atomic(fullfile(folder,['event_' r06_uid() '.mat']),struct('Event',event));
end
