function T=measure_overlap(Run,subject,readers,Q)
%MEASURE_OVERLAP Compare frozen nominal masks before common-support exclusion.
% Pairwise human Dice and explicitly supplied model masks are all retained.
prototype=struct('RunID',string(Run.ID),'Subject',string(subject), ...
    'ReaderA',"",'ReaderB',"",'SourceKindA',"",'SourceKindB',"", ...
    'LesionDice',NaN,'BackgroundDice',NaN,'LesionIoU',NaN,'BackgroundIoU',NaN, ...
    'MaskFingerprintA',"",'MaskFingerprintB',"",'Status',"unavailable",'Message',"");
rows=repmat(prototype,0,1);
for a=1:numel(readers)-1
    for b=a+1:numel(readers)
        z=prototype;z.ReaderA=readers(a);z.ReaderB=readers(b);
        try
            assert(~isempty(Q{a})&&~isempty(Q{b}),'swir:MissingROI','Both ROI records are required.');
            va=Q{a}.Variants(string({Q{a}.Variants.ID})==string(Q{a}.NominalVariantID));
            vb=Q{b}.Variants(string({Q{b}.Variants.ID})==string(Q{b}.NominalVariantID));
            z.SourceKindA=string(Q{a}.SourceKind);z.SourceKindB=string(Q{b}.SourceKind);
            assert(isequal(size(va.LesionMask),size(vb.LesionMask)),'swir:Grid','ROI grids differ.');
            z.MaskFingerprintA=swir.hash_array(cat(3,va.LesionMask,va.BackgroundMask));
            z.MaskFingerprintB=swir.hash_array(cat(3,vb.LesionMask,vb.BackgroundMask));
            [z.LesionDice,z.LesionIoU]=overlap(va.LesionMask,vb.LesionMask);
            [z.BackgroundDice,z.BackgroundIoU]=overlap(va.BackgroundMask,vb.BackgroundMask);
            if all(isfinite([z.LesionDice,z.BackgroundDice]))
                z.Status="measured";
            else
                z.Message="One or both mask-pair unions are empty; Dice is undefined.";
            end
        catch ME
            z.Message=string(ME.identifier)+": "+string(ME.message);
        end
        rows(end+1,1)=z; %#ok<AGROW>
    end
end
T=struct2table(rows);
end
function [d,j]=overlap(a,b)
n=nnz(a)+nnz(b);u=nnz(a|b);d=NaN;j=NaN;
if n>0,d=2*nnz(a&b)/n;end
if u>0,j=nnz(a&b)/u;end
end
