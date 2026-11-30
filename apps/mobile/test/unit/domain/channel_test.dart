import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';

Channel _channel(ChannelFunction f, Set<ActionKind> actions) => Channel(
  id: 1,
  caption: 'c',
  location: const Location(id: 1, caption: 'Home'),
  function: f,
  state: const UnsupportedState(),
  online: true,
  actions: actions,
);

void main() {
  test('offers needs the function to support it and the cloud to list it', () {
    final sw = _channel(ChannelFunction.powerSwitch, {ActionKind.turnOn});
    expect(sw.offers(ActionKind.turnOn), isTrue);
    expect(sw.offers(ActionKind.turnOff), isFalse);
  });

  test('a power switch without turnOn in actions offers nothing', () {
    final sw = _channel(ChannelFunction.powerSwitch, {});
    for (final k in ActionKind.values) {
      expect(sw.offers(k), isFalse, reason: '$k');
    }
  });

  test('a thermometer offers nothing, even with turnOn in actions', () {
    final t = _channel(ChannelFunction.thermometer, {ActionKind.turnOn});
    expect(t.offers(ActionKind.turnOn), isFalse);
  });
}
