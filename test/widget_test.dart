import 'package:buraq_mobile/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Paged parses the API pagination envelope', () {
    final paged = Paged<Site>.fromJson({
      'data': [
        {'id': 5, 'company_id': 1, 'company': {'id': 1, 'name': 'Acme'}, 'name': 'Plant 1', 'status': 'active'}
      ],
      'meta': {'current_page': 1, 'last_page': 2, 'per_page': 20, 'total': 21},
    }, Site.fromJson);

    expect(paged.items.single.companyName, 'Acme');
    expect(paged.hasMore, isTrue);
    expect(paged.total, 21);
  });

  test('LocationPoint omits unknown speed/heading', () {
    final json = LocationPoint(
      latitude: 31.5,
      longitude: 74.3,
      speed: -1,
      heading: -1,
      recordedAt: DateTime.utc(2026, 12, 2),
    ).toJson();

    expect(json.containsKey('speed'), isFalse);
    expect(json.containsKey('heading'), isFalse);
    expect(json['recorded_at'], '2026-12-02T00:00:00.000Z');
  });
}
