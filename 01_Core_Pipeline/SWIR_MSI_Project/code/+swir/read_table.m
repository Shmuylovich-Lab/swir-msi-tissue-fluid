function T = read_table(path)
%READ_TABLE Import project CSVs with an explicit header and column delimiter.
% Project CSV contract: UTF-8, comma separated, header on line 1, data on
% line 2 onward. Do not let automatic header detection consume sparse rows.
% Identifier/path columns remain strings, including entirely empty columns.
if ~isfile(path),error('swir:MissingFile','Missing table: %s',path);end
[~,~,ext]=fileparts(path);
if strcmpi(ext,'.csv')
    opts=detectImportOptions(path,'FileType','text','Delimiter',',', ...
        'ReadVariableNames',true,'VariableNamesLine',1, ...
        'VariableNamingRule','preserve','TextType','string','Encoding','UTF-8');
    opts.DataLines=[2 Inf];
    opts.VariableNamesLine=1;
    opts.VariableUnitsLine=0;
    opts.VariableDescriptionsLine=0;
    opts.RowNamesColumn=0;
    opts.ConsecutiveDelimitersRule='split';
    opts.LeadingDelimitersRule='keep';
    opts.TrailingDelimitersRule='keep';
else
    opts=detectImportOptions(path,'VariableNamingRule','preserve','TextType','string');
end
names=string(opts.VariableNames);
textcols=endsWith(names,["ID","Hash","SHA256","File","Folder","Path","Name","Variable", ...
    "Status","Method","Message","UTC"]) | ...
    ismember(names,["Subject","ReaderID","Timepoint","Condition","Group", ...
    "Status","Message","Stage","Notes","SourceKind","SourceDescription", ...
    "Scope","Metric","Direction","Format","InputStack","Role","Comparison","ModelFamily","InputCondition", ...
    "Timepoints","Subjects","Readers","DisplayFingerprint","SupportFingerprint"]);
if any(textcols),opts=setvartype(opts,cellstr(names(textcols)),'string');end
T=readtable(path,opts);
for k=1:width(T)
    if iscellstr(T.(k)),T.(k)=string(T.(k));end
    if isstring(T.(k)),T.(k)(ismissing(T.(k)))="";end
end
end
