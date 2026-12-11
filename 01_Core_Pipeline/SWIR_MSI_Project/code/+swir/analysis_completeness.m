function [status,message,completeCohort]=analysis_completeness(n,expected,Run,minimum)
%ANALYSIS_COMPLETENESS A pilot or available-case estimate is never a full cohort.
if nargin<4,minimum=2;end
completeCohort=false;
if n<minimum
    status="unavailable";message="Insufficient finite independent subjects: "+n+"/"+expected+".";
elseif n<expected
    status="partial";message="Available-case estimate: "+n+"/"+expected+" expected subjects; missingness is retained.";
else
    status="complete_within_run";message="All expected subjects in this run are included.";
    completeCohort=string(Run.Scope)=="cohort" && numel(Run.Subjects)==Run.Config.ExpectedN;
    if completeCohort,status="complete";end
end
end
