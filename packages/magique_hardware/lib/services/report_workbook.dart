import 'dart:convert';
import 'package:archive/archive.dart';

List<int> reportWorkbook(List<List<String>> rows, List<int> logoPng) {
  const ns = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  final escape = const HtmlEscape();
  const relationships = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  final sheet = StringBuffer('<worksheet xmlns="$ns" xmlns:r="$relationships"><sheetData>');
  for (var i = 0; i < rows.length; i++) {
    sheet.write(i == 0 ? '<row r="1" ht="48" customHeight="1">' : '<row r="${i + 1}">');
    for (var j = 0; j < rows[i].length; j++) {
      final ref = '${String.fromCharCode(65 + j)}${i + 1}';
      sheet.write(
          '<c r="$ref" t="inlineStr"><is><t xml:space="preserve">${escape.convert(rows[i][j])}</t></is></c>');
    }
    sheet.write('</row>');
  }
  sheet.write('</sheetData><drawing r:id="rId1"/></worksheet>');
  final files = <String, String>{
    '[Content_Types].xml':
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>',
    '_rels/.rels':
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>',
    'xl/workbook.xml':
        '<workbook xmlns="$ns" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="Magique Report" sheetId="1" r:id="rId1"/></sheets></workbook>',
    'xl/_rels/workbook.xml.rels':
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/></Relationships>',
    'xl/worksheets/sheet1.xml': sheet.toString(),
  };
  final archive = Archive();
  files['[Content_Types].xml'] = files['[Content_Types].xml']!.replaceFirst('</Types>',
    '<Default Extension="png" ContentType="image/png"/>'
    '<Override PartName="/xl/drawings/drawing1.xml" ContentType="application/vnd.openxmlformats-officedocument.drawing+xml"/></Types>');
  const packageRelationships = 'http://schemas.openxmlformats.org/package/2006/relationships';
  files['xl/worksheets/_rels/sheet1.xml.rels'] = '<Relationships xmlns="$packageRelationships">'
    '<Relationship Id="rId1" Type="$relationships/drawing" Target="../drawings/drawing1.xml"/></Relationships>';
  files['xl/drawings/_rels/drawing1.xml.rels'] = '<Relationships xmlns="$packageRelationships">'
    '<Relationship Id="rId1" Type="$relationships/image" Target="../media/logo.png"/></Relationships>';
  files['xl/drawings/drawing1.xml'] =
    '<xdr:wsDr xmlns:xdr="http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing" '
    'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="$relationships">'
    '<xdr:oneCellAnchor><xdr:from><xdr:col>4</xdr:col><xdr:colOff>0</xdr:colOff>'
    '<xdr:row>0</xdr:row><xdr:rowOff>0</xdr:rowOff></xdr:from>'
    '<xdr:ext cx="508000" cy="508000"/><xdr:pic><xdr:nvPicPr><xdr:cNvPr id="1" name="Logo"/>'
    '<xdr:cNvPicPr/></xdr:nvPicPr><xdr:blipFill><a:blip r:embed="rId1"/><a:stretch><a:fillRect/>'
    '</a:stretch></xdr:blipFill><xdr:spPr><a:prstGeom prst="rect"><a:avLst/></a:prstGeom>'
    '</xdr:spPr></xdr:pic><xdr:clientData/></xdr:oneCellAnchor></xdr:wsDr>';
  archive.addFile(ArchiveFile('xl/media/logo.png', logoPng.length, logoPng));
  for (final entry in files.entries) {
    final bytes = utf8.encode(entry.value);
    archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
  }
  return ZipEncoder().encode(archive);
}

