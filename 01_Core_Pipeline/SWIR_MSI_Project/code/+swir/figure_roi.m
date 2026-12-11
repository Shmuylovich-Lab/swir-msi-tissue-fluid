function [lesion,background,Q,source] = figure_roi(X,subject,reader)
%FIGURE_ROI Use the accepted nominal mask in the current run.
p=fullfile(X.Run.ProcessedRoot,'rois',string(reader),string(subject)+'.mat');
assert(isfile(p),'swir:FigureInput','Required ROI file missing: %s.',p);
swir.figure_verify_source(X,p);
A=load(p,'Q'); Q=A.Q;
assert(string(Q.Subject)==string(subject)&&string(Q.ReaderID)==string(reader), ...
    'swir:FigureROI','ROI identity mismatch.');
k=find(string({Q.Variants.ID})==string(Q.NominalVariantID));
assert(isscalar(k),'swir:FigureROI','Nominal variant is not unique.');
lesion=Q.Variants(k).LesionMask; background=Q.Variants(k).BackgroundMask;
assert(islogical(lesion)&&islogical(background)&&isequal(size(lesion),size(background)), ...
    'swir:FigureROI','Expected two logical masks on the same grid.');
source=table(string(subject),string(reader),string(Q.NominalVariantID),string(p), ...
    swir.hash_file(p),'VariableNames',{'Subject','ReaderID','VariantID','Path','SHA256'});
end
