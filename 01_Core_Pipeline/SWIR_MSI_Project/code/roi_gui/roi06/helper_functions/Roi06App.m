classdef Roi06App < handle
%ROI06APP Independent-reader multimodal wheal annotation. No numerical contrast.
% R2021b+ design using uifigure/UIAxes and Image Processing Toolbox ROI objects.
    properties
        Cfg; Study; Reader; Data=[]; Record=[];
        Fig; Ax=gobjects(1,4); UI=struct();
        CurrentIndex=1; ActiveROI=[]; ActiveKind=''; ActiveExclusion=0; ActiveRegion=0; ActiveAxis=1;
        ActiveListeners={}; ActiveOriginal=[]; History={}; Dirty=false; Busy=false; Synchronizing=false;
        SessionLock=[]; Closed=false;
        CaseLabels={}; CaseStatuses={}; GeometryCache=[];
    end
    methods
        function app=Roi06App(cfg,readerID)
            app.Cfg=cfg;
            assert(~verLessThan('matlab','9.11'),'r06:MATLAB','Use MATLAB R2021b or later.');
            required={'uifigure','uigridlayout','uiaxes','drawellipse','drawpolygon', ...
                'poly2mask','bwboundaries','bwdist','bwconncomp'};
            for k=1:numel(required),assert(~isempty(which(required{k})), ...
                    'r06:Dependency','Missing MATLAB function/toolbox: %s',required{k});end
            app.Study=r06_store('study',cfg);
            app.Reader=r06_store('reader',cfg,app.Study,char(readerID));
            app.SessionLock=r06_lock(fullfile(app.Reader.Root,'session.lock'));
            try
                app.buildUI();app.refreshCases();
                pick=1;
                for k=1:numel(app.Reader.Order)
                    idx=app.Reader.Order(k);
                    if ismember(app.CaseStatuses{k},{'not started','draft'}),pick=idx;break;end
                end
                app.loadCase(pick);
            catch ME
                delete(app);rethrow(ME);
            end
        end
        function delete(app)
            if app.Closed,return;end
            app.Closed=true;app.removeActive();
            if ~isempty(app.Fig)&&isgraphics(app.Fig),delete(app.Fig);end
            app.SessionLock=[];
        end
        function buildUI(app)
            screen=get(groot,'ScreenSize');pos=app.Cfg.FigurePosition;
            pos(3)=min(pos(3),screen(3)-60);pos(4)=min(pos(4),screen(4)-100);
            pos(1)=screen(1)+25;pos(2)=screen(2)+45;
            app.Fig=uifigure('Name',['ROI06d | ' app.Reader.ID ' | independent annotation'], ...
                'Position',pos,'Color',[.97 .97 .97], ...
                'CloseRequestFcn',@(~,~)app.closeRequest());
            root=uigridlayout(app.Fig,[1 2]);root.ColumnWidth={365,'1x'};
            root.Padding=[8 8 8 8];root.ColumnSpacing=8;
            left=uipanel(root,'Title','Reader workspace','FontSize',14,'FontWeight','bold');
            left.Layout.Column=1;
            lg=uigridlayout(left,[6 1]);lg.RowHeight={36,135,32,28,46,'1x'};lg.Padding=[8 8 8 8];
            lab=uilabel(lg,'Text',sprintf('Reader: %s  |  %s',app.Reader.ID,app.Cfg.StudyID), ...
                'FontWeight','bold','FontSize',12,'WordWrap','on');lab.Layout.Row=1;
            app.UI.Cases=uilistbox(lg,'Items',{'Loading...'},'ValueChangedFcn', ...
                @(~,~)app.caseSelected());app.UI.Cases.Layout.Row=2;
            nav=uigridlayout(lg,[1 2]);nav.Layout.Row=3;nav.Padding=[0 0 0 0];
            app.UI.Prev=uibutton(nav,'Text','Previous case','ButtonPushedFcn',@(~,~)app.navigate(-1));
            app.UI.Next=uibutton(nav,'Text','Next case','ButtonPushedFcn',@(~,~)app.navigate(1));
            app.UI.RefreshCases=uibutton(lg,'Text','Refresh case statuses', ...
                'ButtonPushedFcn',@(~,~)app.refreshCaseStatuses());app.UI.RefreshCases.Layout.Row=4;
            app.UI.State=uilabel(lg,'Text','Loading','WordWrap','on','FontWeight','bold');
            app.UI.State.Layout.Row=5;
            tabs=uitabgroup(lg);tabs.Layout.Row=6;
            drawTab=uitab(tabs,'Title','Draw');bgTab=uitab(tabs,'Title','Background');
            reviewTab=uitab(tabs,'Title','Review / save');
            helpTab=uitab(tabs,'Title','Protocol');
            d=uigridlayout(drawTab,[18 1]);d.RowHeight={25,30,30,34,34,34,34,34,34,28,30,34,85,34,34,30,28,30};
            d.Padding=[6 6 6 6];d.RowSpacing=5;d.Scrollable='on';
            app.label(d,1,'Draw/edit in this synchronized view:');
            app.UI.ActiveView=uidropdown(d,'Items',{'SWIR RGB (selected mapping)','iPhone photograph','540 nm','SWIR grayscale'}, ...
                'ItemsData',1:4,'Value',1,'ValueChangedFcn',@(src,~)app.changeDrawingView(src.Value));app.UI.ActiveView.Layout.Row=2;
            app.UI.Tool=uidropdown(d,'Items',{'Ellipse','Polygon'},'Value','Ellipse');app.UI.Tool.Layout.Row=3;
            app.UI.DrawWheal=app.button(d,4,'1  Draw / replace full wheal',@()app.beginEdit('wheal',false));
            app.UI.EditWheal=app.button(d,5,'Edit existing wheal',@()app.beginEdit('wheal',true));
            app.UI.Auto=app.button(d,6,'2  Regenerate automatic buffer',@()app.automaticBuffer());
            app.UI.EditBuffer=app.button(d,7,'Edit current buffer',@()app.beginEdit('buffer',true));
            app.UI.NewBuffer=app.button(d,8,'Draw replacement buffer (selected tool)',@()app.beginEdit('buffer',false));
            accept=uigridlayout(d,[1 2]);accept.Layout.Row=9;accept.Padding=[0 0 0 0];
            app.UI.Apply=uibutton(accept,'Text','APPLY edit','ButtonPushedFcn',@(~,~)app.applyEdit());
            app.UI.Cancel=uibutton(accept,'Text','Cancel edit','ButtonPushedFcn',@(~,~)app.cancelEdit());
            app.label(d,10,'3  Separate blood / object / support exclusions:');
            app.UI.Category=uidropdown(d,'Items',{'Blood spot','Foreign object','Acquisition-invalid'}, ...
                'ItemsData',{'blood','foreign_object','acquisition_invalid'},'Value','blood');app.UI.Category.Layout.Row=11;
            app.UI.AddEx=app.button(d,12,'Draw an exclusion (selected tool)',@()app.beginEdit('exclusion',false));
            app.UI.Exclusions=uilistbox(d,'Items',{'None'},'ItemsData',0,'Value',0);app.UI.Exclusions.Layout.Row=13;
            ee=uigridlayout(d,[1 2]);ee.Layout.Row=14;ee.Padding=[0 0 0 0];
            app.UI.EditEx=uibutton(ee,'Text','Edit exclusion','ButtonPushedFcn',@(~,~)app.beginEdit('exclusion',true));
            app.UI.DeleteEx=uibutton(ee,'Text','Delete exclusion','ButtonPushedFcn',@(~,~)app.deleteExclusion());
            app.UI.Undo=app.button(d,15,'Undo last accepted change',@()app.undo());
            app.UI.Reset=app.button(d,16,'Reset linked zoom',@()app.resetZoom());
            app.UI.Overlays=uicheckbox(d,'Text','Show annotation outlines','Value',true, ...
                'ValueChangedFcn',@(~,~)app.renderOverlays());app.UI.Overlays.Layout.Row=17;
            app.UI.Background=uicheckbox(d,'Text','Show fixed nominal background preview','Value',true, ...
                'ValueChangedFcn',@(~,~)app.renderOverlays());app.UI.Background.Layout.Row=18;

            % New region tools. Their settings are saved independently from the
            % original blood/object/acquisition-invalid exclusion list.
            bg=uigridlayout(bgTab,[19 1]);
            bg.RowHeight={56,28,30,30,34,52,34,50,34,110,34,34,34,34,30,30,30,34,60};
            bg.Padding=[6 6 6 6];bg.RowSpacing=5;bg.Scrollable='on';
            app.label(bg,1,'Use Ellipse/Polygon and drawing view from the Draw tab. APPLY commits each edit. No contrast outcomes are shown.');
            app.label(bg,2,'Illumination region:');
            app.UI.LightType=uidropdown(bg,'Items',{'Bright / glare','Shadow / shading','Other nonuniformity'}, ...
                'ItemsData',{'bright','shadow','nonuniform'},'Value','bright');app.UI.LightType.Layout.Row=3;
            app.UI.LightDecision=uidropdown(bg,'Items',{'Mark only - keep pixels','Exclude - judged unusable'}, ...
                'ItemsData',{'mark','exclude'},'Value','mark');app.UI.LightDecision.Layout.Row=4;
            app.UI.AddLight=app.button(bg,5,'Draw bright / shadow region',@()app.beginEdit('region_light',false));
            app.label(bg,6,'Reference inclusion may be a broad polygon. Target wheal/buffer and excluded pixels are removed automatically.');
            app.UI.AddReference=app.button(bg,7,'Draw independent reference background',@()app.beginEdit('region_reference',false));
            app.label(bg,8,'Other injection: draw its full affected area PLUS buffer. It is excluded from backgrounds, not from the target lesion.');
            app.UI.AddAffected=app.button(bg,9,'Draw other affected area + buffer',@()app.beginEdit('region_affected',false));
            app.UI.Regions=uilistbox(bg,'Items',{'None'},'ItemsData',0,'Value',0);app.UI.Regions.Layout.Row=10;
            re=uigridlayout(bg,[1 2]);re.Layout.Row=11;re.Padding=[0 0 0 0];
            app.UI.EditRegion=uibutton(re,'Text','Edit outline','ButtonPushedFcn',@(~,~)app.beginEdit('region_existing',true));
            app.UI.DeleteRegion=uibutton(re,'Text','Delete region','ButtonPushedFcn',@(~,~)app.deleteRegion());
            app.UI.RegionProperties=app.button(bg,12,'Edit decision / reason',@()app.regionProperties());
            aa=uigridlayout(bg,[1 2]);aa.Layout.Row=13;aa.Padding=[0 0 0 0];
            app.UI.ApplyRegion=uibutton(aa,'Text','APPLY edit','ButtonPushedFcn',@(~,~)app.applyEdit());
            app.UI.CancelRegion=uibutton(aa,'Text','Cancel edit','ButtonPushedFcn',@(~,~)app.cancelEdit());
            app.UI.UndoRegion=app.button(bg,14,'Undo last accepted change',@()app.undo());
            app.UI.ShowRegions=uicheckbox(bg,'Text','Show region outlines','Value',true, ...
                'ValueChangedFcn',@(~,~)app.renderOverlays());app.UI.ShowRegions.Layout.Row=15;
            app.UI.ShowReference=uicheckbox(bg,'Text','Show retained reference pixels boundary','Value',true, ...
                'ValueChangedFcn',@(~,~)app.renderOverlays());app.UI.ShowReference.Layout.Row=16;
            app.UI.RegionsReviewed=uicheckbox(bg,'Text','Region review complete (including none)', ...
                'ValueChangedFcn',@(~,~)app.metadataChanged());app.UI.RegionsReviewed.Layout.Row=17;
            app.UI.ReferenceCoverage=uicheckbox(bg,'Text','Limited reference coverage acknowledged', ...
                'ValueChangedFcn',@(~,~)app.metadataChanged());app.UI.ReferenceCoverage.Layout.Row=18;
            app.label(bg,19,'Mark-only changes no measurement pixels. All reference polygons are combined by union, never selected by the best contrast.');

            r=uigridlayout(reviewTab,[16 1]);r.RowHeight={28,32,34,34,34,34,34,40,40,28,70,28,85,34,34,75};
            r.Padding=[6 6 6 6];r.RowSpacing=5;r.Scrollable='on';
            app.label(r,1,'Boundary confidence:');
            app.UI.Confidence=uidropdown(r,'Items',{'Not rated','High','Moderate','Low'}, ...
                'ValueChangedFcn',@(~,~)app.metadataChanged());app.UI.Confidence.Layout.Row=2;
            app.UI.BufferReviewed=uicheckbox(r,'Text','Buffer reviewed (not selected for brightness)', ...
                'ValueChangedFcn',@(~,~)app.metadataChanged());app.UI.BufferReviewed.Layout.Row=3;
            app.UI.BloodReviewed=uicheckbox(r,'Text','Blood/object review complete, including none', ...
                'ValueChangedFcn',@(~,~)app.metadataChanged());app.UI.BloodReviewed.Layout.Row=4;
            app.UI.ViewsReviewed=uicheckbox(r,'Text','Original four reference views reviewed', ...
                'ValueChangedFcn',@(~,~)app.metadataChanged());app.UI.ViewsReviewed.Layout.Row=5;
            app.UI.ExtraReviewed=uicheckbox(r,'Text','Unencoded stretched SWIR RGB reviewed', ...
                'ValueChangedFcn',@(~,~)app.metadataChanged());app.UI.ExtraReviewed.Layout.Row=6;
            app.UI.EncodedReviewed=uicheckbox(r,'Text','Encoded + stretched SWIR RGB reviewed', ...
                'ValueChangedFcn',@(~,~)app.metadataChanged());app.UI.EncodedReviewed.Layout.Row=7;
            app.UI.Truncated=uicheckbox(r,'Text','Extent uncertain or potentially truncated', ...
                'ValueChangedFcn',@(~,~)app.metadataChanged());app.UI.Truncated.Layout.Row=8;
            app.UI.Coverage=uicheckbox(r,'Text','Limited background coverage acknowledged', ...
                'ValueChangedFcn',@(~,~)app.metadataChanged());app.UI.Coverage.Layout.Row=9;
            app.label(r,10,'Reason for manual buffer change (if any):');
            app.UI.BufferReason=uitextarea(r,'Value',{''},'ValueChangedFcn',@(~,~)app.metadataChanged());
            app.UI.BufferReason.Layout.Row=11;
            app.label(r,12,'Notes / boundary uncertainty:');
            app.UI.Notes=uitextarea(r,'Value',{''},'ValueChangedFcn',@(~,~)app.metadataChanged());app.UI.Notes.Layout.Row=13;
            sv=uigridlayout(r,[1 2]);sv.Layout.Row=14;sv.Padding=[0 0 0 0];
            app.UI.Save=uibutton(sv,'Text','Save draft','ButtonPushedFcn',@(~,~)app.saveAction('draft'));
            app.UI.Final=uibutton(sv,'Text','FINALIZE case','ButtonPushedFcn',@(~,~)app.saveAction('final'));
            other=uigridlayout(r,[1 2]);other.Layout.Row=15;other.Padding=[0 0 0 0];
            app.UI.Amend=uibutton(other,'Text','Amend final','ButtonPushedFcn',@(~,~)app.amend());
            app.UI.Ungradable=uibutton(other,'Text','Mark ungradable','ButtonPushedFcn',@(~,~)app.ungradable());
            app.UI.QC=uitextarea(r,'Editable','off','Value',{'Geometry checks appear here.'});app.UI.QC.Layout.Row=16;
            hg=uigridlayout(helpTab,[1 1]);
            uitextarea(hg,'Editable','off','FontSize',12,'Value',app.protocolText());

            right=uigridlayout(root,[5 1]);right.Layout.Column=2;right.RowHeight={28,34,34,'1x',46};right.Padding=[0 0 0 0];
            app.UI.CaseTitle=uilabel(right,'Text','Case','FontSize',14,'FontWeight','bold');app.UI.CaseTitle.Layout.Row=1;
            displayBar=uigridlayout(right,[1 4]);displayBar.Layout.Row=2;
            displayBar.ColumnWidth={45,155,130,'1x'};displayBar.Padding=[0 0 0 0];
            uilabel(displayBar,'Text','Layout:');
            app.UI.ViewLayout=uidropdown(displayBar,'Items',{'Multiview (2x2)','Single image'}, ...
                'ItemsData',{'multi','single'},'Value','multi', ...
                'ValueChangedFcn',@(~,~)app.changeViewLayout());
            uilabel(displayBar,'Text','Image / drawing view:');
            app.UI.FocusView=uidropdown(displayBar,'Items',app.UI.ActiveView.Items, ...
                'ItemsData',1:4,'Value',1,'ValueChangedFcn',@(src,~)app.changeDrawingView(src.Value));
            top=uigridlayout(right,[1 4]);top.Layout.Row=3;top.ColumnWidth={85,'1x',105,110};top.Padding=[0 0 0 0];
            uilabel(top,'Text','SWIR RGB view:');
            app.UI.RGBMode=uidropdown(top,'Items',{'Original - no stretch', ...
                'Unencoded - fixed historical stretch', ...
                'Encoded + stretched SWIR'}, ...
                'ItemsData',{'original','stretched','encoded_stretched'},'Value','original', ...
                'ValueChangedFcn',@(~,~)app.changeRGB());
            uilabel(top,'Text','Grayscale band:');
            app.UI.Band=uidropdown(top,'Items',{'1200 nm','1300 nm','1600 nm'},'ItemsData',[2 3 4], ...
                'Value',3,'ValueChangedFcn',@(~,~)app.changeBand());
            grid=uigridlayout(right,[2 2]);grid.Layout.Row=4;grid.Padding=[0 0 0 0];
            app.UI.ImagePanels=gobjects(1,4);
            for k=1:4
                app.UI.ImagePanels(k)=uipanel(grid,'BorderType','none');
                inner=uigridlayout(app.UI.ImagePanels(k),[1 1]);inner.Padding=[0 0 0 0];
                app.Ax(k)=uiaxes(inner,'Box','off');
                app.Ax(k).XTick=[];app.Ax(k).YTick=[];app.Ax(k).FontSize=12;
            end
            app.updateViewLayout();
            app.UI.Legend=uilabel(right,'Text', ...
                ['Red: full wheal | Gold: exclusion buffer | Magenta: blood | Orange: object | ' ...
                 'Gray: invalid | Purple: illumination (dashed=mark only) | Green: independent reference | Brown: other affected. Cyan: automatic background. No contrast outcomes.'], ...
                'WordWrap','on','FontSize',11);app.UI.Legend.Layout.Row=5;
            setappdata(app.Fig,'ROI06App',app);app.updateControls();
        end
        function label(~,parent,row,text)
            h=uilabel(parent,'Text',text,'WordWrap','on','FontSize',11);h.Layout.Row=row;
        end
        function h=button(~,parent,row,text,fn)
            h=uibutton(parent,'Text',text,'ButtonPushedFcn',@(~,~)fn());h.Layout.Row=row;
        end
        function refreshCases(app,forceDiskRefresh)
            if nargin<2,forceDiskRefresh=false;end
            data=app.Reader.Order;
            % The reader/session order is frozen. Scan other cases once, or only
            % when explicitly requested, rather than after every autosave.
            if forceDiskRefresh||numel(app.CaseLabels)~=numel(data)
                items=cell(1,numel(data));statuses=items;
                for k=1:numel(data)
                    code=app.Study.CaseCodes{data(k)};
                    rec=r06_store('latest',fullfile(app.Reader.Root,'cases',code));
                    status='not started';if ~isempty(rec),status=rec.Status;end
                    statuses{k}=status;
                    items{k}=sprintf('%s   |   %s',code,status);
                end
                app.CaseLabels=items;app.CaseStatuses=statuses;
            elseif ~isempty(app.Record)
                k=find(data==app.CurrentIndex,1);
                code=app.Study.CaseCodes{app.CurrentIndex};
                if ~isempty(k)&&strcmp(code,app.Record.CaseCode)
                    app.CaseStatuses{k}=app.Record.Status;
                    app.CaseLabels{k}=sprintf('%s   |   %s',code,app.Record.Status);
                end
            end
            app.Synchronizing=true;app.UI.Cases.ItemsData=[];
            app.UI.Cases.Items=app.CaseLabels;app.UI.Cases.ItemsData=data;
            app.UI.Cases.Value=app.CurrentIndex;app.Synchronizing=false;
        end
        function refreshCaseStatuses(app)
            if app.Busy,return;end
            try,app.refreshCases(true);catch ME,app.failure(ME);end
        end
        function [m,q]=evaluateGeometry(app,rec)
            if nargin<2,rec=app.Record;end
            [m,q,app.GeometryCache]=r06_ui_geometry(app.GeometryCache,rec,app.Data,app.Cfg);
        end
        function caseSelected(app)
            if app.Synchronizing,return;end
            next=app.UI.Cases.Value;
            if ~app.canLeave(),app.UI.Cases.Value=app.CurrentIndex;return;end
            app.loadCase(next);
        end
        function navigate(app,step)
            if ~app.canLeave(),return;end
            pos=find(app.Reader.Order==app.CurrentIndex);pos=max(1,min(numel(app.Reader.Order),pos+step));
            app.loadCase(app.Reader.Order(pos));
        end
        function ok=canLeave(app)
            ok=false;
            if app.Busy,return;end
            if app.hasActive(),app.alert('Apply or cancel the active drawing first.');return;end
            if app.Dirty
                try,app.persist('draft','save before navigation');catch ME,app.failure(ME);return;end
            end
            ok=true;
        end
        function loadCase(app,index)
            app.Busy=true;app.updateControls();drawnow;
            try
                d=r06_loadcase(app.Cfg,app.Study,index);
                rec=r06_store('latest',fullfile(app.Reader.Root,'cases',d.CaseCode));
                if isempty(rec),rec=r06_record(app.Study,app.Reader,d);end
                assert(strcmp(rec.DisplayFingerprint,d.DisplayFingerprint),'r06:DisplayChanged','Frozen display fingerprint mismatch.');
                d.AdditionalViewCache=r06b_views(app.Cfg,app.Study,index,d);
                rec=r06b_record(rec,d.AdditionalViewCache);
                d.EncodedViewCache=r06d_views(app.Cfg,app.Study,index,d);
                rec=r06d_record(rec,d.EncodedViewCache);
                rec=r06c_record(rec); % optional fields in memory; old revisions untouched
                app.Data=d;app.Record=rec;app.CurrentIndex=index;app.History={};app.Dirty=false;
                app.removeActive();app.showImages();app.syncMetadata();app.refreshCases();
                app.UI.CaseTitle.Text=sprintf('%s | num_set %02d | reader %s | photo source checked',d.CaseCode,d.PostNumSet,app.Reader.ID);
                if app.Cfg.Demo,app.UI.CaseTitle.Text=[app.UI.CaseTitle.Text ' | SYNTHETIC DEMO'];end
            catch ME
                app.failure(ME);
                app.Synchronizing=true;app.UI.Cases.Value=app.CurrentIndex;app.Synchronizing=false;
            end
            app.Busy=false;app.updateControls();app.renderOverlays();
        end
        function showImages(app)
            if isempty(app.Data),return;end
            app.UI.RGBMode.Value='original';
            ims={app.Data.SWIR,app.Data.Photo,app.Data.Gray{1},app.Data.Gray{app.UI.Band.Value}};
            names={sprintf('Unencoded SWIR RGB | original | num_set %02d',app.Data.PostNumSet), ...
                sprintf('iPhone | num_set %02d | registered source verified',app.Data.PostNumSet),'540 nm | fixed grayscale', ...
                sprintf('%d nm | fixed grayscale',app.Data.GrayBandsNm(app.UI.Band.Value))};
            if app.Cfg.Demo,names{2}='Synthetic demonstration photo';
            elseif ~app.Data.HasPhoto,names{2}=sprintf('iPhone | num_set %02d | missing; no substitute',app.Data.PostNumSet);end
            for k=1:4
                cla(app.Ax(k));
                imshow(ims{k},'Parent',app.Ax(k));hold(app.Ax(k),'on');
                app.Ax(k).XLimMode='manual';app.Ax(k).YLimMode='manual';
                title(app.Ax(k),names{k},'Interpreter','none','FontSize',12,'FontWeight','bold');
            end
            if ~app.Data.HasPhoto
                text(app.Ax(2),app.Data.ImageSize(2)/2,app.Data.ImageSize(1)/2, ...
                    {'iPhone unavailable','No spectral substitute shown'},'Color','w', ...
                    'HorizontalAlignment','center','FontSize',15,'Tag','r06_missing');
            end
            linkaxes(app.Ax,'xy');app.resetZoom();
        end
        function changeRGB(app)
            if isempty(app.Data)||app.Busy||app.hasActive(),return;end
            mode=app.UI.RGBMode.Value;
            try
                h=findobj(app.Ax(1),'Type','image');
                assert(~isempty(h),'r06d:UIImage','RGB image object not found.');
                switch mode
                    case 'original'
                        image=app.Data.SWIR;
                        label='Unencoded SWIR RGB | original';
                    case 'stretched'
                        v=app.Data.AdditionalViewCache;
                        image=v.RGB;
                        label='Unencoded SWIR RGB | fixed historical stretch';
                        r06b_viewevent(app.Reader,app.Record,v,['RGB mapping: ' mode]);
                        if ~app.Record.AdditionalView.EverShown
                            app.Record.AdditionalView.EverShown=true;
                            app.Record.AdditionalView.FirstShownUTC=r06_now();
                            app.Record=r06_event(app.Record,'additional unencoded RGB shown',v.Fingerprint);
                            if strcmp(app.Record.Status,'draft')
                                app.Dirty=true;app.persist('draft','first exposure to added unencoded RGB view');
                            end
                        end
                    case 'encoded_stretched'
                        v=app.Data.EncodedViewCache;
                        image=v.RGB;
                        label='Encoded SWIR RGB | fixed historical stretch';
                        r06d_viewevent(app.Reader,app.Record,v,['RGB mapping: ' mode]);
                        if ~app.Record.EncodedView.EverShown
                            app.Record.EncodedView.EverShown=true;
                            app.Record.EncodedView.FirstShownUTC=r06_now();
                            app.Record=r06_event(app.Record,'encoded stretched SWIR RGB shown',v.Fingerprint);
                            if strcmp(app.Record.Status,'draft')
                                app.Dirty=true;app.persist('draft','first exposure to encoded stretched SWIR RGB view');
                            end
                        end
                    otherwise
                        error('r06d:RGBMode','Unknown SWIR RGB view selection: %s',mode);
                end
                h=findobj(app.Ax(1),'Type','image');
                assert(~isempty(h),'r06d:UIImage','RGB image object not found.');
                h(1).CData=image;
                title(app.Ax(1),sprintf('%s | num_set %02d',label,app.Data.PostNumSet), ...
                    'Interpreter','none','FontSize',12,'FontWeight','bold');
                app.updateControls();
            catch ME
                app.UI.RGBMode.Value='original';h=findobj(app.Ax(1),'Type','image');
                if ~isempty(h),h(1).CData=app.Data.SWIR;end
                app.failure(ME);
            end
        end
        function changeBand(app)
            if isempty(app.Data),return;end
            h=findobj(app.Ax(4),'Type','image');
            if ~isempty(h),h(1).CData=app.Data.Gray{app.UI.Band.Value};end
            title(app.Ax(4),sprintf('%d nm | fixed grayscale',app.Data.GrayBandsNm(app.UI.Band.Value)), ...
                'Interpreter','none');
        end
        function changeViewLayout(app)
            if app.Busy,return;end
            app.updateViewLayout();app.updateControls();
        end
        function changeDrawingView(app,value)
            if app.Busy||app.hasActive(),return;end
            app.UI.ActiveView.Value=value;app.UI.FocusView.Value=value;
            app.ActiveAxis=value;app.updateViewLayout();app.updateControls();
        end
        function updateViewLayout(app)
            selected=app.UI.ActiveView.Value;
            if app.hasActive(),selected=app.ActiveAxis;end
            app.UI.ActiveView.Value=selected;app.UI.FocusView.Value=selected;
            % Reparent/recreate nothing: linked zoom and active edit objects survive.
            r06e_view_layout(app.UI.ImagePanels,app.UI.ViewLayout.Value,selected);
        end
        function resetZoom(app)
            if isempty(app.Data),return;end
            sz=app.Data.ImageSize;
            for k=1:4
                xlim(app.Ax(k),[.5 sz(2)+.5]);ylim(app.Ax(k),[.5 sz(1)+.5]);
            end
        end
        function tf=hasActive(app)
            tf=~isempty(app.ActiveROI)&&isvalid(app.ActiveROI);
        end
        function tf=editable(app)
            tf=~isempty(app.Record)&&strcmp(app.Record.Status,'draft')&&~app.Busy;
        end
        function beginEdit(app,kind,existing)
            if ~app.editable()||app.hasActive(),return;end
            app.pushHistory();old=[];ix=0;
            try
                switch kind
                    case 'wheal',old=app.Record.Wheal;
                    case 'buffer'
                        assert(~strcmp(app.Record.Wheal.Type,'none'),'Draw the full wheal first.');old=app.Record.Buffer;
                    case 'exclusion'
                        if existing
                            ix=app.UI.Exclusions.Value;assert(ix>0,'Select an exclusion first.');old=app.Record.Exclusions(ix).Shape;
                        end
                    case {'region_light','region_reference','region_affected'}
                        assert(~strcmp(app.Record.Wheal.Type,'none'),'Draw the full target wheal first.');
                    case 'region_existing'
                        ix=app.UI.Regions.Value;assert(ix>0,'Select a region in the Background tab first.');
                        e=app.Record.BackgroundTools.Regions(ix);old=e.Shape;
                        switch e.Kind
                            case 'illumination',kind='region_light';
                            case 'reference',kind='region_reference';
                            otherwise,kind='region_affected';
                        end
                end
                if existing,assert(~isempty(old)&&~strcmp(old.Type,'none'),'There is no existing outline to edit.');end
                app.ActiveOriginal=[];if existing,app.ActiveOriginal=old;end
                app.ActiveKind=kind;app.ActiveExclusion=0;app.ActiveRegion=0;
                if startsWith(kind,'region_'),app.ActiveRegion=ix;else,app.ActiveExclusion=ix;end
                app.ActiveAxis=app.UI.ActiveView.Value;
                assert(app.ActiveAxis~=2||app.Data.HasPhoto,'The iPhone view is unavailable; select another drawing view.');
                ax=app.Ax(app.ActiveAxis);col=app.color(kind);
                args={'Color',col,'FaceAlpha',0.01,'LineWidth',2,'Deletable',false,'DrawingArea','unlimited'};
                app.Busy=true;app.updateControls();
                if existing
                    if strcmp(old.Type,'ellipse')
                        roi=drawellipse(ax,'Center',old.Center,'SemiAxes',old.SemiAxes, ...
                            'RotationAngle',old.RotationAngle,args{:});
                    else,roi=drawpolygon(ax,'Position',old.XY,args{:});end
                elseif strcmp(app.UI.Tool.Value,'Ellipse')
                    roi=drawellipse(ax,args{:});
                else,roi=drawpolygon(ax,args{:});end
                app.ActiveROI=roi;app.Busy=false;
                assert(~isempty(roi)&&isvalid(roi),'Drawing cancelled.');
                r06_geom('fromroi',roi); % validate a completed initial shape
                app.ActiveListeners={addlistener(roi,'MovingROI',@(~,~)app.renderOverlays()), ...
                    addlistener(roi,'ROIMoved',@(~,~)app.renderOverlays())};
                app.updateControls();app.renderOverlays();
            catch ME
                app.Busy=false;app.removeActive();app.updateControls();app.failure(ME);
            end
        end
        function applyEdit(app)
            if ~app.hasActive(),return;end
            try
                sh=r06_geom('fromroi',app.ActiveROI);
                if ~isempty(app.ActiveOriginal)&&app.sameShape(sh,app.ActiveOriginal)
                    app.cancelEdit();return % do not rerasterize an unchanged accepted ellipse
                end
                rec=app.Record;
                if strcmp(app.ActiveKind,'wheal')
                    rec.Wheal=sh;rec.AutoBuffer=r06_geom('autobuffer',sh,app.Data.ImageSize,app.Cfg);
                    if strcmp(rec.BufferMode,'automatic')||strcmp(rec.Buffer.Type,'none'),rec.Buffer=rec.AutoBuffer;end
                    rec.BufferReviewed=false;rec.BloodReviewComplete=false;rec.ViewsReviewed=false;
                    rec.Confidence='Not rated';
                    rec.AdditionalView.Reviewed=false;rec.AdditionalView.ReviewedUTC='';
                    rec.EncodedView.Reviewed=false;rec.EncodedView.ReviewedUTC='';
                    rec.BackgroundTools.Reviewed=false;
                elseif strcmp(app.ActiveKind,'buffer')
                    rec.Buffer=sh;rec.BufferMode='manual';rec.BufferReviewed=false;
                    rec.BackgroundTools.Reviewed=false;
                elseif startsWith(app.ActiveKind,'region_')
                    ix=app.ActiveRegion;prior='';
                    if ix>0,prior=rec.BackgroundTools.Regions(ix).Reason;end
                    if strcmp(app.ActiveKind,'region_light')
                        message='Why mark/exclude this illumination region? State the evidence; brightness alone is not invalidity.';
                    elseif strcmp(app.ActiveKind,'region_reference')
                        message='Why use this reference area? Confirm it is outside all known injection influence; no contrast-based selection.';
                    else
                        message='Describe the other injection/affected area and its uncertainty buffer. Record injection timing if known.';
                    end
                    q=inputdlg({message},'Region rationale',[3 75],{prior});
                    if isempty(q)||isempty(strtrim(q{1})),return;end
                    if ix>0
                        rec.BackgroundTools.Regions(ix).Shape=sh;
                        rec.BackgroundTools.Regions(ix).Reason=q{1};
                    else
                        switch app.ActiveKind
                            case 'region_light'
                                kind='illumination';subtype=app.UI.LightType.Value;
                                exclude=strcmp(app.UI.LightDecision.Value,'exclude');
                            case 'region_reference'
                                kind='reference';subtype='uninjected_reference';exclude=false;
                            otherwise
                                kind='other_affected';subtype='other_injection_or_affected';exclude=true;
                        end
                        e=struct('ID',r06_uid(),'Kind',kind,'Subtype',subtype, ...
                            'Exclude',logical(exclude),'Reason',q{1},'Shape',sh);
                        rec.BackgroundTools.Regions(end+1)=e;
                    end
                    rec.BackgroundTools.Reviewed=false;
                else
                    q=inputdlg({'Reason/source for this exclusion (do not exclude ordinary hair or vessels):'}, ...
                        'Exclusion provenance',[3 70],{''});
                    if isempty(q)||isempty(strtrim(q{1})),return;end
                    ix=app.ActiveExclusion;
                    if ix==0
                        e=struct('ID',r06_uid(),'Category',app.UI.Category.Value,'Reason',q{1},'Shape',sh);
                        rec.Exclusions(end+1)=e;
                    else
                        rec.Exclusions(ix).Shape=sh;rec.Exclusions(ix).Reason=q{1};
                    end
                    rec.BloodReviewComplete=false;rec.BackgroundTools.Reviewed=false;
                end
                % Reject impossible drawing dimensions immediately; other QC is advisory until final.
                app.evaluateGeometry(rec);
                kind=app.ActiveKind;
                details=sprintf('%s; tool=%s; view=%d; grayscale=%d nm', ...
                    kind,sh.Type,app.ActiveAxis,app.Data.GrayBandsNm(app.UI.Band.Value));
                details=[details '; RGB mapping=' app.UI.RGBMode.Value];
                app.Record=rec;app.removeActive();
                app.Dirty=true;app.Record=r06_event(app.Record,'apply drawing',details);
                app.syncMetadata();app.renderOverlays();app.persist('draft',['applied ' kind]);
            catch ME,app.failure(ME);end
            app.updateControls();
        end
        function cancelEdit(app)
            app.removeActive();app.renderOverlays();app.updateControls();
        end
        function removeActive(app)
            app.ActiveListeners={};
            if ~isempty(app.ActiveROI)&&isvalid(app.ActiveROI),delete(app.ActiveROI);end
            app.ActiveROI=[];app.ActiveKind='';app.ActiveExclusion=0;app.ActiveRegion=0;app.ActiveOriginal=[];
        end
        function automaticBuffer(app)
            if ~app.editable()||app.hasActive(),return;end
            try
                app.pushHistory();a=r06_geom('autobuffer',app.Record.Wheal,app.Data.ImageSize,app.Cfg);
                app.Record.AutoBuffer=a;app.Record.Buffer=a;app.Record.BufferMode='automatic';
                app.Record.BufferReason='';app.Record.BufferReviewed=false;app.Record.BackgroundTools.Reviewed=false;app.Dirty=true;
                app.syncMetadata();app.renderOverlays();app.persist('draft','regenerate automatic buffer');
            catch ME,app.failure(ME);end
        end
        function deleteExclusion(app)
            if ~app.editable()||app.hasActive(),return;end
            ix=app.UI.Exclusions.Value;if ix==0,return;end
            answer=uiconfirm(app.Fig,'Delete this exclusion from the current draft? Earlier revisions remain.', ...
                'Delete exclusion','Options',{'Delete','Cancel'},'DefaultOption',2,'CancelOption',2);
            if ~strcmp(answer,'Delete'),return;end
            app.pushHistory();app.Record.Exclusions(ix)=[];app.Record.BloodReviewComplete=false;app.Record.BackgroundTools.Reviewed=false;
            app.Dirty=true;app.syncMetadata();app.renderOverlays();app.saveAction('draft');
        end
        function deleteRegion(app)
            if ~app.editable()||app.hasActive(),return;end
            ix=app.UI.Regions.Value;if ix==0,return;end
            a=uiconfirm(app.Fig,'Remove this region from the draft? Earlier revisions remain.', ...
                'Delete region','Options',{'Delete','Cancel'},'DefaultOption',2,'CancelOption',2);
            if ~strcmp(a,'Delete'),return;end
            app.pushHistory();app.Record.BackgroundTools.Regions(ix)=[];
            app.Record.BackgroundTools.Reviewed=false;app.Dirty=true;
            app.syncMetadata();app.renderOverlays();app.saveAction('draft');
        end
        function regionProperties(app)
            if ~app.editable()||app.hasActive(),return;end
            ix=app.UI.Regions.Value;if ix==0,return;end
            e=app.Record.BackgroundTools.Regions(ix);
            if strcmp(e.Kind,'illumination')
                decision=uiconfirm(app.Fig,'How should this illumination region affect measurements?', ...
                    'Illumination decision','Options',{'Mark only','Exclude unusable','Cancel'}, ...
                    'DefaultOption',3,'CancelOption',3);
                if strcmp(decision,'Cancel'),return;end
                e.Exclude=strcmp(decision,'Exclude unusable');
            end
            q=inputdlg({'Reason / anatomical or acquisition evidence (no outcome-guided selection):'}, ...
                'Region provenance',[3 75],{e.Reason});
            if isempty(q)||isempty(strtrim(q{1})),return;end
            e.Reason=q{1};app.pushHistory();app.Record.BackgroundTools.Regions(ix)=e;
            app.Record.BackgroundTools.Reviewed=false;app.Dirty=true;
            app.Record=r06_event(app.Record,'region decision/reason changed',e.ID);
            app.syncMetadata();app.renderOverlays();
            try,app.persist('draft','region metadata changed');catch ME,app.failure(ME);end
        end
        function pushHistory(app)
            if isempty(app.Record),return;end
            rec=app.Record;
            for f={'Masks','GeometryQC'},if isfield(rec,f{1}),rec=rmfield(rec,f{1});end;end
            app.History{end+1}=rec;if numel(app.History)>30,app.History(1)=[];end
        end
        function undo(app)
            if ~app.editable()||app.hasActive()||isempty(app.History),return;end
            rec=app.History{end};app.History(end)=[];
            rec.RevisionID=app.Record.RevisionID;rec.ParentRevisionID=app.Record.ParentRevisionID;
            rec.Events=app.Record.Events;rec.AdditionalView=app.Record.AdditionalView;
            rec.EncodedView=app.Record.EncodedView;rec.Status='draft';app.Record=rec;app.Dirty=true;
            app.syncMetadata();app.renderOverlays();
            try,app.persist('draft','undo accepted change');catch ME,app.failure(ME);end
        end
        function metadataChanged(app)
            if app.Synchronizing||~app.editable()||app.hasActive(),return;end
            app.captureMetadata();app.Dirty=true;
            try,app.persist('draft','review metadata changed');catch ME,app.failure(ME);end
        end
        function captureMetadata(app)
            if app.UI.ExtraReviewed.Value && ~app.Record.AdditionalView.Reviewed
                assert(app.Record.AdditionalView.EverShown,'r06b:ViewReview','Open the second RGB view before confirming review.');
                app.Record.AdditionalView.ReviewedUTC=r06_now();
            end
            app.Record.AdditionalView.Reviewed=app.UI.ExtraReviewed.Value;
            if app.UI.EncodedReviewed.Value && ~app.Record.EncodedView.Reviewed
                assert(app.Record.EncodedView.EverShown,'r06d:ViewReview', ...
                    'Open the encoded + stretched SWIR RGB view before confirming review.');
                app.Record.EncodedView.ReviewedUTC=r06_now();
            end
            app.Record.EncodedView.Reviewed=app.UI.EncodedReviewed.Value;
            app.Record.Confidence=app.UI.Confidence.Value;
            app.Record.BufferReviewed=app.UI.BufferReviewed.Value;
            app.Record.BloodReviewComplete=app.UI.BloodReviewed.Value;
            app.Record.ViewsReviewed=app.UI.ViewsReviewed.Value;
            app.Record.ExtentTruncated=app.UI.Truncated.Value;
            app.Record.CoverageAcknowledged=app.UI.Coverage.Value;
            app.Record.BufferReason=char(strjoin(string(app.UI.BufferReason.Value),newline));
            app.Record.Notes=char(strjoin(string(app.UI.Notes.Value),newline));
            if app.UI.RegionsReviewed.Value && ~app.Record.BackgroundTools.Reviewed
                app.Record.BackgroundTools.ReviewedUTC=r06_now();
            end
            app.Record.BackgroundTools.Reviewed=app.UI.RegionsReviewed.Value;
            app.Record.BackgroundTools.CoverageAcknowledged=app.UI.ReferenceCoverage.Value;
        end
        function syncMetadata(app)
            if isempty(app.Record),return;end
            app.Synchronizing=true;
            app.UI.ExtraReviewed.Value=app.Record.AdditionalView.Reviewed;
            app.UI.EncodedReviewed.Value=app.Record.EncodedView.Reviewed;
            app.UI.Confidence.Value=app.Record.Confidence;app.UI.BufferReviewed.Value=app.Record.BufferReviewed;
            app.UI.BloodReviewed.Value=app.Record.BloodReviewComplete;app.UI.ViewsReviewed.Value=app.Record.ViewsReviewed;
            app.UI.Truncated.Value=app.Record.ExtentTruncated;app.UI.Coverage.Value=app.Record.CoverageAcknowledged;
            app.UI.BufferReason.Value=cellstr(string(app.Record.BufferReason));
            app.UI.Notes.Value=cellstr(string(app.Record.Notes));
            app.UI.RegionsReviewed.Value=app.Record.BackgroundTools.Reviewed;
            app.UI.ReferenceCoverage.Value=app.Record.BackgroundTools.CoverageAcknowledged;
            app.UI.Regions.ItemsData=[];
            rr=app.Record.BackgroundTools.Regions;
            if isempty(rr)
                app.UI.Regions.Items={'None'};app.UI.Regions.ItemsData=0;app.UI.Regions.Value=0;
            else
                list=cell(1,numel(rr));
                for j=1:numel(rr)
                    decision='inclusion';
                    if strcmp(rr(j).Kind,'illumination')
                        decision='mark only';if rr(j).Exclude,decision='EXCLUDE';end
                    elseif strcmp(rr(j).Kind,'other_affected'),decision='background exclusion';end
                    list{j}=sprintf('%d | %s | %s',j,rr(j).Subtype,decision);
                end
                app.UI.Regions.Items=list;app.UI.Regions.ItemsData=1:numel(rr);app.UI.Regions.Value=1;
            end
            app.UI.Exclusions.ItemsData=[];
            if isempty(app.Record.Exclusions)
                app.UI.Exclusions.Items={'None'};app.UI.Exclusions.ItemsData=0;app.UI.Exclusions.Value=0;
            else
                items=arrayfun(@(j)sprintf('%d | %s',j,app.Record.Exclusions(j).Category), ...
                    1:numel(app.Record.Exclusions),'UniformOutput',false);
                app.UI.Exclusions.Items=items;app.UI.Exclusions.ItemsData=1:numel(items);app.UI.Exclusions.Value=1;
            end
            app.Synchronizing=false;app.updateControls();
        end
        function persist(app,status,action)
            rec=app.Record;rec.Status=status;rec=r06_event(rec,action,status);
            app.Record=r06_store('save',app.Cfg,app.Study,app.Reader,rec,app.Data);
            app.Dirty=false;app.refreshCases();app.updateControls();
        end
        function saveAction(app,status)
            if ~app.editable()||app.hasActive(),return;end
            try
                app.captureMetadata();
                if strcmp(status,'final')
                    assert(app.Record.AdditionalView.EverShown && app.Record.AdditionalView.Reviewed, ...
                        'r06b:ReviewRequired','Open the added unencoded stretched RGB and confirm its review before this new final revision.');
                    assert(app.Record.EncodedView.EverShown && app.Record.EncodedView.Reviewed, ...
                        'r06d:ReviewRequired','Open the encoded + stretched SWIR RGB and confirm its review before this new final revision.');
                    [~,q]=app.evaluateGeometry(app.Record);
                    assert(isempty(q.Errors),'r06:FinalQC','Before finalizing:\n%s',strjoin(q.Errors,newline));
                    answer=uiconfirm(app.Fig,'Finalize this independent annotation? Later changes require a reason and a new revision.', ...
                        'Finalize','Options',{'Finalize','Cancel'},'DefaultOption',2,'CancelOption',2);
                    if ~strcmp(answer,'Finalize'),return;end
                end
                app.persist(status,['save ' status]);
            catch ME,app.failure(ME);end
        end
        function amend(app)
            if isempty(app.Record)||strcmp(app.Record.Status,'draft')||app.hasActive(),return;end
            q=inputdlg({'Reason for reopening a finalized/ungradable case:'},'Amend annotation',[3 70],{''});
            if isempty(q)||isempty(strtrim(q{1})),return;end
            app.Record.AmendmentReason=q{1};app.Record.Status='draft';app.Dirty=true;
            try,app.persist('draft','reopen with amendment reason');catch ME,app.failure(ME);end
        end
        function ungradable(app)
            if ~app.editable()||app.hasActive(),return;end
            q=inputdlg({'Why can the apparent wheal not be outlined reliably? Case remains in the denominator:'}, ...
                'Ungradable case',[3 75],{''});
            if isempty(q)||isempty(strtrim(q{1})),return;end
            app.captureMetadata();app.Record.UngradableReason=q{1};
            try,app.persist('ungradable','document ungradable case');catch ME,app.failure(ME);end
        end
        function renderOverlays(app)
            if isempty(app.Record)||isempty(app.Data)||~isgraphics(app.Fig),return;end
            for k=1:4,delete(findobj(app.Ax(k),'Tag','r06_overlay'));end
            if ~app.UI.Overlays.Value,return;end
            rec=app.Record;
            if app.hasActive()
                try
                    sh=r06_geom('fromroi',app.ActiveROI);
                    if strcmp(app.ActiveKind,'wheal'),rec.Wheal=sh;
                    elseif strcmp(app.ActiveKind,'buffer'),rec.Buffer=sh;end
                catch
                    % During the initial gesture an incomplete ROI has no valid polygon yet.
                end
            end
            for k=1:4
                app.drawShape(app.Ax(k),rec.Wheal,app.color('wheal'),'-');
                app.drawShape(app.Ax(k),rec.Buffer,app.color('buffer'),'-');
                if strcmp(rec.BufferMode,'manual'),app.drawShape(app.Ax(k),rec.AutoBuffer,[.72 .60 .28],':');end
                for j=1:numel(rec.Exclusions)
                    e=rec.Exclusions(j);app.drawShape(app.Ax(k),e.Shape,app.color(e.Category),'-');
                end
                if app.hasActive()&&strcmp(app.ActiveKind,'exclusion')
                    try,app.drawShape(app.Ax(k),r06_geom('fromroi',app.ActiveROI),app.color('exclusion'),'-');catch,end
                end
            end
            if app.UI.ShowRegions.Value
                rr=rec.BackgroundTools.Regions;
                for j=1:numel(rr)
                    e=rr(j);style='-';col=app.color(e.Kind);
                    if strcmp(e.Kind,'reference'),style='--';end
                    if strcmp(e.Kind,'illumination') && ~e.Exclude,style='--';end
                    if app.hasActive()&&startsWith(app.ActiveKind,'region_')&&app.ActiveRegion==j
                        try,e.Shape=r06_geom('fromroi',app.ActiveROI);catch,end
                    end
                    for k=1:4,app.drawShape(app.Ax(k),e.Shape,col,style);end
                end
                if app.hasActive()&&startsWith(app.ActiveKind,'region_')&&app.ActiveRegion==0
                    try
                        sh=r06_geom('fromroi',app.ActiveROI);
                        for k=1:4,app.drawShape(app.Ax(k),sh,app.color(app.ActiveKind),'-');end
                    catch
                    end
                end
            end
            if app.UI.ShowReference.Value&&~app.hasActive()&&~strcmp(rec.Buffer.Type,'none')
                try
                    [rm,~]=app.evaluateGeometry(rec);
                    bb=bwboundaries(rm.ReferenceBackgroundMask);
                    for k=1:4
                        for j=1:numel(bb)
                            plot(app.Ax(k),bb{j}(:,2),bb{j}(:,1),'Color',app.color('reference'), ...
                                'LineWidth',2,'Tag','r06_overlay','HitTest','off');
                        end
                    end
                catch
                    % Review/QC shows the actual error, not an accepted fallback.
                end
            end
            if app.UI.Background.Value&&~app.hasActive()&&~strcmp(rec.Buffer.Type,'none')
                try
                    [m,~]=app.evaluateGeometry(rec);
                    b=bwboundaries(m.NominalBackgroundMask);
                    for k=1:4
                        for j=1:numel(b)
                            plot(app.Ax(k),b{j}(:,2),b{j}(:,1),'Color',[0 .65 .78],'LineWidth',1.2, ...
                                'Tag','r06_overlay','HitTest','off');
                        end
                    end
                catch
                    % Invalid geometry is reported in the review panel, not silently accepted.
                end
            end
        end
        function drawShape(~,ax,sh,color,style)
            if strcmp(sh.Type,'none')||isempty(sh.XY),return;end
            xy=[sh.XY;sh.XY(1,:)];
            plot(ax,xy(:,1),xy(:,2),'LineStyle',style,'Color',color,'LineWidth',1.7, ...
                'Tag','r06_overlay','HitTest','off');
        end
        function tf=sameShape(~,a,b)
            tf=false;if ~strcmp(a.Type,b.Type),return;end
            if strcmp(a.Type,'ellipse')
                r1=[cosd(a.RotationAngle) -sind(a.RotationAngle);sind(a.RotationAngle) cosd(a.RotationAngle)];
                r2=[cosd(b.RotationAngle) -sind(b.RotationAngle);sind(b.RotationAngle) cosd(b.RotationAngle)];
                s1=r1*diag(a.SemiAxes.^2)*r1';s2=r2*diag(b.SemiAxes.^2)*r2';
                tf=norm(a.Center-b.Center)<1e-9 && norm(s1-s2,'fro')<1e-10*max(1,norm(s1,'fro'));
            elseif isequal(size(a.XY),size(b.XY))
                tf=max(abs(a.XY(:)-b.XY(:)))<1e-9;
            end
        end
        function c=color(~,kind)
            switch kind
                case 'wheal',c=[.92 .12 .15];
                case 'buffer',c=[.98 .70 .08];
                case {'blood','exclusion'},c=[.95 .1 .78];
                case 'foreign_object',c=[1 .4 .05];
                case {'illumination','region_light'},c=[.60 .22 .86];
                case {'reference','region_reference'},c=[.05 .64 .26];
                case {'other_affected','region_affected'},c=[.63 .38 .14];
                otherwise,c=[.60 .60 .60];
            end
        end
        function updateControls(app)
            if isempty(app.Fig)||~isgraphics(app.Fig)||~isfield(app.UI,'DrawWheal'),return;end
            active=app.hasActive();enable=app.editable()&&~active;
            names={'DrawWheal','EditWheal','Auto','EditBuffer','NewBuffer','Tool', ...
                'Category','AddEx','EditEx','DeleteEx','Undo','Save','Final','Ungradable', ...
                'Confidence','BufferReviewed','BloodReviewed','ViewsReviewed','Truncated', ...
                'Coverage','BufferReason','Notes','ExtraReviewed','EncodedReviewed', ...
                'LightType','LightDecision','AddLight','AddReference','AddAffected', ...
                'EditRegion','DeleteRegion','RegionProperties','UndoRegion','RegionsReviewed','ReferenceCoverage'};
            for k=1:numel(names),app.UI.(names{k}).Enable=app.onoff(enable);end
            app.UI.Apply.Enable=app.onoff(active&&~app.Busy);app.UI.Cancel.Enable=app.onoff(active&&~app.Busy);
            app.UI.ApplyRegion.Enable=app.onoff(active&&~app.Busy);app.UI.CancelRegion.Enable=app.onoff(active&&~app.Busy);
            app.UI.Regions.Enable=app.onoff(~active&&~app.Busy);
            app.UI.Cases.Enable=app.onoff(~active&&~app.Busy);
            app.UI.RefreshCases.Enable=app.onoff(~active&&~app.Busy);
            app.UI.Prev.Enable=app.onoff(~active&&~app.Busy);app.UI.Next.Enable=app.onoff(~active&&~app.Busy);
            app.UI.ActiveView.Enable=app.onoff(~active&&~app.Busy);
            app.UI.FocusView.Enable=app.onoff(~active&&~app.Busy);
            app.UI.ViewLayout.Enable=app.onoff(~app.Busy);
            rgbVisible=strcmp(app.UI.ViewLayout.Value,'multi')||app.UI.ActiveView.Value==1;
            app.UI.RGBMode.Enable=app.onoff(~active&&~app.Busy&&~isempty(app.Data)&&rgbVisible);
            if ~isempty(app.Record)
                app.UI.ExtraReviewed.Enable=app.onoff(enable&&app.Record.AdditionalView.EverShown);
                app.UI.EncodedReviewed.Enable=app.onoff(enable&&app.Record.EncodedView.EverShown);
            end
            app.UI.Amend.Enable=app.onoff(~isempty(app.Record)&&~app.editable()&&~app.Busy&&~active);
            if ~isempty(app.Record)
                text=sprintf('%s | %s',app.Record.CaseCode,upper(app.Record.Status));
                if active,text=[text ' | APPLY or Cancel the active edit'];
                elseif app.Dirty,text=[text ' | UNSAVED changes'];else,text=[text ' | accepted changes saved'];end
                app.UI.State.Text=text;
                try
                    [~,q]=app.evaluateGeometry(app.Record);
                    lines=[q.Errors(:);q.Warnings(:)];
                    if ~app.Record.AdditionalView.Reviewed
                        lines{end+1}='Unencoded stretched RGB not reviewed for this revision. Existing finals remain unchanged; Amend to review/re-finalize.';
                    end
                    if ~app.Record.EncodedView.Reviewed
                        lines{end+1}='Encoded + stretched SWIR RGB not reviewed for this revision. Same spatial ROI/exclusions apply to every image construction.';
                    end
                    if isempty(lines),lines={'Ready to finalize. Geometry checked; tissue identity not validated.'};end
                    if isfield(q,'ReferenceBackgroundPixels')&&q.ReferenceBackgroundPixels>0
                        lines{end+1}=sprintf('Reference: %d pixels, %.1f%% retained; automatic annulus remains separate.', ...
                            q.ReferenceBackgroundPixels,100*q.ReferenceRetainedFraction);
                    end
                    app.UI.QC.Value=lines;
                catch ME,app.UI.QC.Value={ME.message};end
            end
        end
        function s=onoff(~,tf),if tf,s='on';else,s='off';end;end
        function closeRequest(app)
            if app.Busy,app.alert('Finish or cancel the drawing gesture before closing.');return;end
            if app.hasActive()
                answ=uiconfirm(app.Fig,'The active drawing has not been applied. Discard it and close?', ...
                    'Unapplied drawing','Options',{'Discard drawing','Keep editing'},'DefaultOption',2,'CancelOption',2);
                if ~strcmp(answ,'Discard drawing'),return;end
                app.removeActive();
            end
            if app.Dirty
                try,app.persist('draft','save on close');catch ME,app.failure(ME);return;end
            end
            delete(app);
        end
        function alert(app,msg)
            uialert(app.Fig,msg,'ROI06','Icon','info');
        end
        function failure(app,ME)
            % No study outcomes are printed. Diagnostic paths may identify a case.
            fprintf(2,'ROI06: %s\n',ME.message);
            if ~isempty(app.Fig)&&isgraphics(app.Fig),uialert(app.Fig,ME.message,'ROI06 action not completed');end
        end
        function lines=protocolText(~)
            lines={ ...
                'INDEPENDENT MULTIMODAL ANNOTATION';''; ...
                'Outline the full contiguous apparent injection-associated wheal, not just its most conspicuous core.';''; ...
                'Use an ellipse when adequate, a polygon when needed. Inspect all synchronized views. Gray display limits are frozen for each case.';''; ...
                'Remove visible blood by separate exclusion shapes. A dark 540-nm structure alone is not proof of a blood spot. Do not automatically exclude ordinary hair, vessels, or shading.';''; ...
                'The gold buffer is autogenerated outside the full wheal. Edit only for uncertain peripheral extent, not to select a brighter or darker background. Record the reason. Dotted gold shows the automatic minimum.';''; ...
                'A low-coverage ring is reported, not rescued by moving it. Near an image edge, record truncated/uncertain extent.';''; ...
                'Apply each drawing, complete the Review/save tab, then finalize. Final revisions are retained; amendments require a reason.';''; ...
                'No old ROI, other reader ROI, ITA value, BD, or DeltaE is shown. The RGB selector provides original unencoded, unencoded stretched, and encoded + stretched SWIR views. Added views are cached separately; original annotations and images remain intact.';''; ...
                'New final revisions require review of both added SWIR RGB views. The SAME wheal, buffer, exclusions, and reference regions are used for every image construction. Do not globally exclude usable skin merely because a curvature/illumination artifact is prominent in one representation but corrected in another.';''; ...
                'BACKGROUND TAB: mark bright spots, shadows, or illumination nonuniformity separately. Default is mark-only; use Exclude only for documented unusable data. Mark-only preserves measurement pixels.';''; ...
                'Draw independent reference inclusion as an ellipse or polygon, including a broad usable area if appropriate. The target buffer and all other-affected envelopes are removed automatically. References are analyzed separately, never as a silent fallback for a failed annulus.';''; ...
                'For repeat injections, draw the entire other affected area PLUS its buffer. This protects every background without redefining the selected target lesion.';''; ...
                'The keep-light sensitivity restores only dedicated illumination exclusions. Old foreign-object/acquisition-invalid labels are not reclassified. Previously final cases require Amend final to add/reclassify regions.';''; ...
                'Reader IDs separate workspaces, but are not accounts/passwords. Use one active session per reader. File-sync services do not provide a distributed lock.';''; ...
                'Comparisons and exports are coordinator tools, run after the independent pass. Reannotation is still image-informed, not independent fluid ground truth.'};
        end
    end
end
