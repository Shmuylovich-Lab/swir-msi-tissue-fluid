function outputFile = write_swir_docx_tables_v1(outputFile, Tables, varargin)
%WRITE_SWIR_DOCX_TABLES_V1 Write editable Word tables using base MATLAB.
%   write_swir_docx_tables_v1(FILE,TABLES) creates a NEW .docx file. It needs
%   no Word installation, COM automation, Report Generator, or Python.
%
%   TABLES is a struct array with these fields:
%     Title           Table heading (character vector or string scalar).
%     Headers         1-by-N cell array of text or string vector.
%     Rows            M-by-N cell array of text or string matrix.
%     Notes           Text vector; each element becomes a note paragraph.
%     Widths          Optional N column widths in inches, summing to 6.5.
%     PageBreakBefore Optional logical scalar; ignored for the first table.
%     Alignments      Optional N entries: 'left', 'center', or 'right'.
%   Numeric displays must already be formatted in Rows. A newline in a cell
%   creates a Word line break, e.g. an estimate above its confidence interval.
%
%   Name-value options:
%     DocumentTitle   Optional document title, default ''.
%     FontName        Default 'Times New Roman'.
%     FontSize        Default 10.5 points (also applies to table notes).
%
%   Pages are US Letter portrait with one-inch margins. Tables have native
%   editable cells, deliberate column widths, repeated gray header rows,
%   and unsplit data rows. Existing output files are never overwritten.

ip = inputParser;
ip.FunctionName = mfilename;
addParameter(ip, 'DocumentTitle', '', @isTextScalar);
addParameter(ip, 'FontName', 'Times New Roman', @isTextScalar);
addParameter(ip, 'FontSize', 10.5, ...
    @(x) isnumeric(x) && isscalar(x) && isreal(x) && isfinite(x) && x >= 6 && x <= 36);
parse(ip, varargin{:});
opt = ip.Results;
outputFile = textScalar(outputFile, 'outputFile');
[parent, ~, ext] = fileparts(outputFile);
assert(strcmpi(ext, '.docx'), 'swir:WordExtension', 'Output must have a .docx extension.');
assert(~isfile(outputFile) && ~isfolder(outputFile), 'swir:WordExists', ...
    'Output already exists; choose a new output file: %s', outputFile);
assert(isstruct(Tables) && ~isempty(Tables), 'swir:WordTables', ...
    'Tables must be a nonempty struct array.');
assert(all(isfield(Tables, {'Title','Headers','Rows','Notes'})), 'swir:WordFields', ...
    'Every table requires Title, Headers, Rows, and Notes.');
fontName = textScalar(opt.FontName, 'FontName');
assert(~isempty(strtrim(fontName)), 'swir:WordFont', 'FontName cannot be empty.');
fontSize = round(2 * opt.FontSize); % Word font sizes are stored as half-points.
documentTitle = textScalar(opt.DocumentTitle, 'DocumentTitle');

% Validate and format everything before creating an output directory/file.
body = '';
if ~isempty(documentTitle)
    body = paragraph(documentTitle, 'Title', false, true, false, 'left', fontSize);
