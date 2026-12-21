import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

/// Probes server identity without sending credentials or changing local data.
Future<String?> checkPosStartupServer(String address, {http.Client? client}) async {
  final connection = client ?? http.Client();
  try {
    final response = await connection.get(Uri.parse('$address/health'))
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      return 'Server imejibu kosa HTTP ${response.statusCode}. Huduma ya Magique haiko tayari.';
    }
    dynamic data;
    try { data = jsonDecode(response.body); } catch (_) {
      return 'Anwani imejibu, lakini jibu lake si la server ya Magique.';
    }
    if (data is! Map || data['service'] != 'Magique Business OS API') {
      return 'Huduma iliyopatikana si server ya Magique.';
    }
    if (data['status'] != 'healthy') {
      return 'Server ya Magique imepatikana lakini haiko tayari. Angalia Status kwenye server.';
    }
    return null;
  } on TimeoutException {
    return 'Server haijajibu ndani ya sekunde 8. Inaweza kuwa imezimwa, mtandao umekatika au firewall inazuia connection.';
  } catch (error) {
    final text = error.toString().toLowerCase();
    if (text.contains('certificate') || text.contains('handshake') || text.contains('tls')) {
      return 'Certificate ya server haijaaminika, imeisha muda au jina lake halilingani. Angalia pia tarehe ya POS.';
    }
    if (text.contains('host lookup') || text.contains('name or service') || text.contains('no such host')) {
      return 'Jina la server halipatikani kwenye mtandao. Sakinisha tena installer ya Office ili kurejesha anwani yake.';
    }
    if (text.contains('refused') || text.contains('1225')) {
      return 'Connection imekataliwa. Hakikisha Magique Server imewashwa na port 5443 inaruhusiwa.';
    }
    return 'Haiwezi kuunganisha server. Hakikisha kebo au Wi-Fi ya POS na server vinafanya kazi. Maelezo: $error';
  } finally {
    if (client == null) connection.close();
  }
}
