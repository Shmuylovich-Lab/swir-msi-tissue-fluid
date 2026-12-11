% Generate Figure S11 and the manuscript tables from independently supplied
% model masks, their audited inventory and the populated locked project.

samPackageRoot=fileparts(mfilename('fullpath'));
addpath(samPackageRoot,'-begin');
runID='pure_v1_20261206_040628_b716861c';
releaseRoot=fileparts(fileparts(samPackageRoot));
projectRoot=fullfile(releaseRoot,'01_Core_Pipeline','SWIR_MSI_Project');
if ~isfile(fullfile(projectRoot,'tables','locked',runID,'LOCK.json'))
    projectRoot=fullfile(fileparts(samPackageRoot),'SWIR_MSI_Project');
end
if ~isfile(fullfile(projectRoot,'tables','locked',runID,'LOCK.json'))
    projectRoot=uigetdir(pwd,'Select SWIR_MSI_Project containing the completed study run');
    assert(~isequal(projectRoot,0),'No project folder selected.');
end
samMaskInput=fullfile(samPackageRoot,'inputs','v2_Run.zip');
if ~isfile(samMaskInput)
    [maskName,maskFolder]=uigetfile('*.zip','Select the audited model-mask ZIP');
    assert(~isequal(maskName,0),'No model mask ZIP selected.');
    samMaskInput=fullfile(maskFolder,maskName);
end
samInventory=fullfile(samPackageRoot,'rerun_mask_inventory.csv');
if ~isfile(samInventory)
    [inventoryName,inventoryFolder]=uigetfile('*.csv','Select the matching rerun_mask_inventory.csv');
    assert(~isequal(inventoryName,0),'No mask inventory selected.');
    samInventory=fullfile(inventoryFolder,inventoryName);
end
Result=integrate_sam_rerun_v1(projectRoot,runID,samMaskInput,'InventoryFile',samInventory);
disp(Result.ReportZip)
