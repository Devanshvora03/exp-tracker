import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xp_track/data/seed.dart';

void main() {
  test('demo household is Keval, Devansh, and Dhruvi', () {
    expect(DemoHousehold.members, hasLength(3));
    expect(DemoHousehold.byName('Keval')?.displayName, 'Keval');
    expect(DemoHousehold.byName('Devansh')?.displayName, 'Devansh');
    expect(DemoHousehold.byName('Dhruvi')?.displayName, 'Dhruvi');
    expect(DemoHousehold.byName('Asha'), isNull);
    SharedPreferences.setMockInitialValues({});
  });
}
