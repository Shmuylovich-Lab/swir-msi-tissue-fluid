function figure_table(ax,T,heading)
%FIGURE_TABLE Render a display table; keep full precision in source_data CSVs.
axis(ax,'off');title(ax,heading,'Interpreter','none','FontSize',11,'FontName','Arial');
rows=height(T);cols=width(T);names=string(T.Properties.VariableNames);
widths=ones(1,cols);widths(1)=max(1.8,cols/3);widths=widths/sum(widths);
x=[0 cumsum(widths)];heightRow=1/(rows+1.8);fs=min(9,max(5.7,11-0.12*rows-0.22*cols));
hold(ax,'on');xlim(ax,[0 1]);ylim(ax,[0 1]);
for j=1:cols
    text(ax,x(j)+0.01,1-heightRow/2,replace(names(j),'_',' '),'FontWeight','bold', ...
        'FontName','Arial','FontSize',fs,'Interpreter','none','VerticalAlignment','middle');
end
plot(ax,[0 1],[1-heightRow 1-heightRow],'-','Color',[0.3 0.3 0.3],'LineWidth',0.8);
for i=1:rows
    y=1-(i+0.5)*heightRow;
    if mod(i,2)==0
        patch(ax,[0 1 1 0],y+[-.5 -.5 .5 .5]*heightRow,[.96 .97 .98], ...
            'EdgeColor','none','HandleVisibility','off');
    end
    for j=1:cols
        v=T{i,j};
        if iscell(v),v=v{1};end
        if isnumeric(v)
            if isfinite(v),v=string(sprintf('%.3g',v));else,v="Unavailable";end
        else,v=string(v);end
        text(ax,x(j)+0.01,y,v,'FontName','Arial','FontSize',fs, ...
            'Interpreter','none','VerticalAlignment','middle');
    end
end
end
