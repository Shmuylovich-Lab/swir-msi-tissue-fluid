function test_06e_view_layout()
%TEST_06E_VIEW_LAYOUT Synthetic layout/zoom/edit-object regression; no study files.
% Run from the existing analysis root after installing the single-view update.
    for selected=1:4
        p=r06e_view_layout([],'single',selected);
        assert(nnz(p.Visible)==1&&p.Visible(selected));
        assert(isequal(p.Rows{selected},[1 2])&&isequal(p.Columns{selected},[1 2]));
    end
    p=r06e_view_layout([],'multi',1);
    assert(all(p.Visible)&&isequal(p.Rows,{1,1,2,2})&&isequal(p.Columns,{1,2,1,2}));
    rejected=false;try,r06e_view_layout([],'unknown',1);catch,rejected=true;end;assert(rejected);
    rejected=false;try,r06e_view_layout([],'single',5);catch,rejected=true;end;assert(rejected);
    f=uifigure('Visible','off','Position',[50 50 1000 850]);cleanup=onCleanup(@()delete(f)); %#ok<NASGU>
    grid=uigridlayout(f,[2 2]);panels=gobjects(1,4);axesList=panels;images=panels;outlines=panels;
    rgb=reshape(linspace(0,1,40*50*3),40,50,3);
    for k=1:4
        panels(k)=uipanel(grid,'BorderType','none');inner=uigridlayout(panels(k),[1 1]);
        inner.Padding=[0 0 0 0];axesList(k)=uiaxes(inner);
        images(k)=imshow(rgb,'Parent',axesList(k));hold(axesList(k),'on');
        outlines(k)=plot(axesList(k),[10 30 30 10 10],[10 10 30 30 10],'r-');
    end
    linkaxes(axesList,'xy');xlim(axesList(1),[5 35]);ylim(axesList(1),[4 34]);
    limits=[axesList(1).XLim axesList(1).YLim];
    roi=drawellipse(axesList(3),'Center',[20 20],'SemiAxes',[6 9],'RotationAngle',15,'Deletable',false);
    center=roi.Center;semiaxes=roi.SemiAxes;angle=roi.RotationAngle;parent=roi.Parent;
    for cycle=1:3
        for selected=1:4
            r06e_view_layout(panels,'single',selected);drawnow;
            for k=1:4
                assert(strcmp(panels(k).Visible,onoff(k==selected)));
                assert(isgraphics(images(k))&&isequal(images(k).CData,rgb)&&isgraphics(outlines(k)));
                assert(max(abs([axesList(k).XLim axesList(k).YLim]-limits))<1e-10);
            end
            assert(isvalid(roi)&&roi.Parent==parent&&isequal(roi.Center,center)&& ...
                isequal(roi.SemiAxes,semiaxes)&&roi.RotationAngle==angle);
            r06e_view_layout(panels,'multi',selected);drawnow;
            for k=1:4
                assert(strcmp(panels(k).Visible,'on')&&panels(k).Layout.Row==ceil(k/2)&& ...
                    panels(k).Layout.Column==1+mod(k-1,2));
            end
        end
    end
    fprintf('PASS: four single views, restored grid, image/outline identity, linked zoom and active ROI geometry. No study files touched.\n');
end
function s=onoff(tf)
    if tf,s='on';else,s='off';end
end
