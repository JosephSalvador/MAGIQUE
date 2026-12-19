import 'package:web/web.dart' as web;

bool downloadStockIssueTemplate(List<int> bytes) {
  final link = web.HTMLAnchorElement()
    ..href = Uri.dataFromBytes(bytes,
            mimeType:
                'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')
        .toString()
    ..download = 'Magique-Stock-Issue.xlsx';
  link.click();
  return true;
}
