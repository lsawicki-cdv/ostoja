import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/live_coverage.dart';

void main() {
  test('exactly the nine functions are covered', () {
    final covered = ChannelFunction.values
        .where(isLiveCovered)
        .map((f) => f.id)
        .toSet();
    expect(covered, {130, 140, 300, 110, 950, 40, 42, 45, 180});
  });

  test('others are not covered', () {
    for (final id in [960, 970, 420, 190, 900, 20]) {
      expect(
        isLiveCovered(ChannelFunction.values.singleWhere((f) => f.id == id)),
        isFalse,
      );
    }
  });
}
