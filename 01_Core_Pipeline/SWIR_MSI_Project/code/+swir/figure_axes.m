function figure_axes(ax)
%FIGURE_AXES Shared publication plot styling.
S=swir.figure_style();
set(ax,'FontName','Arial','FontSize',9,'LineWidth',0.8,'Box','off', ...
    'TickDir','out','XColor',S.Ink,'YColor',S.Ink,'Color','w', ...
    'GridColor',S.Grid,'GridAlpha',1,'YGrid','on','XGrid','off');
end