end
for k = 1:numel(Tables)
    T = Tables(k);
    title = textScalar(T.Title, sprintf('Tables(%d).Title', k));
    headers = textCells(T.Headers, sprintf('Tables(%d).Headers', k));
    assert(isvector(headers) && ~isempty(headers), 'swir:WordHeaders', ...
        'Table %d must have a nonempty header vector.', k);
    headers = reshape(headers, 1, []);
    rows = textCells(T.Rows, sprintf('Tables(%d).Rows', k));
    ncol = numel(headers);
    assert(ismatrix(rows) && size(rows,1) >= 1 && size(rows,2) == ncol, ...
        'swir:WordRows', 'Table %d Rows must be nonempty and have %d columns.', k, ncol);
    notes = textCells(T.Notes, sprintf('Tables(%d).Notes', k));
    assert(isvector(notes) || isempty(notes), 'swir:WordNotes', 'Notes must be a text vector.');
    if isfield(T, 'Widths') && ~isempty(T.Widths)
        widths = T.Widths;
        assert(isnumeric(widths) && isvector(widths) && numel(widths) == ncol && ...
            all(isfinite(widths)) && all(widths > 0) && abs(sum(widths)-6.5) < 1e-6, ...
            'swir:WordWidths', 'Table %d Widths must contain %d positive inches summing to 6.5.', k, ncol);
        widths = round(1440 * reshape(widths,1,[]));
    else
        widths = repmat(floor(9360/ncol), 1, ncol);
    end
    widths(end) = widths(end) + 9360 - sum(widths);
    pageBreak = false;
    if isfield(T, 'PageBreakBefore') && ~isempty(T.PageBreakBefore)
        assert(islogical(T.PageBreakBefore) && isscalar(T.PageBreakBefore), ...
            'swir:WordPageBreak', 'PageBreakBefore must be a logical scalar.');
        pageBreak = T.PageBreakBefore && k > 1;
    end
    align = inferAlignments(rows);
    if isfield(T, 'Alignments') && ~isempty(T.Alignments)
        align = textCells(T.Alignments, 'Alignments');
        assert(isvector(align) && numel(align) == ncol && ...
            all(ismember(align, {'left','center','right'})), ...
            'swir:WordAlignment', 'Alignments must contain left, center, or right for each column.');
        align = reshape(align,1,[]);
    end
    body = [body, paragraph(title, 'Heading1', true, true, pageBreak, 'left', fontSize), ...
        tableXml(headers, rows, widths, align, fontSize)]; %#ok<AGROW>
    % A paragraph after each table also ensures a valid body ending in Word.
    if isempty(notes)
        body = [body, paragraph('', 'Normal', false, false, false, 'left', fontSize)]; %#ok<AGROW>
    else
        for j = 1:numel(notes)
            body = [body, paragraph(notes{j}, 'TableNote', false, false, false, 'left', fontSize)]; %#ok<AGROW>
        end
    end
end

declaration = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
ns = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
document = [declaration, '<w:document xmlns:w="', ns, '"><w:body>', body, ...
    '<w:sectPr><w:pgSz w:w="12240" w:h="15840"/>', ...
    '<w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440" ', ...
    'w:header="720" w:footer="720" w:gutter="0"/></w:sectPr></w:body></w:document>'];
font = xmlEscape(fontName);
runDefaults = sprintf(['<w:rFonts w:ascii="%s" w:hAnsi="%s" w:eastAsia="%s" w:cs="%s"/>', ...
    '<w:color w:val="000000"/><w:sz w:val="%d"/><w:szCs w:val="%d"/>'], ...
    font, font, font, font, fontSize, fontSize);
styles = [declaration, '<w:styles xmlns:w="', ns, '">', ...
    '<w:docDefaults><w:rPrDefault><w:rPr>', runDefaults, '</w:rPr></w:rPrDefault>', ...
    '<w:pPrDefault><w:pPr><w:spacing w:after="80" w:line="240" w:lineRule="auto"/>', ...
    '<w:widowControl/></w:pPr></w:pPrDefault></w:docDefaults>', ...
    '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/>', ...
    '<w:qFormat/><w:rPr>', runDefaults, '</w:rPr></w:style>', ...
    '<w:style w:type="paragraph" w:styleId="Title"><w:name w:val="Title"/>', ...
    '<w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/>', ...
    '<w:pPr><w:keepNext/><w:spacing w:after="160"/></w:pPr>', ...
    '<w:rPr><w:b/><w:sz w:val="30"/><w:szCs w:val="30"/></w:rPr></w:style>', ...
    '<w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/>', ...
    '<w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/>', ...
    '<w:pPr><w:keepNext/><w:keepLines/><w:spacing w:before="160" w:after="100"/>', ...
    '<w:outlineLvl w:val="0"/></w:pPr>', ...
    '<w:rPr><w:b/><w:sz w:val="24"/><w:szCs w:val="24"/></w:rPr></w:style>', ...
    '<w:style w:type="paragraph" w:styleId="TableNote"><w:name w:val="Table Note"/>', ...
    '<w:basedOn w:val="Normal"/><w:pPr><w:spacing w:before="80" w:after="80"/>', ...
    '</w:pPr></w:style></w:styles>'];
settings = [declaration, '<w:settings xmlns:w="', ns, '"><w:zoom w:percent="100"/>', ...
    '<w:compat><w:compatSetting w:name="compatibilityMode" ', ...
    'w:uri="http://schemas.microsoft.com/office/word" w:val="15"/></w:compat></w:settings>'];
types = [declaration, '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">', ...
    '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>', ...
    '<Default Extension="xml" ContentType="application/xml"/>', ...
    '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>', ...
    '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>', ...
    '<Override PartName="/word/settings.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.settings+xml"/>', ...
    '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>', ...
    '<Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/></Types>'];
