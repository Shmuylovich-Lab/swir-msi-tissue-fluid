function drawn = figure_roc(ax,X,reader,group,conditions,metrics,colors,labels)
%FIGURE_ROC Draw saved ROC coordinates and saved AUCs; never recompute either.
C=X.Tables.roc_curves; A=X.Tables.roc_summary;
swir.figure_require(C,["ReaderID","ConditionName","Metric","Group","FPR","TPR","PointOrder"],'roc_curves');
swir.figure_require(A,["ReaderID","ConditionName","Metric","Group","AUC","NSubjects"],'roc_summary');
conditions=string(conditions(:)); metrics=string(metrics(:));
if isscalar(metrics),metrics=repmat(metrics,size(conditions));end
S=swir.figure_style();
if nargin<8
    labels=strings(size(conditions));
    for i=1:numel(conditions)
        k=find(S.Names==conditions(i));
        if isempty(k),labels(i)=conditions(i);else,labels(i)=S.Labels(k);end
    end
end
if nargin<7
    colors=zeros(numel(conditions),3);
    for i=1:numel(conditions),colors(i,:)=S.Colors(S.Names==conditions(i),:);end
end
hold(ax,'on');plot(ax,[0 1],[0 1],':','Color',[0.7 0.7 0.7],'HandleVisibility','off');
drawn=table();
for i=1:numel(conditions)
    q=C.ReaderID==reader&C.Group==group&C.ConditionName==conditions(i)&C.Metric==metrics(i);
    a=A(A.ReaderID==reader&A.Group==group&A.ConditionName==conditions(i)&A.Metric==metrics(i),:);
    assert(any(q)&&height(a)==1,'swir:FigureROC', ...
        'Saved ROC missing/ambiguous: %s / %s / %s / %s.',reader,group,conditions(i),metrics(i));
    assert(isfinite(a.AUC),'swir:FigureROC','Saved AUC unavailable for %s.',conditions(i));
    points=sortrows(C(q,:),'PointOrder');
    ls='-';if startsWith(conditions(i),'Raw_'),ls='--';end
    plot(ax,points.FPR,points.TPR,ls,'Color',colors(i,:),'LineWidth',1.5, ...
        'DisplayName',sprintf('%s | AUC %.3f',labels(i),a.AUC));
    a.DisplayLabel=labels(i);drawn=[drawn;a]; %#ok<AGROW>
end
xlim(ax,[0 1]);ylim(ax,[0 1]);axis(ax,'square');
xlabel(ax,'False-positive rate');ylabel(ax,'Sensitivity');swir.figure_axes(ax);
legend(ax,'Location','southoutside','Box','off','Interpreter','none','FontSize',7);
end
