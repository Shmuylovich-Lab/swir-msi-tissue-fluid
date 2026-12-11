function app=demo_06_roi(readerID)
%DEMO_06_ROI Synthetic, non-patient demonstration. Isolated from the real study.
    root=fileparts(mfilename('fullpath'));addpath(genpath(fullfile(root,'helper_functions')));
    if nargin<1,readerID='demo_reader';end
    cfg=r06_config(root);cfg.Demo=true;cfg.StudyID='DEMO_ONLY';
    cfg.SubjectNumbers=[7 13 26];cfg.StoreRoot=fullfile(root,'roi06_demo');
    cfg.SharedSupportDir=fullfile(cfg.StoreRoot,'support');
    app=Roi06App(cfg,readerID);
    if nargout==0,clear app;end
end
