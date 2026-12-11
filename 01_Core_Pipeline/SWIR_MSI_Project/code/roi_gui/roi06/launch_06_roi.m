function app = launch_06_roi(readerID,analysisRoot)
%LAUNCH_06_ROI Independent reader annotation GUI. Example: launch_06_roi('reader01')
    if nargin<2||isempty(analysisRoot), analysisRoot=fileparts(mfilename('fullpath')); end
    addpath(genpath(fullfile(analysisRoot,'helper_functions')));
    if nargin<1||isempty(readerID)
        q=inputdlg({'Reader ID (letters, numbers, underscore; use the SAME ID to resume):'}, ...
            'ROI06 reader workspace',[1 72],{'reader01'});
        if isempty(q), app=[];return;end
        readerID=strtrim(q{1});
    end
    cfg=r06_config(analysisRoot);
    app=Roi06App(cfg,readerID);
    if nargout==0, clear app;end
end
