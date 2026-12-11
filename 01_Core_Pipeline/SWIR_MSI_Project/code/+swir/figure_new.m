function [f,t] = figure_new(X,rows,cols,sizeCM)
%FIGURE_NEW Hidden figure with a run identifier, honest pilot/cohort label.
if nargin<4,sizeCM=[27 18];end
f=figure('Visible','off','Color','w','Units','centimeters', ...
    'Position',[2 2 sizeCM],'PaperUnits','centimeters','PaperSize',sizeCM, ...
    'PaperPosition',[0 0 sizeCM]);
t=tiledlayout(f,rows,cols,'TileSpacing','compact','Padding','compact');
title(t,replace(X.ID,'_',' '),'FontName','Arial','FontSize',13,'Interpreter','none');
subtitle(t,sprintf('Run %s | %s | figures read locked results',X.Run.ID,X.Run.Scope), ...
    'FontName','Arial','FontSize',8,'Interpreter','none');
end