rootRels = [declaration, '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">', ...
    '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>', ...
    '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>', ...
    '<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" Target="docProps/app.xml"/></Relationships>'];
docRels = [declaration, '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">', ...
    '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>', ...
    '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/settings" Target="settings.xml"/></Relationships>'];
core = [declaration, '<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" ', ...
    'xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>', xmlEscape(documentTitle), ...
    '</dc:title><dc:creator>SWIR MSI analysis</dc:creator></cp:coreProperties>'];
app = [declaration, '<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties">', ...
    '<Application>SWIR MSI MATLAB table exporter</Application></Properties>'];

stage = tempname;
[ok,msg] = mkdir(stage); assert(ok, 'swir:WordTemp', '%s', msg);
cleanup = onCleanup(@() removeStage(stage)); %#ok<NASGU>
parts = {'[Content_Types].xml','_rels/.rels','word/document.xml', ...
    'word/styles.xml','word/settings.xml','word/_rels/document.xml.rels', ...
    'docProps/core.xml','docProps/app.xml'};
contents = {types,rootRels,document,styles,settings,docRels,core,app};
for j = 1:numel(parts)
    destination = fullfile(stage, parts{j});
    folder = fileparts(destination);
    if ~isfolder(folder)
        [ok,msg] = mkdir(folder); assert(ok, 'swir:WordTemp', '%s', msg);
    end
    writeUtf8(destination, contents{j});
end
% The third zip argument makes these names relative to stage; no outer
% staging directory is placed around [Content_Types].xml or word/.
zipFile = fullfile(stage, 'document.zip');
zip(zipFile, parts, stage);
assert(isfile(zipFile), 'swir:WordZip', 'The DOCX ZIP archive was not created.');
if ~isempty(parent) && ~isfolder(parent)
    [ok,msg] = mkdir(parent); assert(ok, 'swir:WordFolder', '%s', msg);
end
assert(~isfile(outputFile) && ~isfolder(outputFile), 'swir:WordExists', ...
    'Output appeared during export; it was not overwritten: %s', outputFile);
[ok,msg] = movefile(zipFile, outputFile);
assert(ok, 'swir:WordMove', 'Could not place the Word file: %s', msg);
end

function xml = tableXml(headers, rows, widths, align, fontSize)
xml = ['<w:tbl><w:tblPr><w:tblW w:w="9360" w:type="dxa"/>', ...
    '<w:jc w:val="left"/><w:tblInd w:w="0" w:type="dxa"/>', ...
    '<w:tblBorders><w:top w:val="single" w:sz="6" w:color="B7B7B7"/>', ...
    '<w:left w:val="nil"/><w:bottom w:val="single" w:sz="6" w:color="B7B7B7"/>', ...
    '<w:right w:val="nil"/><w:insideH w:val="single" w:sz="4" w:color="D9D9D9"/>', ...
    '<w:insideV w:val="nil"/></w:tblBorders><w:tblLayout w:type="fixed"/>', ...
    '<w:tblCellMar><w:top w:w="65" w:type="dxa"/><w:left w:w="80" w:type="dxa"/>', ...
    '<w:bottom w:w="65" w:type="dxa"/><w:right w:w="80" w:type="dxa"/></w:tblCellMar>', ...
    '<w:tblLook w:val="04A0" w:firstRow="1" w:lastRow="0" w:firstColumn="0" ', ...
    'w:lastColumn="0" w:noHBand="1" w:noVBand="1"/></w:tblPr><w:tblGrid>'];
for j = 1:numel(widths)
    xml = [xml, sprintf('<w:gridCol w:w="%d"/>', widths(j))]; %#ok<AGROW>
end
xml = [xml, '</w:tblGrid>'];
allRows = [headers; rows];
for i = 1:size(allRows,1)
    header = i == 1;
    xml = [xml, '<w:tr><w:trPr><w:cantSplit/>']; %#ok<AGROW>
    if header, xml = [xml, '<w:tblHeader/>']; end %#ok<AGROW>
    xml = [xml, '</w:trPr>']; %#ok<AGROW>
    for j = 1:size(allRows,2)
        cellPr = sprintf('<w:tcPr><w:tcW w:w="%d" w:type="dxa"/>', widths(j));
        if header, cellPr = [cellPr, '<w:shd w:val="clear" w:color="auto" w:fill="E7E6E6"/>']; end %#ok<AGROW>
        cellPr = [cellPr, '<w:vAlign w:val="top"/></w:tcPr>'];
        xml = [xml, '<w:tc>', cellPr, ...
            paragraph(allRows{i,j}, 'Normal', header, header, false, align{j}, fontSize, true), ...
            '</w:tc>']; %#ok<AGROW>
    end
    xml = [xml, '</w:tr>']; %#ok<AGROW>
