function figure2_clean_axes(fig,ax)
%FIGURE2_CLEAN_AXES Keep axes and tick marks but suppress all printed text.
xticklabels(ax,{});
yticklabels(ax,{});
ax.XAxis.Exponent=0;
ax.YAxis.Exponent=0;
% Retain the original plot rectangle's physical size in both panels;
% trim the space that was allocated to titles, legends, and labels.
fig.Position(3:4)=[6.45 1.44];
ax.Position=[.15/6.45 .10/1.44 (7.09*.867)/6.45 (2.04*.605)/1.44];
end
