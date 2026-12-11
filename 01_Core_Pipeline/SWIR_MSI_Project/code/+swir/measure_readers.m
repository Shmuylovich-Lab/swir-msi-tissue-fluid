function readers = measure_readers(C)
%MEASURE_READERS Include models only when their IDs are explicitly configured.
readers = string(C.Readers(:));
if isfield(C,'ModelReaders') && ~isempty(C.ModelReaders)
    readers = [readers; string(C.ModelReaders(:))];
end
assert(numel(unique(readers))==numel(readers),'swir:Readers','Duplicate reader IDs.');
end
