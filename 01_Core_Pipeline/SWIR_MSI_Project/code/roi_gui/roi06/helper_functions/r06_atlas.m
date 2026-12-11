function r06_atlas(data,rec,path,other)
%R06_ATLAS Actual fixed reference images and saved ROI contours. No contrast.
% Optional second record is a coordinator comparison ONLY.
    if nargin<4,other=[];end
    f=figure('Visible','off','Color','w','Position',[50 50 1450 1030]);
    clean=onCleanup(@()delete(f));t=tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');
    images={data.SWIR,data.Photo,data.Gray{1},data.Gray{3}};
    names={'Unencoded SWIR RGB','iPhone','540 nm','1300 nm'};
    for k=1:4
        ax=nexttile(t);imshow(images{k},'Parent',ax);hold(ax,'on');
        if isempty(other)
            outline(ax,rec.Wheal,[.9 .08 .15],'-',1.8);outline(ax,rec.Buffer,[.9 .6 .02],'-',1.8);
            if strcmp(rec.BufferMode,'manual'),outline(ax,rec.AutoBuffer,[.7 .6 .2],':',1.0);end
            for j=1:numel(rec.Exclusions)
                col=[.9 .1 .75];if ~strcmp(rec.Exclusions(j).Category,'blood'),col=[.8 .4 .1];end
                outline(ax,rec.Exclusions(j).Shape,col,'-',1.5);
            end
            if isfield(rec,'BackgroundTools')
                for j=1:numel(rec.BackgroundTools.Regions)
                    e=rec.BackgroundTools.Regions(j);style='-';
                    switch e.Kind
                        case 'illumination',col=[.60 .22 .86];if ~e.Exclude,style='--';end
                        case 'reference',col=[.05 .64 .26];style='--';
                        otherwise,col=[.63 .38 .14];
                    end
                    outline(ax,e.Shape,col,style,1.5);
                end
            end
            if isfield(rec,'Masks')&&isfield(rec.Masks,'ReferenceBackgroundMask')
                bb=bwboundaries(rec.Masks.ReferenceBackgroundMask);
                for j=1:numel(bb),plot(ax,bb{j}(:,2),bb{j}(:,1),'Color',[.05 .64 .26],'LineWidth',1.8);end
            end
            if isfield(rec,'Masks')
                b=bwboundaries(rec.Masks.NominalBackgroundMask);
                for j=1:numel(b),plot(ax,b{j}(:,2),b{j}(:,1),'Color',[0 .6 .75],'LineWidth',1);end
            end
        else
            outline(ax,rec.Wheal,[.85 .12 .12],'-',2);outline(ax,other.Wheal,[.1 .3 .9],'-',2);
            outline(ax,rec.Buffer,[.85 .12 .12],'--',1.5);outline(ax,other.Buffer,[.1 .3 .9],'--',1.5);
        end
        if k==2&&~data.HasPhoto,text(ax,data.ImageSize(2)/2,data.ImageSize(1)/2,'iPhone unavailable', ...
                'Color','w','HorizontalAlignment','center');end
        title(ax,names{k},'Interpreter','none','FontSize',14);
    end
    label=sprintf('%s | reader %s | %s | fixed references; no contrast scores', ...
        data.CaseCode,rec.ReaderID,rec.Status);
    if ~isempty(other)
        label=sprintf('%s | RED %s vs BLUE %s | solid=wheal, dashed=buffer', ...
            data.CaseCode,rec.ReaderID,other.ReaderID);
    end
    title(t,label,'Interpreter','none','FontSize',16,'FontWeight','bold');
    exportgraphics(f,path,'Resolution',160);clear clean
end
function outline(ax,sh,c,style,lw)
    if strcmp(sh.Type,'none')||isempty(sh.XY),return;end
    xy=[sh.XY;sh.XY(1,:)];plot(ax,xy(:,1),xy(:,2),'Color',c,'LineStyle',style,'LineWidth',lw);
end
