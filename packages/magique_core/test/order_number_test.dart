import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/models/bar_models.dart';

void main() {
  test('venue references keep padding and never truncate busy days', () {
    expect(shortOrder('MG-181226-001'), '#001');
    expect(shortOrder('MG-181226-100000'), '#100000');
    expect(shortOrder('ORD-legacy'), 'ORD-legacy');
    expect(shortOrder(null), '');
  });
}
