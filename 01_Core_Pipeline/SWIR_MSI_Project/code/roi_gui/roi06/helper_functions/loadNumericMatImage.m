function img = loadNumericMatImage(filePath)
%LOADNUMERICMATIMAGE Load numeric image from .mat file.
%
% Priority:
%   1. load(file).img        historical image field
%   2. importdata(file)      if numeric
%   3. first numeric field   fallback for diagnostics/robustness
%
% Output:
%   double squeezed image matrix.

    filePath = char(filePath);

    S = load(filePath);

    if isfield(S, "img") && isnumeric(S.img) && ~isempty(S.img)
        img = double(squeeze(S.img));
        return
    end

    try
        tmp = importdata(filePath);

        if isnumeric(tmp) && ~isempty(tmp)
            img = double(squeeze(tmp));
            return
        end
    catch
        % Continue to fallback below.
    end

    fns = fieldnames(S);

    for i = 1:numel(fns)

        val = S.(fns{i});

        if isnumeric(val) && ~isempty(val)
            img = double(squeeze(val));
            return
        end

        if isstruct(val)

            subFields = fieldnames(val);

            for j = 1:numel(subFields)

                subVal = val.(subFields{j});

                if isnumeric(subVal) && ~isempty(subVal)
                    img = double(squeeze(subVal));
                    return
                end
            end
        end
    end

    error("No numeric image matrix found in file: %s", filePath);
end