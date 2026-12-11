"""Optional Python rendering of the same table specification as the MATLAB writer.

This standard-library-only utility provides native editable DOCX files. It
formats precomputed, source-backed display cells; it does not recompute any
statistics. MATLAB users can use write_swir_docx_tables_v1.m instead.

Example:
    python render_swir_tables_word.py --spec /path/to/table_specifications.json --output-dir word_tables
"""
from __future__ import annotations

import argparse
import json
import math
import re
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

DECL = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
W = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main'


def xml_escape(value: str) -> str:
    if not isinstance(value, str):
        raise TypeError('Table content must already be formatted as text.')
    if any((ord(c) < 32 and c not in '\t\n\r') or ord(c) in (65534, 65535) for c in value):
        raise ValueError('Invalid XML control character in text.')
    return value.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;').replace('"', '&quot;').replace("'", '&apos;')


def paragraph(text: str, style: str = 'Normal', bold: bool = False,
              keep_next: bool = False, page_break: bool = False,
              alignment: str = 'left', font_size: int = 21, in_table: bool = False) -> str:
    props = f'<w:pPr><w:pStyle w:val="{style}"/>'
    if keep_next:
        props += '<w:keepNext/>'
    if page_break:
        props += '<w:pageBreakBefore/>'
    if in_table:
        props += '<w:spacing w:before="0" w:after="0" w:line="240" w:lineRule="auto"/>'
    props += f'<w:jc w:val="{alignment}"/></w:pPr>'
    run_props = '<w:rPr>' + ('<w:b/><w:bCs/>' if bold else '')
    if style not in ('Title', 'Heading1'):
        run_props += f'<w:sz w:val="{font_size}"/><w:szCs w:val="{font_size}"/>'
    run_props += '</w:rPr>'
    lines = text.replace('\r\n', '\n').replace('\r', '\n').split('\n')
    runs = '<w:br/>'.join(f'<w:t xml:space="preserve">{xml_escape(line)}</w:t>' for line in lines)
    return f'<w:p>{props}<w:r>{run_props}{runs}</w:r></w:p>'


def infer_alignments(rows: list[list[str]]) -> list[str]:
    result = []
    for column in zip(*rows):
        values = [v.strip() for v in column if v.strip()]
        numeric = bool(values) and all(re.match(r'^[0-9+\-−\[\(]', v) or v in ('—', '–', '-') for v in values)
        result.append('right' if numeric else 'left')
    return result


def table_xml(headers: list[str], rows: list[list[str]], widths: list[int],
              align: list[str], font_size: int) -> str:
    parts = ['<w:tbl><w:tblPr><w:tblW w:w="9360" w:type="dxa"/>',
             '<w:jc w:val="left"/><w:tblInd w:w="0" w:type="dxa"/>',
             '<w:tblBorders><w:top w:val="single" w:sz="6" w:color="B7B7B7"/>',
             '<w:left w:val="nil"/><w:bottom w:val="single" w:sz="6" w:color="B7B7B7"/>',
             '<w:right w:val="nil"/><w:insideH w:val="single" w:sz="4" w:color="D9D9D9"/>',
             '<w:insideV w:val="nil"/></w:tblBorders><w:tblLayout w:type="fixed"/>',
             '<w:tblCellMar><w:top w:w="65" w:type="dxa"/><w:left w:w="80" w:type="dxa"/>',
             '<w:bottom w:w="65" w:type="dxa"/><w:right w:w="80" w:type="dxa"/></w:tblCellMar>',
             '<w:tblLook w:val="04A0" w:firstRow="1" w:lastRow="0" w:firstColumn="0" ',
             'w:lastColumn="0" w:noHBand="1" w:noVBand="1"/></w:tblPr><w:tblGrid>']
    parts.extend(f'<w:gridCol w:w="{width}"/>' for width in widths)
    parts.append('</w:tblGrid>')
    for i, row in enumerate([headers] + rows):
        header = i == 0
        parts.append('<w:tr><w:trPr><w:cantSplit/>' + ('<w:tblHeader/>' if header else '') + '</w:trPr>')
        for j, cell in enumerate(row):
            cell_props = f'<w:tcPr><w:tcW w:w="{widths[j]}" w:type="dxa"/>'
            if header:
                cell_props += '<w:shd w:val="clear" w:color="auto" w:fill="E7E6E6"/>'
            cell_props += '<w:vAlign w:val="top"/></w:tcPr>'
            parts.append('<w:tc>' + cell_props + paragraph(cell, bold=header,
                         keep_next=header, alignment=align[j], font_size=font_size, in_table=True) + '</w:tc>')
        parts.append('</w:tr>')
    parts.append('</w:tbl>')
    return ''.join(parts)


