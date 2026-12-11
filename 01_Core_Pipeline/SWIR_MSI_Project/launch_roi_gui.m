function fig = launch_roi_gui(projectRoot,runID,subject,readerID,mode)
%LAUNCH_ROI_GUI Review frozen annotations on the current pipeline images.
%   launch_roi_gui(root,runID,"subj_07","reader01") opens read-only masks.
%   ...,"amend" copies accepted geometry into a NEW revision workspace.
%   ...,"new" starts a separate new annotation on the current image grid.
% New revisions are saved under annotations/, never into frozen snapshots or
% the run's imported rois/. Their adoption requires a new source-manifest row
% and a new analysis run. DeltaE/BD are deliberately absent from the GUI.
    if nargin<5,mode="review";end
    if nargin<4,readerID="reader01";end
    if nargin<3,subject="subj_07";end
    startup_swir(projectRoot);
    Run=swir.read_run(projectRoot,runID);
    subject=string(subject);readerID=string(readerID);mode=string(mode);
    assert(ismember(mode,["review","amend","new"]),'swir:ROIGUIMode','Use review, amend or new.');
    assert(~isempty(regexp(char(readerID),'^[A-Za-z0-9_]+$','once'))&& ...
        ~isempty(regexp(char(subject),'^subj_[0-9]+$','once')), ...
        'swir:ROIIdentity','Use safe reader and subject IDs.');
    file=fullfile(Run.ProcessedRoot,'images',subject,'five_min.mat');
    assert(isfile(file),'swir:ROIMissingImages','Run processing before ROI review: %s',file);
    z=load(file,'P');P=z.P;Q=[];
    file=fullfile(Run.ProcessedRoot,'rois',readerID,subject+".mat");
    if isfile(file),z=load(file,'Q');Q=swir.roi_validate(z.Q,P,[]);end
    if mode=="amend"
        assert(~isempty(Q)&&isfield(Q,'AcceptedRecord')&&isfield(Q,'GeometryConfig'), ...
            'swir:ROIGeometryMissing', ...
            'Amend requires accepted geometry and its frozen protocol. Import a full snapshot or use mode new for a separate annotation.');
    end
    fig=swir_roi_review(Run,P,Q,readerID,mode);
end
