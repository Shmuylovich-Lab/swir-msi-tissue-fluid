function [support,message,gridID] = measure_grid(pre,post)
%MEASURE_GRID Require positive evidence of cross-time pixel correspondence.
% Matching dimensions alone cannot justify transferring a five-minute ROI.
support=[];message="";gridID="";
if isempty(pre)||isempty(post)
    message="Both pre and five_min numeric acquisitions are required.";return
end
if ~isequal(size(pre.Support),size(post.Support))
    message="Pre/five_min grids differ; supply an explicitly registered common grid.";return
end
if ~isfield(pre,'CrossTimeAligned') || ~isfield(post,'CrossTimeAligned') || ...
        ~isequal(pre.CrossTimeAligned,true) || ~isequal(post.CrossTimeAligned,true)
    message="Cross-time alignment has not been explicitly declared for both acquisitions.";return
end
a=getid(pre);b=getid(post);
if strlength(a)==0 || strlength(b)==0 || a~=b
    message="Cross-time alignment unverified: matching nonempty AnalysisGridID values are required.";return
end
support=pre.Support & post.Support;gridID=a;
if ~any(support(:)),message="Pre/five_min common support is empty.";support=[];end
end
function id=getid(P)
id="";
if isfield(P,'AnalysisGridID'),id=string(P.AnalysisGridID);end
if strlength(id)==0 && isfield(P,'InputManifestRow')
    row=P.InputManifestRow;
    if (isstruct(row)&&isfield(row,'AnalysisGridID')) || ...
            (istable(row)&&ismember('AnalysisGridID',row.Properties.VariableNames))
        id=string(row.AnalysisGridID);
    end
end
if ismissing(id),id="";end
assert(isscalar(id),'swir:GridID','AnalysisGridID must be one scalar string.');
end
