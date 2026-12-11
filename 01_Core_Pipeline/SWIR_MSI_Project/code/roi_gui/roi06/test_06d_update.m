function test_06d_update(graphicsSmokeTest)
%TEST_06D_UPDATE Synthetic compatibility/display tests; no participant data used.
    if nargin<1,graphicsSmokeTest=false;end
    root=fileparts(mfilename('fullpath'));check_06d_install(root);
    base=tempname;mkdir(base);clean=onCleanup(@()removeTest(base)); %#ok<NASGU>
    cfg=r06_config(root);cfg.StoreRoot=base;cfg.Demo=true;cfg.StudyID='ENCODED_06D_TEST';
    cfg.SubjectNumbers=[7 13];cfg.SharedSupportDir=fullfile(base,'support');
    st=r06_store('study',cfg);reader=r06_store('reader',cfg,st,'reader01');
    d=r06_loadcase(cfg,st,1);u=r06b_views(cfg,st,1,d);e=r06d_views(cfg,st,1,d);
    assert(isequal(size(e.RGB),size(d.SWIR))&&all(isfinite(e.RGB(:))));
    assert(~strcmp(e.Fingerprint,u.Fingerprint),'Encoded and unencoded added views must have distinct provenance.');
    rec=r06_record(st,reader,d);rec=r06b_record(rec,u);rec=r06d_record(rec,e);rec=r06c_record(rec);
    assert(~rec.EncodedView.EverShown&&~rec.EncodedView.Reviewed);
    rec.Wheal=r06_geom('ellipse',[330 235],[65 42],25);
    rec.AutoBuffer=r06_geom('autobuffer',rec.Wheal,d.ImageSize,cfg);rec.Buffer=rec.AutoBuffer;
    rec.BufferReviewed=true;rec.BloodReviewComplete=true;rec.ViewsReviewed=true;rec.Confidence='High';
    rec.BackgroundTools.Reviewed=true;rec.AdditionalView.EverShown=true;rec.AdditionalView.Reviewed=true;
    rec.EncodedView.EverShown=true;rec.EncodedView.Reviewed=true;rec.Status='final';
    saved=r06_store('save',cfg,st,reader,rec,d);assert(strcmp(saved.Status,'final'));
    if graphicsSmokeTest
        app=Roi06App(cfg,'graphics_reader');cleanupApp=onCleanup(@()delete(app)); %#ok<NASGU>
        original=app.Data.SWIR;xy=app.Record.Wheal.XY;
        app.UI.RGBMode.Value='encoded_stretched';app.changeRGB();
        assert(isequal(app.Data.SWIR,original)&&isequaln(app.Record.Wheal.XY,xy));
        assert(app.Record.EncodedView.EverShown);
    end
    fprintf('PASS: encoded display cache, record provenance, common annotation geometry, and final-save review requirement.\n');
end
function removeTest(p)
    if exist(p,'dir')==7,rmdir(p,'s');end
end
