String? _memoryJson;
String? _requisitionStatusJson;

Future<String?> platformReadWorkstationJson() async => _memoryJson;

Future<void> platformWriteWorkstationJson(String content) async {
  _memoryJson = content;
}

Future<String?> platformReadRequisitionStatusJson() async => _requisitionStatusJson;

Future<void> platformWriteRequisitionStatusJson(String content) async {
  _requisitionStatusJson = content;
}