def package_parts(tables: list[dict], document_title: str = '', font_name: str = 'Times New Roman',
                  font_points: float = 10.5) -> dict[str, str]:
    if not tables:
        raise ValueError('A document requires at least one table.')
    half_points = math.floor(2 * font_points + 0.5)
    body = paragraph(document_title, 'Title', keep_next=True, font_size=half_points) if document_title else ''
    for k, table in enumerate(tables):
        title, headers, rows, notes = (table[x] for x in ('Title', 'Headers', 'Rows', 'Notes'))
        if not headers or not rows or any(len(row) != len(headers) for row in rows):
            raise ValueError('Invalid table dimensions.')
        widths = table.get('Widths')
        if widths:
            if len(widths) != len(headers) or any(w <= 0 or not math.isfinite(w) for w in widths) or abs(sum(widths) - 6.5) >= 1e-6:
                raise ValueError('Column widths must sum to 6.5 inches.')
            widths = [math.floor(1440 * w + 0.5) for w in widths]
        else:
            widths = [9360 // len(headers)] * len(headers)
        widths[-1] += 9360 - sum(widths)
        align = table.get('Alignments') or infer_alignments(rows)
        if len(align) != len(headers) or any(x not in ('left', 'center', 'right') for x in align):
            raise ValueError('Invalid column alignments.')
        body += paragraph(title, 'Heading1', bold=True, keep_next=True,
                          page_break=k > 0 and table.get('PageBreakBefore', False), font_size=half_points)
        body += table_xml(headers, rows, widths, align, half_points)
        for note in notes or ['']:
            body += paragraph(note, 'TableNote' if notes else 'Normal', font_size=half_points)
    document = (DECL + f'<w:document xmlns:w="{W}"><w:body>' + body +
                '<w:sectPr><w:pgSz w:w="12240" w:h="15840"/>'
                '<w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440" '
                'w:header="720" w:footer="720" w:gutter="0"/></w:sectPr></w:body></w:document>')
    font = xml_escape(font_name)
    run_defaults = (f'<w:rFonts w:ascii="{font}" w:hAnsi="{font}" w:eastAsia="{font}" w:cs="{font}"/>'
                    f'<w:color w:val="000000"/><w:sz w:val="{half_points}"/><w:szCs w:val="{half_points}"/>')
    styles = (DECL + f'<w:styles xmlns:w="{W}">' +
              '<w:docDefaults><w:rPrDefault><w:rPr>' + run_defaults + '</w:rPr></w:rPrDefault>'
              '<w:pPrDefault><w:pPr><w:spacing w:after="80" w:line="240" w:lineRule="auto"/>'
              '<w:widowControl/></w:pPr></w:pPrDefault></w:docDefaults>'
              '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/>'
              '<w:qFormat/><w:rPr>' + run_defaults + '</w:rPr></w:style>'
              '<w:style w:type="paragraph" w:styleId="Title"><w:name w:val="Title"/>'
              '<w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/>'
              '<w:pPr><w:keepNext/><w:spacing w:after="160"/></w:pPr>'
              '<w:rPr><w:b/><w:sz w:val="30"/><w:szCs w:val="30"/></w:rPr></w:style>'
              '<w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/>'
              '<w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/>'
              '<w:pPr><w:keepNext/><w:keepLines/><w:spacing w:before="160" w:after="100"/>'
              '<w:outlineLvl w:val="0"/></w:pPr>'
              '<w:rPr><w:b/><w:sz w:val="24"/><w:szCs w:val="24"/></w:rPr></w:style>'
              '<w:style w:type="paragraph" w:styleId="TableNote"><w:name w:val="Table Note"/>'
              '<w:basedOn w:val="Normal"/><w:pPr><w:spacing w:before="80" w:after="80"/>'
              '</w:pPr></w:style></w:styles>')
    settings = (DECL + f'<w:settings xmlns:w="{W}"><w:zoom w:percent="100"/>'
                '<w:compat><w:compatSetting w:name="compatibilityMode" '
                'w:uri="http://schemas.microsoft.com/office/word" w:val="15"/></w:compat></w:settings>')
    types = (DECL + '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
             '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
             '<Default Extension="xml" ContentType="application/xml"/>'
             '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
             '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
             '<Override PartName="/word/settings.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.settings+xml"/>'
             '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>'
             '<Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/></Types>')
    root_rels = (DECL + '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
                 '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
                 '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>'
                 '<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" Target="docProps/app.xml"/></Relationships>')
    doc_rels = (DECL + '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
                '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
                '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/settings" Target="settings.xml"/></Relationships>')
    core = (DECL + '<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" '
            'xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>' + xml_escape(document_title) +
            '</dc:title><dc:creator>SWIR MSI analysis</dc:creator></cp:coreProperties>')
    app = (DECL + '<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties">'
           '<Application>SWIR MSI table exporter</Application></Properties>')
    return {'[Content_Types].xml': types, '_rels/.rels': root_rels, 'word/document.xml': document,
            'word/styles.xml': styles, 'word/settings.xml': settings, 'word/_rels/document.xml.rels': doc_rels,
            'docProps/core.xml': core, 'docProps/app.xml': app}


def write_word_tables(output_file: Path, tables: list[dict], document_title: str = '',
                      font_name: str = 'Times New Roman', font_points: float = 10.5) -> Path:
    output_file = Path(output_file)
    if output_file.suffix.lower() != '.docx':
        raise ValueError('Output must have a .docx extension.')
    if output_file.exists():
        raise FileExistsError(f'Choose a new output file: {output_file}')
    parts = package_parts(tables, document_title, font_name, font_points)
    output_file.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(output_file, 'x', ZIP_DEFLATED) as archive:
        for name, content in parts.items():
            archive.writestr(name, content.encode('utf-8'))
    return output_file


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--spec', type=Path, required=True)
    parser.add_argument('--output-dir', type=Path, required=True)
    parser.add_argument('--font-name', default='Times New Roman')
    parser.add_argument('--font-size', type=float, default=10.5)
    args = parser.parse_args()
    tables = json.loads(args.spec.read_text(encoding='utf-8'))
    if not isinstance(tables, list):
        raise ValueError('The specification must be an array of table section objects.')
    outputs = []
    for group in ('S1', 'S2', 'S3'):
        sections = [table for table in tables if table['ID'].startswith(group)]
        outputs.append(write_word_tables(args.output_dir / f'Table_{group}.docx', sections,
                                         font_name=args.font_name, font_points=args.font_size))
    outputs.append(write_word_tables(args.output_dir / 'Tables_S1-S3.docx', tables,
                                     font_name=args.font_name, font_points=args.font_size))
    print(json.dumps({'WordFiles': [str(file.resolve()) for file in outputs]}, indent=2))


if __name__ == '__main__':
    main()
