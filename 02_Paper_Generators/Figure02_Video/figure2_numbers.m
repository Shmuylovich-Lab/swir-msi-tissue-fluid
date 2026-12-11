function a = figure2_numbers(a)
%FIGURE2_NUMBERS Accept numeric or text columns without rounding doubles.
if isnumeric(a) || islogical(a)
    a = double(a);
else
    a = str2double(string(a));
end
a = a(:);
end
