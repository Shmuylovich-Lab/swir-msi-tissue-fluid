function Report = export_supplement_tables_word_v1(projectRoot,runID,varargin)
%EXPORT_SUPPLEMENT_TABLES_WORD_V1 Regenerate clean, editable Tables S1-S3.
%   R=export_supplement_tables_word_v1(projectRoot,runID, ...
%       'ModelResultsFolder',folder) reads locked core tables and SAM scores.
%   Zero-argument use requires the separately supplied verified numeric bundle.
%
% Outputs: Table_S1.docx, Table_S2.docx, Table_S3.docx, Tables_S1-S3.docx,
% each formatted table as CSV, source CSVs, table specifications, provenance.
% The .docx files contain native Word table cells, not images or HTML files.
% Base MATLAB; no Word COM, Report Generator or Python installation required.
%
% Options: 'OutputFolder',""; 'ModelResultsFolder',""; 'FontSize',10.5.
% The model folder must be the COMPLETED scoring folder containing
% model_table_s2b.csv, provenance.json and output_file_hashes.csv.
% In an installation with a separate numeric bundle, omission of this option
% allows the original verified model-folder lookup and same-lock fallback.
if nargin<1,projectRoot="";end
if nargin<2,runID="pure_v1_20261206_040628_b716861c";end
ip=inputParser;textscalar=@(x)ischar(x)||(isstring(x)&&isscalar(x));
addParameter(ip,'OutputFolder',"",textscalar);
addParameter(ip,'ModelResultsFolder',"",textscalar);
addParameter(ip,'FontSize',10.5,@(x)isnumeric(x)&&isscalar(x)&&isfinite(x)&&x>=9&&x<=14);
parse(ip,varargin{:});O=ip.Results;
base=string(fileparts(mfilename('fullpath')));runID=string(runID);
assert(isscalar(runID)&&strlength(runID)>0,'swirTables:RunID','Specify one run ID.');
if strlength(string(projectRoot))==0
    assert(strlength(string(O.ModelResultsFolder))==0,'swirTables:Mode', ...
        'ModelResultsFolder is a project-mode option; supply projectRoot and runID.');
    [Source,P]=bundledSources(base,runID);
    parent=fullfile(base,'exports');
else
    [Source,P,parent]=projectSources(base,projectRoot,runID,O.ModelResultsFolder);
end

% Select by explicit row keys and verify cohort sizes before writing.
[Tables,Audit]=build_swir_supplement_tables_v1(Source);
out=swir_presentation_io_v1('newfolder',parent,'Supplement_Word_Tables_v1',O.OutputFolder);
sourceOut=fullfile(out,'source_data');mkdir(char(sourceOut));
names=fieldnames(Source);
for k=1:numel(names),writetable(Source.(names{k}),fullfile(sourceOut,string(names{k})+".csv"));end
swir_presentation_io_v1('json',fullfile(out,'table_specifications.json'),Tables);
swir_presentation_io_v1('json',fullfile(out,'table_validation.json'),Audit);
for k=1:numel(Tables)
    T=Tables(k);
    writecell([T.Headers;T.Rows],fullfile(out,"Table_"+string(T.ID)+".csv"), ...
        'FileType','text','Delimiter',',','QuoteStrings',true,'Encoding','UTF-8');
end

% One combined document and three separate, manuscript-ready documents.
paths=fullfile(out,["Table_S1.docx";"Table_S2.docx";"Table_S3.docx";"Tables_S1-S3.docx"]);
selection={1,2:4,5:8,1:8};
for k=1:4
    write_swir_docx_tables_v1(char(paths(k)),Tables(selection{k}), ...
        'FontName','Times New Roman','FontSize',O.FontSize);
end
P.Exporter="export_supplement_tables_word_v1";P.TargetRunID=runID;
P.TableIDs=string({Tables.ID});P.Validation=Audit;P.WordFiles=paths;
P.NumericalPolicy="Select and format existing analysis estimates and intervals; no statistical recomputation";
P.CodeSHA256=swir_presentation_io_v1('sha256',string(mfilename('fullpath'))+".m");
P.CreatedUTC=string(datetime('now','TimeZone','UTC','Format',"yyyy-MM-dd'T'HH:mm:ss'Z'"));
swir_presentation_io_v1('json',fullfile(out,'provenance.json'),P);
Report=struct('Status',"complete",'RunID',runID,'OutputFolder',out, ...
    'WordFiles',paths,'DataMode',P.DataMode,'Validation',Audit);
fprintf('\nWord tables complete: S1, S2A-C, S3A-D\n%s\n',char(out));
end

function names=sourceNames()
names=["roc_summary","roc_differences","reader_agreement","roi_sensitivity_summary", ...
    "paired_ablation","ita_regression","pigmentation_groups","model_table_s2b"];
end

function [Source,P]=bundledSources(base,runID)
root=fullfile(base,'source_data');M=readAndVerifyBundle(root);
assert(string(M.TargetRunID)==runID,'swirTables:RunID', ...
    'Bundled results are for %s. For a different run, supply projectRoot.',char(string(M.TargetRunID)));
Source=struct();
for name=sourceNames(),Source.(name)=swir_presentation_io_v1('read',fullfile(root,name+".csv"));end
P=struct('DataMode',"bundled_verified_results",'SourceManifest',M, ...
    'SourceIdentityPolicy',string(M.SourceIdentityPolicy));
end

