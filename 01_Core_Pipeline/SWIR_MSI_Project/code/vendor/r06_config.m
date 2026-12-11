function cfg = r06_config(root)
%R06_CONFIG Coordinator settings. Freeze BEFORE the independent annotation pass.
% To change geometry/display settings after a study starts, use a new StudyID.
    cfg.AnalysisRoot=char(root);
    cfg.SubjectRoot=fullfile(root,'..','..','..','Subject Files','Saline Dorsal Injections');
    cfg.StoreRoot=fullfile(root,'roi06_annotations');
    subjectRoot=getenv('SWIR_SUBJECT_ROOT');
    if ~isempty(subjectRoot)
        cfg.SubjectRoot=subjectRoot;
    end
    storeRoot=getenv('SWIR_ROI06_STORE_ROOT');
    if ~isempty(storeRoot)
        cfg.StoreRoot=storeRoot;
    end
    cfg.StudyID='wheal5min_v1';
    cfg.SubjectNumbers=7:30;
    cfg.PostNumSet=6;
    cfg.ProtocolVersion='ROI06_v1';
    cfg.Demo=false;
    cfg.CaseCodeSeed=6106;
    cfg.RandomizeReaderOrder=true;
    cfg.GrayQuantiles=[0.005 0.995]; % whole finite image, never an ROI
    cfg.BufferMarginFraction=0.40; % added to fitted ellipse semi-axes
    cfg.RequireAutoBufferContainment=true; % edits may expand/correct, not erode this minimum
    cfg.NominalExtraGap=0;
    cfg.NominalWidth=0.80; % Euclidean distance OUTSIDE exact approved buffer, in r
    cfg.GapFractions=[0 0.10 0.25];
    cfg.WidthFractions=[0.40 0.60 0.80 1.00];
    cfg.HalfCentersDeg=0:45:315;
    cfg.MinRetainedFraction=0.90;
    cfg.MinLesionPixels=100;
    cfg.MinBackgroundPixels=300;
    cfg.MinBackgroundToLesionRatio=0.25;
    cfg.MaxCanvasPixels=20e6;
    cfg.MaxCoordinateMarginFactor=1;
    cfg.FigurePosition=[40 40 1550 950];
    cfg.nBoot=3000; cfg.BootstrapSeed=6106;
    % Optional shared acquisition support: ONLY validMask + Notes are loaded.
    % This is separate from roi05_inputs; reader-specific blood masks are not imported.
    cfg.SharedSupportDir=fullfile(root,'roi06_support');
    supportRoot=getenv('SWIR_ROI06_SUPPORT_ROOT');
    if ~isempty(supportRoot)
        cfg.SharedSupportDir=supportRoot;
    end
end
