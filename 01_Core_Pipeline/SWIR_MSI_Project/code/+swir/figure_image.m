function [rgb,P,source] = figure_image(X,subject,timepoint,condition)
%FIGURE_IMAGE Canonical floating-point image; never read a preview PNG.
p=fullfile(X.Run.ProcessedRoot,'images',string(subject),string(timepoint)+'.mat');
assert(isfile(p),'swir:FigureInput','Required processed acquisition is missing: %s.',p);
swir.figure_verify_source(X,p);
A=load(p,'P'); assert(isfield(A,'P'),'swir:FigureImage','Missing P in %s.',p); P=A.P;
assert(string(P.Subject)==string(subject)&&string(P.Timepoint)==string(timepoint), ...
    'swir:FigureImage','Image identity mismatch in %s.',p);
k=find(string({P.Images.Name})==string(condition));
assert(isscalar(k),'swir:FigureImage','Condition %s missing or repeated in %s.',condition,p);
rgb=P.Images(k).RGB;
assert(swir.hash_array(rgb)==string(P.Images(k).Fingerprint), ...
    'swir:FigureImageHash','Canonical RGB fingerprint mismatch in %s.',p);
assert(isa(rgb,'double')&&ndims(rgb)==3&&size(rgb,3)==3, ...
    'swir:FigureImage','Expected canonical double RGB array.');
assert(isequal(size(P.Support),[size(rgb,1) size(rgb,2)]), ...
    'swir:FigureImage','Image support grid mismatch.');
source=table(string(subject),string(timepoint),string(condition),string(p), ...
    string(P.Images(k).Fingerprint),swir.hash_file(p), ...
    'VariableNames',{'Subject','Timepoint','ConditionName','Path','ImageFingerprint','SHA256'});
end
