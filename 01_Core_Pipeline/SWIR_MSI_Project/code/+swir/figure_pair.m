function [Pair,source] = figure_pair(X,subject,reader)
%FIGURE_PAIR Load the exact two native-grid mask/support products used for ROC.
p=fullfile(X.Run.ProcessedRoot,'paired_masks',string(reader),string(subject)+'.mat');
assert(isfile(p),'swir:FigureInput','Measured paired-mask product missing: %s.',p);
swir.figure_verify_source(X,p);A=load(p,'Pair');Pair=A.Pair;
assert(string(Pair.RunID)==string(X.Run.ID)&&string(Pair.Subject)==string(subject)&& ...
    string(Pair.ReaderID)==string(reader),'swir:FigurePair','Paired-mask identity mismatch.');
assert(all(isfield(Pair,{'PreVariant','PostVariant','PreSupport','PostSupport','SupportPolicy'})), ...
    'swir:FigurePair','Paired product does not contain masks and support for both native grids.');
source=table(string(subject),string(reader),string(Pair.SupportPolicy),string(p),swir.hash_file(p), ...
    'VariableNames',{'Subject','ReaderID','SupportPolicy','Path','SHA256'});
end
