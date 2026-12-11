function subjects = figure_examples(X,expectedCount)
%FIGURE_EXAMPLES Explicit figure metadata; never select nearest ITA silently.
subjects=split(string(X.Settings.ExampleSubjects),'|');
subjects=subjects(strlength(strtrim(subjects))>0&~ismissing(subjects));
assert(numel(subjects)==expectedCount,'swir:FigureExampleMetadata', ...
    ['Set %d verified ExampleSubjects for %s in metadata/figures.csv. ' ...
     'The manuscript does not uniquely identify these source acquisitions.'],expectedCount,X.ID);
assert(all(ismember(subjects,X.Run.Subjects)),'swir:FigureExampleScope', ...
    '%s needs examples outside this run; create a run containing %s.',X.ID,strjoin(subjects,', '));
end
