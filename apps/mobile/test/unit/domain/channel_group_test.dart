import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_group.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';

GroupMember _m(ChannelState state, {bool online = true}) =>
    GroupMember(channelId: 1, online: online, state: state);

ChannelGroup _group(
  ChannelFunction function,
  List<GroupMember> members, {
  Set<ActionKind> actions = const {},
}) => ChannelGroup(
  id: 1,
  caption: 'G',
  location: const Location(id: 1, caption: 'Home'),
  function: function,
  actions: actions,
  members: members,
);

void main() {
  group('offers', () {
    test('needs support and a listed action', () {
      final g = _group(
        ChannelFunction.powerSwitch,
        const [],
        actions: {ActionKind.turnOn},
      );
      expect(g.offers(ActionKind.turnOn), isTrue);
      expect(g.offers(ActionKind.turnOff), isFalse);
      expect(g.offers(ActionKind.open), isFalse);
    });

    test('is false for kinds a card cannot send in one tap', () {
      final shutter = _group(
        ChannelFunction.rollerShutter,
        const [],
        actions: {ActionKind.shutPartially, ActionKind.shut},
      );
      expect(shutter.offers(ActionKind.shutPartially), isFalse);
      expect(shutter.offers(ActionKind.shut), isTrue);
      final dimmer = _group(
        ChannelFunction.dimmer,
        const [],
        actions: {ActionKind.setLight},
      );
      expect(dimmer.offers(ActionKind.setLight), isFalse);
      final thermostat = _group(
        ChannelFunction.thermostat,
        const [],
        actions: {
          ActionKind.setTemperature,
          ActionKind.switchToProgram,
          ActionKind.switchToManual,
        },
      );
      expect(thermostat.offers(ActionKind.setTemperature), isFalse);
      expect(thermostat.offers(ActionKind.switchToProgram), isFalse);
      expect(thermostat.offers(ActionKind.switchToManual), isFalse);
      final heatCool = _group(
        ChannelFunction.thermostatHeatCool,
        const [],
        actions: {ActionKind.setTemperatures},
      );
      expect(heatCool.offers(ActionKind.setTemperatures), isFalse);
    });
  });

  group('canOpen', () {
    const ok = ValveState(manuallyClosed: false, flooding: false);

    test('is true for a valve group of openable members', () {
      expect(_group(ChannelFunction.valve, [_m(ok), _m(ok)]).canOpen, isTrue);
    });

    test('is false when an online member is flooding, closed or unknown', () {
      for (final bad in const [
        ValveState(manuallyClosed: false, flooding: true),
        ValveState(manuallyClosed: true, flooding: false),
        ValveState(),
      ]) {
        expect(
          _group(ChannelFunction.valve, [_m(ok), _m(bad)]).canOpen,
          isFalse,
        );
      }
    });

    test('ignores an offline member', () {
      final g = _group(ChannelFunction.valve, [
        _m(ok),
        _m(const ValveState(flooding: true), online: false),
      ]);
      expect(g.canOpen, isTrue);
    });

    test('is true for other functions', () {
      expect(
        _group(ChannelFunction.gate, [_m(const BinaryState())]).canOpen,
        isTrue,
      );
    });
  });

  group('summary', () {
    test('counts on for switches and lights', () {
      final s = _group(ChannelFunction.powerSwitch, [
        _m(const SwitchState(on: true)),
        _m(const SwitchState(on: false)),
        _m(const SwitchState(on: true)),
      ]).summary;
      expect((s.total, s.offline, s.known, s.active), (3, 0, 3, 2));
      expect(s.word, 'on');
      final l = _group(ChannelFunction.dimmer, [
        _m(const LightState(on: true)),
        _m(const LightState(on: false)),
      ]).summary;
      expect((l.known, l.active, l.word), (2, 1, 'on'));
    });

    test('counts a shutter closed from 98 percent', () {
      final s = _group(ChannelFunction.rollerShutter, [
        _m(const ShutterState(shutPercent: 98)),
        _m(const ShutterState(shutPercent: 97)),
        _m(const ShutterState(shutPercent: 100)),
      ]).summary;
      expect((s.known, s.active, s.word), (3, 2, 'closed'));
    });

    test('counts closed valves and binary hi', () {
      final v = _group(ChannelFunction.valve, [
        _m(const ValveState(closed: true)),
        _m(const ValveState(closed: false)),
      ]).summary;
      expect((v.known, v.active, v.word), (2, 1, 'closed'));
      final b = _group(ChannelFunction.gate, [
        _m(const BinaryState(hi: true)),
        _m(const BinaryState(hi: false)),
      ]).summary;
      expect((b.known, b.active, b.word), (2, 1, 'closed'));
    });

    test('has no known value for a kind without one', () {
      final s = _group(ChannelFunction.thermometer, [
        _m(const ClimateState(temperature: 20)),
      ]).summary;
      expect((s.total, s.known, s.active, s.word), (1, 0, 0, null));
    });

    test('leaves a null value out of known', () {
      final s = _group(ChannelFunction.powerSwitch, [
        _m(const SwitchState(on: true)),
        _m(const SwitchState()),
      ]).summary;
      expect((s.total, s.known, s.active), (2, 1, 1));
    });

    test('counts offline members and leaves them out of known', () {
      final s = _group(ChannelFunction.powerSwitch, [
        _m(const SwitchState(on: true)),
        _m(const SwitchState(on: true), online: false),
      ]).summary;
      expect((s.total, s.offline, s.known, s.active), (2, 1, 1, 1));
    });
  });
}
