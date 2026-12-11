function [auc,boot]=analysis_auc_bootstrap(pre,post,O)
%ANALYSIS_AUC_BOOTSTRAP Exact rank AUC with a participant-pair bootstrap.
% Each draw carries that participant's pre and post scores together. Counts
% are an algebraic acceleration of p15_math('auc',pre(k),post(k)); they do not
% resample pixels, separate pre/post observations, or flip score direction.
pre=double(pre(:));post=double(post(:));n=numel(pre);
assert(n==numel(post)&&n>0&&all(isfinite([pre;post])), ...
    'swir:AUCInput','AUC requires finite paired subject scores.');
auc=p15_math('auc',pre,post);
rs=RandStream('mt19937ar','Seed',O.Seed);
indices=randi(rs,n,n,O.nBoot);
columns=repelem((1:O.nBoot)',n);
W=accumarray([indices(:),columns],1,[n,O.nBoot]);
d=post-pre';K=double(d>0)+0.5*double(d==0);
boot=sum(W.*(K*W),1)'/(n*n);
end
