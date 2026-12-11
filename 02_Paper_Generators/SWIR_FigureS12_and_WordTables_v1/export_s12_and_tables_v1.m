function Report = export_s12_and_tables_v1(projectRoot,runID,varargin)
%EXPORT_S12_AND_TABLES_V1 Create S12 panels and editable S1-S3 Word tables.
%   R=export_s12_and_tables_v1(projectRoot,runID, ...
%       'ModelResultsFolder',folder) uses the locked run and its SAM scores.
%   Zero-argument use requires both separately supplied numeric bundles.
%   Optional 'OutputFolder' creates one organized new export folder.
%   Optional 'ModelResultsFolder' identifies a completed SAM scoring folder.
%   Optional 'Resolution',600 controls PNG quality; PDFs/SVGs are vector.
if nargin<1,projectRoot="";end
if nargin<2,runID="pure_v1_20261206_040628_b716861c";end
ip=inputParser;textscalar=@(x)ischar(x)||(isstring(x)&&isscalar(x));
addParameter(ip,'OutputFolder',"",textscalar);
addParameter(ip,'ModelResultsFolder',"",textscalar);
addParameter(ip,'Resolution',600,@(x)isnumeric(x)&&isscalar(x)&&isfinite(x)&&x>=300&&x==fix(x));
parse(ip,varargin{:});O=ip.Results;
base=string(fileparts(mfilename('fullpath')));
% Check that the requested input mode exists before creating an export folder.
if strlength(string(projectRoot)) == 0
    assert(isfile(fullfile(base,'source_data','s12','bundle_manifest.json')) && ...
        isfile(fullfile(base,'source_data','table_source_manifest.json')), ...
        'swirTables:Bundle', ['For the code-only release, supply projectRoot, runID ' ...
        'and ModelResultsFolder. See this package''s README.md.']);
elseif strlength(string(O.ModelResultsFolder)) == 0
    assert(isfile(fullfile(base,'source_data','table_source_manifest.json')), ...
        'swirTables:ModelSource', 'Supply ModelResultsFolder for the completed SAM scoring results.');
end
out=swir_presentation_io_v1('newfolder',fullfile(base,'exports'),'S12_and_WordTables_v1',O.OutputFolder);
Figure=export_figure_s12_classic_v1(projectRoot,runID, ...
    'OutputFolder',fullfile(out,'Figure_S12'),'Resolution',O.Resolution);
Tables=export_supplement_tables_word_v1(projectRoot,runID, ...
    'OutputFolder',fullfile(out,'Word_Tables'),'ModelResultsFolder',O.ModelResultsFolder);
Report=struct('Status',"complete",'RunID',string(runID),'OutputFolder',out, ...
    'FigureS12',Figure,'WordTables',Tables);
swir_presentation_io_v1('json',fullfile(out,'export_report.json'),Report);
fprintf('\nALL EXPORTS COMPLETE\n%s\n',char(out));
end