function [Source,P,parent]=projectSources(base,projectRoot,runID,modelFolder)
projectRoot=string(projectRoot);modelFolder=string(modelFolder);
assert(isfile(fullfile(projectRoot,'startup_swir.m')),'swirTables:Project', ...
    'Select SWIR_MSI_Project, containing startup_swir.m.');
addpath(char(projectRoot),'-begin');projectRoot=startup_swir(projectRoot);
names=sourceNames();core=names(names~="model_table_s2b");
X=swir.figure_context(projectRoot,runID,'Table_S1',core+".csv");
Source=X.Tables;
for name=core
    T=Source.(name);
    if ismember('RunID',T.Properties.VariableNames)
        assert(all(string(T.RunID)==runID),'swirTables:RunID', ...
            'The locked %s table contains another run ID.',char(name));
    end
end
bundleRoot = fullfile(base,'source_data');

% Bundled sources are needed only when the caller has not supplied
% a completed local SAM/MedSAM results folder.
if strlength(modelFolder)==0

    manifestPath = fullfile(bundleRoot,'table_source_manifest.json');

    assert(isfile(manifestPath), ...
        'swirTables:ModelSource', ...
        ['No ModelResultsFolder was supplied and the bundled model ' ...
         'manifest is absent. Supply a completed SAM results folder.']);

    B = jsondecode(fileread(char(manifestPath)));

    if string(B.TargetRunID)==runID
        candidate = fullfile(projectRoot,'tables', ...
            'sam_reruns',string(B.SAMIntegrationID));

        if isfile(fullfile(candidate,'model_table_s2b.csv'))
            modelFolder = candidate;
        end
    end
end
if strlength(modelFolder)>0
    modelPath=fullfile(modelFolder,'model_table_s2b.csv');
    provenancePath=fullfile(modelFolder,'provenance.json');
    hashesPath=fullfile(modelFolder,'output_file_hashes.csv');
    assert(isfile(modelPath)&&isfile(provenancePath)&&isfile(hashesPath), ...
        'swirTables:Models','Choose the completed scoring folder with model_table_s2b.csv, provenance.json and output_file_hashes.csv.');
    MP=jsondecode(fileread(char(provenancePath)));
    MH=swir_presentation_io_v1('read',hashesPath);
    modelMode="completed_local_SAM_integration";
else
    % The supplied model table can be reused for this exact frozen lock only.
    assert(string(B.TargetRunID)==runID,'swirTables:Models', ...
        'Supply ModelResultsFolder for the completed model analysis on this run.');
    B=readAndVerifyBundle(bundleRoot);
    modelPath=fullfile(bundleRoot,'model_table_s2b.csv');
    MP=jsondecode(fileread(char(fullfile(bundleRoot,'model_provenance.json'))));
    MH=swir_presentation_io_v1('read',fullfile(bundleRoot,'model_output_file_hashes.csv'));
    modelMode="included_verified_SAM_integration_for_same_lock";
end
assert(isfield(MP,'SourceRunID')&&string(MP.SourceRunID)==runID&& ...
    isfield(MP,'Status')&&string(MP.Status)=="complete"&&isfield(MP,'PASS')&&logical(MP.PASS), ...
    'swirTables:Models','Model provenance is incomplete or belongs to another run.');
lockHash=swir_presentation_io_v1('sha256',fullfile(X.Run.LockedRoot,'LOCK.json'));
assert(isfield(MP,'LockSHA256')&&string(MP.LockSHA256)==lockHash, ...
    'swirTables:ModelLock','Model results do not refer to this exact locked analysis.');
assert(all(ismember({'Path','SHA256'},MH.Properties.VariableNames)), ...
    'swirTables:ModelManifest','Invalid model output manifest.');
row=MH(string(MH.Path)=="model_table_s2b.csv",:);
assert(height(row)==1 && string(row.SHA256)==swir_presentation_io_v1('sha256',modelPath), ...
    'swirTables:ModelHash','Model table differs from its completed integration manifest.');
Source.model_table_s2b=swir_presentation_io_v1('read',modelPath);
P=struct('DataMode',"locked_project_tables",'LockedRoot',string(X.Run.LockedRoot), ...
    'LockSHA256',lockHash,'CoreSourceFiles',X.SourceFiles,'CoreSourceSHA256',X.SourceHashes, ...
    'ModelDataMode',modelMode,'ModelProvenance',MP, ...
    'ModelTableSHA256',swir_presentation_io_v1('sha256',modelPath));
parent=fullfile(projectRoot,'tables','word_exports');
end

function M=readAndVerifyBundle(root)
path=fullfile(root,'table_source_manifest.json');
assert(isfile(path),'swirTables:Bundle',['For the code-only release, supply projectRoot, ' ...
    'runID and ModelResultsFolder. See this package''s README.md.']);
M=jsondecode(fileread(char(path)));
for k=1:numel(M.Files)
    f=M.Files(k);p=fullfile(root,string(f.File));
    assert(swir_presentation_io_v1('sha256',p)==string(f.SHA256), ...
        'swirTables:SourceHash','Source file differs from its supplied manifest: %s',char(p));
end
if isfield(M,'SupplementaryProvenanceFiles')
    for k=1:numel(M.SupplementaryProvenanceFiles)
        f=M.SupplementaryProvenanceFiles(k);p=fullfile(root,string(f.File));
        assert(swir_presentation_io_v1('sha256',p)==string(f.SHA256), ...
            'swirTables:SourceHash','Provenance file differs from its supplied manifest: %s',char(p));
    end
end
end
