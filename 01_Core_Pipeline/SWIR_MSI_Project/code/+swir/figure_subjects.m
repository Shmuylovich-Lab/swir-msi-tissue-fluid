function T = figure_subjects(X)
%FIGURE_SUBJECTS Frozen subject metadata from this run's lock.
p=fullfile(X.Run.LockedRoot,'subjects.csv');
assert(isfile(p),'swir:FigureInput','Locked subjects.csv missing from %s.',X.Run.LockedRoot);
T=swir.read_table(p); swir.figure_require(T,["Subject","ITA","Group"],p);
T=T(ismember(T.Subject,X.Run.Subjects),:);
assert(height(T)==numel(X.Run.Subjects),'swir:FigureSubjects','Subject metadata is incomplete.');
assert(all(isfinite(T.ITA)),'swir:FigureSubjects','Nonfinite ITA in locked metadata.');
T=sortrows(T,{'ITA','Subject'});
end
