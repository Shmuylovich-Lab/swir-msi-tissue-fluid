function figure_show_image(ax,rgb,support,label,lesion,background)
%FIGURE_SHOW_IMAGE Display numerical RGB unchanged inside accepted support.
if nargin<5,lesion=[];background=[];end
rgb=rgb; % Local display copy; unsupported pixels become white only for display.
for c=1:3
    a=rgb(:,:,c); a(~support)=1; rgb(:,:,c)=a;
end
image(ax,rgb); axis(ax,'image');axis(ax,'off');hold(ax,'on');
if ~isempty(lesion)
    contour(ax,double(lesion&support),[0.5 0.5],'Color',[1 0.85 0.05],'LineWidth',1);
    contour(ax,double(background&support),[0.5 0.5],'Color',[0.1 0.9 1],'LineWidth',0.8);
end
title(ax,label,'Interpreter','none','FontSize',8,'FontName','Arial');
end
