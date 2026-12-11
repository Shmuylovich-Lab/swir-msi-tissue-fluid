function Report = check_swir_word_writer_v1
%CHECK_SWIR_WORD_WRITER_V1 Check UTF-8, package paths and overwrite protection.
%   This fast local check creates a temporary two-row Word table, inspects
%   the package, and removes its temporary folder. It does not need Word or
%   open a GUI. Run once after installing this standalone export package.

folder = tempname;
[ok,msg] = mkdir(folder); assert(ok, '%s', msg);
cleanup = onCleanup(@() removeFixture(folder)); %#ok<NASGU>
file = fullfile(folder, 'fixture.docx');
T = struct;
T.Title = 'Table S1. Export check';
T.Headers = {'Outcome','Estimate [95% CI]'};
T.Rows = {'ΔE < 10° & ROI', sprintf('+3.38\n[0.85, 5.92]'); ...
          'Quoted "ROI"', '−0.279'};
T.Notes = {'The dash is an en–dash; subtraction is −; a note is editable text.'};
T.Widths = [3,3.5];
write_swir_docx_tables_v1(file, T, 'DocumentTitle', 'Native Word check');

copyfile(file, fullfile(folder, 'inspect.zip'));
unzipped = fullfile(folder, 'unpacked');
unzip(fullfile(folder,'inspect.zip'), unzipped);
required = {'[Content_Types].xml','_rels/.rels','word/document.xml', ...
    'word/styles.xml','word/settings.xml','word/_rels/document.xml.rels', ...
    'docProps/core.xml','docProps/app.xml'};
for k = 1:numel(required)
    assert(isfile(fullfile(unzipped, required{k})), 'swir:WordCheckPaths', ...
        'Word part was not stored at the package root: %s', required{k});
end
[fid,msg] = fopen(fullfile(unzipped,'word','document.xml'),'rb');
assert(fid ~= -1, '%s', msg);
closer = onCleanup(@() fclose(fid));
bytes = fread(fid, Inf, '*uint8')';
clear closer
xml = native2unicode(bytes, 'UTF-8');
assert(contains(xml, 'ΔE &lt; 10° &amp; ROI'), 'swir:WordCheckUnicode', ...
    'Unicode or XML entity escaping did not survive export.');
assert(contains(xml, '&quot;ROI&quot;'), 'swir:WordCheckQuotes', 'Quotes were not escaped.');
assert(contains(xml, '−0.279') && contains(xml, 'en–dash'), 'swir:WordCheckUnicode', ...
    'The mathematical minus or en-dash did not survive export.');
assert(contains(xml, '<w:br/>'), 'swir:WordCheckBreak', 'Cell line breaks were not exported.');
assert(numel(strfind(xml,'<w:tblHeader/>')) == 1, 'swir:WordCheckHeader', ...
    'The repeating table header is missing.');
assert(numel(strfind(xml,'<w:cantSplit/>')) == 3, 'swir:WordCheckRows', ...
    'The header and two data rows must each have no-split metadata.');

refused = false;
try
    write_swir_docx_tables_v1(file, T);
catch ME
    refused = strcmp(ME.identifier, 'swir:WordExists');
    if ~refused, rethrow(ME); end
end
assert(refused, 'swir:WordCheckOverwrite', 'An existing output was not protected.');
Report = struct('PASS',true,'PackageParts',numel(required), ...
    'UnicodeAndEscaping',true,'CellLineBreaks',true, ...
    'RepeatedHeader',true,'UnsplitRows',true,'OverwriteProtection',true);
disp(Report)
end

function removeFixture(folder)
if isfolder(folder)
    try
        rmdir(folder, 's');
    catch
    end
end
end
