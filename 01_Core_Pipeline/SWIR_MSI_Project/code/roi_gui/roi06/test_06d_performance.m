function test_06d_performance(root)
%TEST_06D_PERFORMANCE Synthetic cache equivalence/invalidation; no real data.
    if nargin<1||isempty(root),root=fileparts(mfilename('fullpath'));end
    check_06d_install(root);cfg=r06_config(root);
    base=tempname;mkdir(base);cleanup=onCleanup(@()removeTest(base)); %#ok<NASGU>
    cfg.StoreRoot=base;cfg.SharedSupportDir=fullfile(base,'support');
    cfg.StudyID='PERFORMANCE_06D_TEST';cfg.Demo=true;cfg.SubjectNumbers=[7 13];
    st=r06_store('study',cfg);reader=r06_store('reader',cfg,st,'reader01');
    data=r06_loadcase(cfg,st,1);rec=r06_record(st,reader,data);rec=r06c_record(rec);
    rec.Wheal=r06_geom('ellipse',[330 235],[65 42],25);
    rec.AutoBuffer=r06_geom('autobuffer',rec.Wheal,data.ImageSize,cfg);rec.Buffer=rec.AutoBuffer;
    [expectedM,expectedQ]=r06c_geom('evaluate',rec,data,cfg);
    [M,Q,cache,reused]=r06_ui_geometry([],rec,data,cfg);
    assert(~reused&&isequaln(M,expectedM)&&isequaln(Q,expectedQ));
    [M,Q,cache,reused]=r06_ui_geometry(cache,rec,data,cfg);
    assert(reused&&cache.Computations==1&&isequaln(M,expectedM)&&isequaln(Q,expectedQ));
    rec.RevisionID='technical_revision_change';rec.SavedUTC='technical_timestamp_change';
    rec.ParentRevisionID='technical_parent';rec=r06_event(rec,'test event','technical');
    rec.Masks=M;rec.GeometryQC=Q;
    [~,~,cache,reused]=r06_ui_geometry(cache,rec,data,cfg);assert(reused);
    rec.BufferReviewed=~rec.BufferReviewed;
    [M,Q,cache,reused]=r06_ui_geometry(cache,rec,data,cfg);
    [em,eq]=r06c_geom('evaluate',rec,data,cfg);
    assert(~reused&&isequaln(M,em)&&isequaln(Q,eq));
    region=struct('ID','test_light','Kind','illumination','Subtype','shadow', ...
        'Exclude',true,'Reason','synthetic test', ...
        'Shape',r06_geom('ellipse',[335 235],[15 10],0));
    rec.BackgroundTools.Regions=region;
    [M,Q,cache,reused]=r06_ui_geometry(cache,rec,data,cfg);
    [em,eq]=r06c_geom('evaluate',rec,data,cfg);
    assert(~reused&&isequaln(M,em)&&isequaln(Q,eq));
    assert(Q.LesionPixelsRemovedByIllumination>0);
    oldRec=rec;rec.BackgroundTools.Regions.Exclude=false;
    [M,Q,cache,reused]=r06_ui_geometry(cache,rec,data,cfg);
    [em,eq]=r06c_geom('evaluate',rec,data,cfg);
    assert(~reused&&isequaln(M,em)&&isequaln(Q,eq));
    assert(Q.LesionPixelsRemovedByIllumination==0);
    rec=oldRec; % Undo restores exclusion geometry and must invalidate the current entry.
    [M,Q,cache,reused]=r06_ui_geometry(cache,rec,data,cfg);
    [em,eq]=r06c_geom('evaluate',rec,data,cfg);
    assert(~reused&&isequaln(M,em)&&isequaln(Q,eq));
    data.Support(235,335)=false;
    [M,Q,cache,reused]=r06_ui_geometry(cache,rec,data,cfg);
    [em,eq]=r06c_geom('evaluate',rec,data,cfg);
    assert(~reused&&isequaln(M,em)&&isequaln(Q,eq));
    rec.Wheal=r06_geom('ellipse',[335 235],[65 42],25);
    [M,Q,cache,reused]=r06_ui_geometry(cache,rec,data,cfg);
    [em,eq]=r06c_geom('evaluate',rec,data,cfg);
    assert(~reused&&isequaln(M,em)&&isequaln(Q,eq));
    cfg.NominalWidth=cfg.NominalWidth+.01;
    [M,Q,cache,reused]=r06_ui_geometry(cache,rec,data,cfg);
    [em,eq]=r06c_geom('evaluate',rec,data,cfg);
    assert(~reused&&isequaln(M,em)&&isequaln(Q,eq));
    % GUI list cache updates current status. Explicit refresh scans other cases.
    % These method paths can be exercised through an optional GUI smoke test:
    % app=Roi06App(cfg,'graphics_reader'); app.refreshCases(true); delete(app);
    fprintf('PASS: cached UI masks/QC equal direct geometry; review, shape, region policy, undo, support, and configuration invalidate the cache.\n');
end
function removeTest(p)
    if exist(p,'dir')==7,rmdir(p,'s');end
end
