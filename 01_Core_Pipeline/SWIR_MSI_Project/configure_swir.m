function P = configure_swir(projectRoot,varargin)
%CONFIGURE_SWIR Set local roots without editing processing or analysis code.
% configure_swir(p,'DatasetRoot','/path/Saline Dorsal Injections', ...
%   'AnnotationRoot','/path/Ablation_Reviewer_Response')
% Sources remain in their original folders. This edits metadata/paths.json.
projectRoot=startup_swir(projectRoot);
ip=inputParser;
addParameter(ip,'DatasetRoot',"",@(x)ischar(x)||isstring(x));
addParameter(ip,'AnnotationRoot',"",@(x)ischar(x)||isstring(x));
addParameter(ip,'ModelRoot',"",@(x)ischar(x)||isstring(x));
addParameter(ip,'AuxiliaryRoot',"",@(x)ischar(x)||isstring(x));
parse(ip,varargin{:});
f=fullfile(projectRoot,'metadata','paths.json'); P=swir.read_json(f);
names=["DatasetRoot","AnnotationRoot","ModelRoot","AuxiliaryRoot"];
keys=["dataset_root","annotation_root","model_root","auxiliary_root"];
for k=1:numel(names)
    value=string(ip.Results.(names(k)));
    if strlength(value)>0, P.(keys(k))=char(value); end
end
swir.write_json(f,P);
fprintf('Updated %s\nRun index_swir_inputs next to resolve acquisition folders.\n',f);
end
