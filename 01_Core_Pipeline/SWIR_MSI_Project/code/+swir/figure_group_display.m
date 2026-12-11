function D = figure_group_display(T)
%FIGURE_GROUP_DISPLAY Explicitly present darker minus lighter with reversed CIs.
% Preserves engine columns and adds display columns; no test is recalculated.
swir.figure_require(T,["Direction","MeanDifference_AminusB","CIL","CIU", ...
    "BootstrapMeanCIL","BootstrapMeanCIU"],'pigmentation_groups');
D=T;D.DisplayDirection=repmat("DPS minus LPS",height(T),1);
D.DisplayEstimate=T.MeanDifference_AminusB;D.DisplayCIL=T.CIL;D.DisplayCIU=T.CIU;
D.DisplayBootstrapCIL=T.BootstrapMeanCIL;D.DisplayBootstrapCIU=T.BootstrapMeanCIU;
reverse=string(T.Direction)=="LPS minus DPS";
assert(all(reverse|string(T.Direction)=="DPS minus LPS"),'swir:FigureDirection', ...
    'Unknown group contrast direction; refuse to guess its sign.');
D.DisplayEstimate(reverse)=-T.MeanDifference_AminusB(reverse);
D.DisplayCIL(reverse)=-T.CIU(reverse);D.DisplayCIU(reverse)=-T.CIL(reverse);
D.DisplayBootstrapCIL(reverse)=-T.BootstrapMeanCIU(reverse);
D.DisplayBootstrapCIU(reverse)=-T.BootstrapMeanCIL(reverse);
end
