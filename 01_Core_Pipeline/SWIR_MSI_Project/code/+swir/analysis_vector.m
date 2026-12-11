function y=analysis_vector(T,subjects,reader,condition,metric,timepoint,variant)
%ANALYSIS_VECTOR Join by subject identity, never by incidental CSV row order.
if nargin<6,timepoint="five_min";end
use=T.ReaderID==reader & T.ConditionName==condition;
if ismember('Timepoint',T.Properties.VariableNames),use=use&T.Timepoint==timepoint;end
if nargin>=7 && strlength(string(variant))>0,use=use&T.VariantID==variant;end
t=T(use,:);subjects=string(subjects(:));y=nan(numel(subjects),1);
assert(numel(unique(t.Subject))==height(t),'swir:DuplicateMeasurement', ...
    'Duplicate subject rows for reader=%s, condition=%s, metric=%s.',reader,condition,metric);
[found,k]=ismember(subjects,t.Subject);
if any(found),y(found)=double(t.(metric)(k(found)));end
if ismember('Status',t.Properties.VariableNames)
    good=ismember(t.Status,["measured","partial"]);
    idx=find(found);y(idx(~good(k(found))))=NaN;
end
end
