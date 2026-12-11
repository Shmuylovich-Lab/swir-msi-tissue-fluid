function timestampInfo = getHistoricalTimestampFolders(subjectFolder)
%GETHISTORICALTIMESTAMPFOLDERS Return timestamp folders in historical dir order.
%
% Historical Final_RGB_Construction used dir order and incremented num_set as it
% encountered folders containing "-". We preserve that behavior here because
% historical special cases depend on num_set.

    d = dir(char(subjectFolder));
    d = d(~ismember({d.name}, {'.','..'}));

    NumSet = [];
    TimestampFolder = strings(0,1);
    FullPath = strings(0,1);

    lenRuns = 0;

    for ix = 1:length(d)

        folderName = string(d(ix).name);

        if d(ix).isdir && contains(folderName, "-")

            lenRuns = lenRuns + 1;

            NumSet(end+1,1) = lenRuns;
            TimestampFolder(end+1,1) = folderName;
            FullPath(end+1,1) = string(fullfile(d(ix).folder, d(ix).name));

        end
    end

    timestampInfo = table( ...
        NumSet, ...
        cellstr(TimestampFolder), ...
        cellstr(FullPath), ...
        'VariableNames', {'NumSet', 'TimestampFolder', 'FullPath'});
end