function plan=r06e_view_layout(panels,mode,selected)
%R06E_VIEW_LAYOUT Reflow the same four image panels; never recreate their axes.
% Empty panels returns the layout plan without creating a GUI.
% This helper has no access to images, records, geometry, persistence or zoom.
    validateattributes(selected,{'numeric'},{'scalar','integer','>=',1,'<=',4});
    mode=char(mode);assert(ismember(mode,{'multi','single'}),'r06e:Layout','Unknown image layout.');
    plan=struct('Rows',{{1,1,2,2}},'Columns',{{1,2,1,2}},'Visible',true(1,4));
    if strcmp(mode,'single')
        plan.Visible(:)=false;plan.Visible(selected)=true;
        plan.Rows{selected}=[1 2];plan.Columns{selected}=[1 2];
    end
    if isempty(panels),return;end
    assert(numel(panels)==4&&all(isgraphics(panels(:))),'r06e:Panels','Expected four existing image panels.');
    % Hiding the parent panel hides images, overlays and active ROI children.
    % Axes.Visible alone would leave image/ROI children visible.
    for k=1:4,panels(k).Visible='off';end
    for k=1:4
        panels(k).Layout.Row=plan.Rows{k};panels(k).Layout.Column=plan.Columns{k};
    end
    for k=find(plan.Visible),panels(k).Visible='on';end
end
