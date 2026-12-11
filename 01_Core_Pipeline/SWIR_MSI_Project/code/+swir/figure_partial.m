function R = figure_partial(R,reason)
%FIGURE_PARTIAL Record incomplete manuscript coverage without hiding outputs.
R.Status='partial';R.IncompleteReason=string(reason);
swir.write_json(fullfile(R.OutputFolder,'export_manifest.json'),R);
end
