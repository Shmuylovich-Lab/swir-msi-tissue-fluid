function value = read_json(path)
%READ_JSON Decode a UTF-8 JSON file.
if ~isfile(path), error('swir:MissingFile','Missing JSON file: %s',path); end
value=jsondecode(fileread(path));
end
