function folder=export_06_roi(readerID,analysisRoot,allowPartial)
%EXPORT_06_ROI Frozen, self-contained annotation snapshot; source images unchanged.
% Exports only current-head FINAL or documented UNGRADABLE cases.
% Default requires the whole independent pass to be finished.
    if nargin<2||isempty(analysisRoot),analysisRoot=fileparts(mfilename('fullpath'));end
    if nargin<3,allowPartial=false;end
    addpath(genpath(fullfile(analysisRoot,'helper_functions')));cfg=r06_config(analysisRoot);
    if nargin<1||isempty(readerID)
        q=inputdlg('Reader ID to export:','ROI06 export',[1 60],{'reader01'});
        if isempty(q),folder='';return;end
        readerID=q{1};
    end
    st=r06_store('study',cfg);reader=r06_store('reader',cfg,st,readerID);
    folder=r06_export(cfg,st,reader,allowPartial);
end