end
xml = [xml, '</w:tbl>'];
end

function xml = paragraph(text, style, bold, keepNext, pageBreak, alignment, fontSize, inTable)
if nargin < 8, inTable = false; end
props = ['<w:pPr><w:pStyle w:val="', style, '"/>'];
if keepNext, props = [props, '<w:keepNext/>']; end
if pageBreak, props = [props, '<w:pageBreakBefore/>']; end
if inTable
    props = [props, '<w:spacing w:before="0" w:after="0" w:line="240" w:lineRule="auto"/>'];
end
props = [props, '<w:jc w:val="', alignment, '"/></w:pPr>'];
runPr = '<w:rPr>';
if bold, runPr = [runPr, '<w:b/><w:bCs/>']; end
% Title/heading sizes are inherited from their native paragraph styles.
if ~any(strcmp(style, {'Title','Heading1'}))
    runPr = [runPr, sprintf('<w:sz w:val="%d"/><w:szCs w:val="%d"/>', fontSize, fontSize)];
end
runPr = [runPr, '</w:rPr>'];
text = strrep(text, char([13 10]), char(10));
text = strrep(text, char(13), char(10));
lines = strsplit(text, char(10), 'CollapseDelimiters', false);
run = '';
for j = 1:numel(lines)
    if j > 1, run = [run, '<w:br/>']; end %#ok<AGROW>
    run = [run, '<w:t xml:space="preserve">', xmlEscape(lines{j}), '</w:t>']; %#ok<AGROW>
end
xml = ['<w:p>', props, '<w:r>', runPr, run, '</w:r></w:p>'];
end

function align = inferAlignments(rows)
align = repmat({'left'}, 1, size(rows,2));
for j = 1:size(rows,2)
    v = rows(:,j);
    present = ~cellfun(@(s) isempty(strtrim(s)), v);
    v = v(present);
    numericLike = cellfun(@(s) ~isempty(regexp(strtrim(s), '^[0-9+\-−\[\(]', 'once')) || ...
        any(strcmp(strtrim(s), {'—','–','-'})), v);
    if ~isempty(v) && all(numericLike), align{j} = 'right'; end
end
end

function tf = isTextScalar(x)
tf = (ischar(x) && (isrow(x) || isempty(x))) || (isstring(x) && isscalar(x) && ~ismissing(x));
end

function x = textScalar(x, label)
assert(isTextScalar(x), 'swir:WordText', '%s must be text without missing values.', label);
x = char(x);
codes = double(x);
assert(~any((codes < 32 & ~ismember(codes,[9 10 13])) | codes == 65534 | codes == 65535), ...
    'swir:WordControl', '%s contains an invalid XML control character.', label);
end

function C = textCells(x, label)
if isempty(x), C = cell(size(x)); return; end
if isstring(x)
    assert(~any(ismissing(x(:))), 'swir:WordMissing', '%s contains a missing string.', label);
    C = cellstr(x);
elseif ischar(x) && isrow(x)
    C = {x};
elseif iscell(x)
    C = x;
else
    error('swir:WordTextArray', '%s must be a cell array of text or string array.', label);
end
for j = 1:numel(C), C{j} = textScalar(C{j}, label); end
end

function x = xmlEscape(x)
x = strrep(x, '&', '&amp;');
x = strrep(x, '<', '&lt;');
x = strrep(x, '>', '&gt;');
x = strrep(x, '"', '&quot;');
x = strrep(x, '''', '&apos;');
end

function writeUtf8(file, text)
[fid,msg] = fopen(file, 'w', 'n', 'UTF-8');
assert(fid ~= -1, 'swir:WordWrite', 'Cannot open XML part: %s', msg);
cleanup = onCleanup(@() fclose(fid)); %#ok<NASGU>
count = fprintf(fid, '%s', text);
[message, number] = ferror(fid);
assert(count > 0 && number == 0, 'swir:WordWrite', 'Could not write XML part: %s', message);
end

function removeStage(stage)
if isfolder(stage)
    try
        rmdir(stage, 's');
    catch
        % Temporary-file cleanup must not mask a useful export error.
    end
end
end
