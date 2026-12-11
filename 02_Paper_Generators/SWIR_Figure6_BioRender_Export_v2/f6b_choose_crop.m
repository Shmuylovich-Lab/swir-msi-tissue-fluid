function crop = f6b_choose_crop(photo,rawSWIR,encodedSWIR,support,initialCrop)
%F6B_CHOOSE_CROP Review one presentation crop against photo and both SWIR views.
% Drag/resize the yellow rectangle in the RIGHTMOST panel, then double-click
% inside it. The two reference rectangles follow the same full-grid pixels.
% Closing this window cancels export. No analysis ROI is edited or saved.

assert(isequal(size(photo),size(rawSWIR),size(encodedSWIR)), ...
    'swir:Figure6CropGUI','The three crop-review images must share a grid.');
if isempty(which('drawrectangle'))
    error('swir:Figure6CropGUI','Interactive crop selection requires drawrectangle. Use explicit CropBox instead.');
end
fig=figure('Name','Figure 6: shared DISPLAY crop (not an analysis ROI)', ...
    'NumberTitle','off','Color','w','Units','pixels','Position',[60 100 1380 650]);
guard=onCleanup(@()closeIfOpen(fig)); %#ok<NASGU>
images={photo,rawSWIR,encodedSWIR};
labels={'Photo: check blood spot','Unencoded SWIR +: check wheal and vein', ...
    'Encoded SWIR +: drag rectangle; double-click to accept'};
ax=gobjects(3,1);
for j=1:3
    ax(j)=axes('Parent',fig,'Units','normalized', ...
        'Position',[.025+(j-1)*.325 .10 .30 .81]);
    rgb=images{j};
    for c=1:3,v=rgb(:,:,c);v(~support)=1;rgb(:,:,c)=v;end
    imshow(rgb,'Parent',ax(j),'InitialMagnification','fit');
    title(ax(j),labels{j},'Interpreter','none','FontSize',10);
end
pos=[initialCrop(1:2) initialCrop(3:4)-initialCrop(1:2)];
r1=rectangle('Parent',ax(1),'Position',pos,'EdgeColor',[1 .85 0],'LineWidth',1.4);
r2=rectangle('Parent',ax(2),'Position',pos,'EdgeColor',[1 .85 0],'LineWidth',1.4);
h=size(photo,1);w=size(photo,2);
r=drawrectangle(ax(3),'Position',pos,'Color',[1 .85 0], ...
    'LineWidth',1.4,'DrawingArea',[1 1 w-1 h-1]);
listeners={addlistener(r,'MovingROI',@(src,evt)mirror(src,r1,r2)), ...
    addlistener(r,'ROIMoved',@(src,evt)mirror(src,r1,r2))}; %#ok<NASGU>
annotation(fig,'textbox',[.025 .015 .95 .055],'String', ...
    ['Select the same blood / wheal / vein field of view in all nine images. ' ...
     'This affects figure presentation only. Close the window to cancel.'], ...
    'EdgeColor','none','FontSize',10,'Interpreter','none');
try
    wait(r);
catch ME
    if ~isgraphics(fig)||~isvalid(r)
        error('swir:Figure6CropCancelled','Crop selection cancelled; no assets were exported.');
    end
    rethrow(ME)
end
assert(isgraphics(fig)&&isvalid(r),'swir:Figure6CropCancelled', ...
    'Crop selection cancelled; no assets were exported.');
p=r.Position;
crop=round([p(1:2) p(1:2)+p(3:4)]);
assert(crop(1)>=1&&crop(2)>=1&&crop(3)<=w&&crop(4)<=h&& ...
    crop(3)>crop(1)&&crop(4)>crop(2),'swir:Figure6Crop', ...
    'Select a nonempty rectangle wholly inside the saved image grid.');
end

function mirror(src,a,b)
if isgraphics(a),set(a,'Position',src.Position);end
if isgraphics(b),set(b,'Position',src.Position);end
end

function closeIfOpen(f)
if isgraphics(f),close(f);end
end
