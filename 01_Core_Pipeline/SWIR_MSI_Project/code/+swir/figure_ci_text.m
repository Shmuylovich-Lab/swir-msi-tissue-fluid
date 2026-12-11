function s = figure_ci_text(estimate,lower,upper,precision)
%FIGURE_CI_TEXT Round only for display. Raw CSV columns retain full precision.
if nargin<4,precision=2;end
s=strings(size(estimate));fmt=sprintf('%%.%df [%%.%df, %%.%df]',precision,precision,precision);
for i=1:numel(estimate)
    if all(isfinite([estimate(i),lower(i),upper(i)])),s(i)=string(sprintf(fmt,estimate(i),lower(i),upper(i)));
    else,s(i)="Unavailable";end
end
end
