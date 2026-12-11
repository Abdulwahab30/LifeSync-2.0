import 'package:flutter_test/flutter_test.dart';
import 'package:lifesync/services/updater.dart';

void main() {
  test('isNewer compares dotted versions numerically', () {
    expect(isNewer('1.0.1', '1.0.0'), isTrue);
    expect(isNewer('1.0.10', '1.0.9'), isTrue);
    expect(isNewer('2.0', '1.9.9'), isTrue);
    expect(isNewer('1.0.0', '1.0.0'), isFalse);
    expect(isNewer('1.0', '1.0.0'), isFalse);
    expect(isNewer('1.0.0', '1.0.1'), isFalse);
    expect(isNewer('1.1.0+5', '1.0.9'), isTrue);
    expect(isNewer('1.0.0', ''), isTrue);
  });
}
