function [value,message] = measure_load(path,varname,subject,secondID)
%MEASURE_LOAD Load one explicitly named stage artifact and validate identity.
value=[];message="";
try
    assert(isfile(path),'swir:MissingInput','Missing stage input: %s',path);
    s=load(path,char(varname));
    assert(isfield(s,varname),'swir:Variable','Expected variable %s in %s.',varname,path);
    value=s.(varname);
    assert(isstruct(value)&&isscalar(value),'swir:Structure','Stage input must be one struct.');
    assert(string(value.Subject)==string(subject),'swir:Subject','Subject identity mismatch.');
    if string(varname)=="P"
        assert(string(value.Timepoint)==string(secondID),'swir:Timepoint','Timepoint identity mismatch.');
        assert(islogical(value.Support)&&ismatrix(value.Support),'swir:Support','Support must be logical HxW.');
        names=string({value.Images.Name});
        assert(numel(unique(names))==numel(names),'swir:DuplicateCondition','Duplicate image conditions.');
    else
        assert(string(value.ReaderID)==string(secondID),'swir:Reader','Reader identity mismatch.');
        ids=string({value.Variants.ID});
        assert(numel(unique(ids))==numel(ids),'swir:DuplicateVariant','Duplicate ROI variants.');
        assert(nnz(ids==string(value.NominalVariantID))==1,'swir:Nominal','Missing/duplicate nominal ROI.');
    end
catch ME
    value=[];message=string(ME.identifier)+": "+string(ME.message);
end
end
