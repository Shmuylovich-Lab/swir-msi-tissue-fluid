function analysis_validate_statistics(Run)
%ANALYSIS_VALIDATE_STATISTICS Preserve the analysis-to-lock provenance chain.
swir.analysis_validate_measurements(Run);
path=fullfile(Run.WorkingRoot,'statistics_manifest.json');
assert(isfile(path),'swir:StatisticsManifest','Statistics manifest missing; rerun run_04_analyze.');
M=swir.read_json(path);
assert(string(M.RunID)==string(Run.ID)&&string(M.CodeHash)==string(Run.CodeHash)&& ...
    string(M.ConfigHash)==string(Run.ConfigHash),'swir:StatisticsRun','Statistics provenance differs from this run.');
assert(string(M.MeasurementManifestSHA256)==string(swir.hash_file(fullfile(Run.WorkingRoot,'measurement_manifest.json'))), ...
    'swir:StatisticsInputChanged','Measurement output changed after statistics were computed.');
for j=1:numel(M.Files)
    f=fullfile(Run.WorkingRoot,string(M.Files(j).Name));
    assert(isfile(f)&&string(swir.hash_file(f))==string(M.Files(j).SHA256), ...
        'swir:StatisticsTableChanged','Stage-04 table changed: %s. Rerun statistics rather than editing numeric CSVs.',f);
end
end
