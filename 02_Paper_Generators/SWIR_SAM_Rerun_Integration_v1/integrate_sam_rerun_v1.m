function Result=integrate_sam_rerun_v1(projectRoot,runID,maskInput,varargin)
%INTEGRATE_SAM_RERUN_V1 Score new masks, render S11 and write manuscript numbers.
%   Result=integrate_sam_rerun_v1(projectRoot,runID,maskInput)
%   No SAM inference or image processing is rerun. The current locked images
%   and human results are read; every output goes into a new model-results
%   directory. The final ReportZip includes scoring, panels and text updates.

codeRoot=string(fileparts(mfilename('fullpath')));
ip=inputParser;
addParameter(ip,'InventoryFile',fullfile(codeRoot,'rerun_mask_inventory.csv'),@(x)isscalar(string(x)));
addParameter(ip,'ProtocolNotes',"",@(x)isscalar(string(x)));
addParameter(ip,'Resolution',600,@(x)isnumeric(x)&&isscalar(x)&&x>=300);
parse(ip,varargin{:});O=ip.Results;
inventoryFile=string(O.InventoryFile);
assert(isfile(inventoryFile),'samrerun:Inventory', ...
    'Supply the audited rerun_mask_inventory.csv using InventoryFile.');
addpath(char(codeRoot),'-begin');
ModelReport=run_sam_rerun_integration_v1(projectRoot,runID,maskInput, ...
    'InventoryFile',inventoryFile,'ProtocolNotes',string(O.ProtocolNotes));
out=string(ModelReport.OutputFolder);
% Save scoring immediately so a future layout-only revision can reuse it.
save(char(fullfile(out,'ModelReport.mat')),'ModelReport','-v7');

FigureReport=export_figure_s11_complete_v2(projectRoot,runID,ModelReport, ...
    'Resolution',O.Resolution);
oldValues=fullfile(codeRoot,'reference','Table_S2B_old_model_values.csv');
if isfile(oldValues)
    ModelReport.PreviousManuscriptValuesFile=oldValues;
end
ManuscriptReport=write_sam_manuscript_updates_v1(out, ...
    FigureReport.Summary,FigureReport.ParticipantGain,ModelReport);
assert(ManuscriptReport.ModelsComplete24&&ManuscriptReport.TableS2BComplete, ...
    'samrerun:ManuscriptData','Not all model analyses required by the manuscript are complete.');

% Preserve the exact extension code with its results for later sharing.
repro=fullfile(out,'reproduction_code');mkdir(char(repro));
codeFiles=["integrate_sam_rerun_v1.m","run_sam_rerun_integration_v1.m", ...
    "export_figure_s11_complete_v2.m","write_sam_manuscript_updates_v1.m"];
for f=codeFiles
    [ok,msg]=copyfile(char(fullfile(codeRoot,f)),char(fullfile(repro,f)));
    assert(ok,'samrerun:CodeCopy','%s',msg);
end
[ok,msg]=copyfile(char(fullfile(out,'audit','rerun_mask_inventory.csv')), ...
    char(fullfile(repro,'rerun_mask_inventory.csv')));
assert(ok,'samrerun:CodeCopy','%s',msg);
referenceSource=fullfile(codeRoot,'reference');
if isfolder(referenceSource)
    [ok,msg]=copyfile(char(referenceSource),char(fullfile(repro,'reference')));
    assert(ok,'samrerun:ReferenceCopy','%s',msg);
end

Result=struct('PASS',true,'RunID',string(runID),'OutputFolder',out, ...
    'FigureFolder',string(FigureReport.OutputFolder), ...
    'ManuscriptFolder',string(ManuscriptReport.OutputRoot), ...
    'ReportZip',out+"_S11_and_manuscript.zip", ...
    'ModelReportFile',fullfile(out,'ModelReport.mat'), ...
    'ScoringReportZip',string(ModelReport.ReportZip), ...
    'ModelCount',4,'ParticipantsPerModel',24, ...
    'AllEightGainsPositive',ManuscriptReport.AllEightDefinitionsPositive, ...
    'AllEightHC3IntervalsIncludeZero',ManuscriptReport.AllEightHC3IntervalsIncludeZero, ...
    'TableS2BComplete',ManuscriptReport.TableS2BComplete, ...
    'ProtocolStatus',string(ManuscriptReport.ProtocolStatus), ...
    'ManuscriptDOCXModified',false,'LockedResultsModified',false);
save(char(fullfile(out,'integration_result.mat')), ...
    'Result','ModelReport','FigureReport','ManuscriptReport','-v7');
swir.write_json(fullfile(out,'integration_result.json'),Result);

% Record all completed extension artifacts, including the later figure and
% manuscript outputs. Keep the first scoring-only ZIP as a separate record.
entries=dir(fullfile(out,'**','*'));entries=entries(~[entries.isdir]);
Path=strings(numel(entries),1);SHA256=Path;
for j=1:numel(entries)
    p=string(fullfile(entries(j).folder,entries(j).name));
    Path(j)=replace(extractAfter(p,out+filesep),filesep,'/');SHA256(j)=swir.hash_file(p);
end
writetable(table(Path,SHA256),fullfile(out,'integration_file_hashes.csv'));
[parent,leaf]=fileparts(out);
zip(char(Result.ReportZip),{char(leaf)},char(parent));
assert(isfile(Result.ReportZip),'samrerun:ReportZip','The final report ZIP was not written.');

fprintf('\nSAM integration complete.\n');
fprintf('S11 panels: %s\n',char(Result.FigureFolder));
fprintf('Manuscript numbers: %s\n',char(Result.ManuscriptFolder));
fprintf('Final report ZIP:\n%s\n',char(Result.ReportZip));
end
