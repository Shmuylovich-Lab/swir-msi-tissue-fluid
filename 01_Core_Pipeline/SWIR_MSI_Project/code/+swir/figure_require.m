function figure_require(T,columns,label)
%FIGURE_REQUIRE Fail with a readable schema error, never infer renamed fields.
if nargin<3,label="table";end
missing=setdiff(string(columns),string(T.Properties.VariableNames));
assert(isempty(missing),'swir:FigureSchema','%s is missing columns: %s.', ...
    label,strjoin(missing,', '));
end
