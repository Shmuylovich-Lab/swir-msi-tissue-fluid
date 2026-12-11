function analysis_validate_measurements(Run)
%ANALYSIS_VALIDATE_MEASUREMENTS Statistics must use unedited stage-03 outputs.
path=fullfile(Run.WorkingRoot,'measurement_manifest.json');
assert(isfile(path),'swir:MeasurementManifest','Measurement manifest missing; rerun run_03_measure.');
M=swir.read_json(path);
assert(string(M.RunID)==string(Run.ID)&&string(M.CodeHash)==string(Run.CodeHash)&& ...
    string(M.ConfigHash)==string(Run.ConfigHash),'swir:MeasurementRun','Measurement provenance differs from this run.');
assert(string(M.ImagesIndexSHA256)==string(swir.hash_file(fullfile(Run.ProcessedRoot,'images_index.csv'))) && ...
    string(M.ROIsIndexSHA256)==string(swir.hash_file(fullfile(Run.ProcessedRoot,'rois_index.csv'))), ...
    'swir:MeasurementSourcesChanged','Processing/ROI indexes changed after measurement.');
for j=1:numel(M.Files)
    f=fullfile(Run.WorkingRoot,string(M.Files(j).Name));
    assert(isfile(f)&&string(swir.hash_file(f))==string(M.Files(j).SHA256), ...
        'swir:MeasurementTableChanged','Stage-03 table changed: %s. Rerun measurement rather than editing numeric CSVs.',f);
end
end
