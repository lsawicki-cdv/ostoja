import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
import 'package:ostoja_mobile/use_cases/save_schedule.dart';

import 'fake_channel_repository.dart';

const _source = {'loaded': true};

Channel _channel(
  Map<int, Program> programs, {
  ({double min, double max})? range = (min: 10, max: 25),
  double? offset = 2,
}) => Channel(
  id: 7,
  caption: 'T',
  location: const Location(id: 1, caption: 'L'),
  function: ChannelFunction.thermostatHeatCool,
  state: const ThermostatState(),
  online: true,
  actions: const {},
  temperatureRange: range,
  heatCoolOffset: offset,
  schedule: WeeklySchedule(
    quarters: List.filled(672, 0),
    programs: programs,
    source: _source,
  ),
);

const _loaded = {
  1: Program(mode: ThermostatMode.heat, heat: 20),
  2: Program(mode: ThermostatMode.cool, cool: 24),
  3: Program(mode: ThermostatMode.heatCool, heat: 19, cool: 25),
  4: Program(mode: ThermostatMode.notSet),
  5: Program(mode: ThermostatMode.off),
};

void main() {
  late FakeChannelRepository repo;
  late Channel channel;
  setUp(() {
    repo = FakeChannelRepository();
    channel = _channel(_loaded);
  });

  Future<void> save(WeeklySchedule edited, [Channel? c]) =>
      SaveSchedule(repo)(c ?? channel, edited);

  WeeklySchedule edit({List<int>? quarters, Map<int, Program>? programs}) =>
      channel.schedule!.copyWith(quarters: quarters, programs: programs);

  Future<void> refused(WeeklySchedule edited, [Channel? c]) async {
    await expectLater(save(edited, c), throwsA(isA<InvalidSchedule>()));
    expect(repo.savedSchedules, isEmpty);
  }

  test('saves a valid edit carrying the loaded source', () async {
    final edited = edit(
      quarters: List.filled(672, 1),
      programs: {
        ..._loaded,
        1: const Program(mode: ThermostatMode.heat, heat: 22),
      },
    );
    await save(edited);
    expect(repo.savedSchedules.single.$1, 7);
    expect(repo.savedSchedules.single.$2, same(edited));
    expect(repo.savedSchedules.single.$2.source, same(_source));
  });

  test(
    'refuses 671 quarters',
    () => refused(edit(quarters: List.filled(671, 0))),
  );

  test('refuses a quarter that is not a key', () {
    final q = List.filled(672, 0)..[10] = 9;
    return refused(edit(quarters: q));
  });

  test(
    'refuses a key added',
    () => refused(
      edit(
        programs: {
          ..._loaded,
          6: const Program(mode: ThermostatMode.heat, heat: 20),
        },
      ),
    ),
  );

  test(
    'refuses a key removed',
    () => refused(edit(programs: Map.of(_loaded)..remove(5))),
  );

  test(
    'refuses a mode changed',
    () => refused(
      edit(
        programs: {
          ..._loaded,
          1: const Program(mode: ThermostatMode.cool, cool: 20),
        },
      ),
    ),
  );

  test(
    'refuses a changed HEAT heat outside the range',
    () => refused(
      edit(
        programs: {
          ..._loaded,
          1: const Program(mode: ThermostatMode.heat, heat: 26),
        },
      ),
    ),
  );

  test(
    'refuses a changed HEAT heat that is null',
    () => refused(
      edit(
        programs: {
          ..._loaded,
          1: const Program(mode: ThermostatMode.heat),
        },
      ),
    ),
  );

  test(
    'refuses a changed COOL cool that is null',
    () => refused(
      edit(
        programs: {
          ..._loaded,
          2: const Program(mode: ThermostatMode.cool, heat: 20),
        },
      ),
    ),
  );

  test(
    'refuses a changed HEAT_COOL with heat above cool minus offset',
    () => refused(
      edit(
        programs: {
          ..._loaded,
          3: const Program(mode: ThermostatMode.heatCool, heat: 22, cool: 23),
        },
      ),
    ),
  );

  test('accepts HEAT_COOL heat equal to cool minus offset', () async {
    await save(
      edit(
        programs: {
          ..._loaded,
          3: const Program(mode: ThermostatMode.heatCool, heat: 21, cool: 23),
        },
      ),
    );
    expect(repo.savedSchedules, hasLength(1));
  });

  test('accepts NOT_SET and OFF programs with null setpoints', () async {
    await save(
      edit(
        programs: {
          ..._loaded,
          4: const Program(mode: ThermostatMode.notSet, heat: 99),
          5: const Program(mode: ThermostatMode.off),
        },
      ),
    );
    expect(repo.savedSchedules, hasLength(1));
  });

  test('accepts a changed HEAT program with a null cool', () async {
    await save(
      edit(
        programs: {
          ..._loaded,
          1: const Program(mode: ThermostatMode.heat, heat: 21),
        },
      ),
    );
    expect(repo.savedSchedules, hasLength(1));
  });

  test('accepts an unchanged program loaded outside the range', () async {
    final c = _channel({
      ..._loaded,
      1: const Program(mode: ThermostatMode.heat, heat: 40),
    });
    await save(c.schedule!.copyWith(), c);
    expect(repo.savedSchedules, hasLength(1));
  });

  test('uses 5-30 and offset 0 when the channel gives none', () async {
    final c = _channel(_loaded, range: null, offset: null);
    await save(
      c.schedule!.copyWith(
        programs: {
          ..._loaded,
          1: const Program(mode: ThermostatMode.heat, heat: 5),
          2: const Program(mode: ThermostatMode.cool, cool: 30),
          3: const Program(mode: ThermostatMode.heatCool, heat: 24, cool: 24),
        },
      ),
      c,
    );
    expect(repo.savedSchedules, hasLength(1));
    repo.savedSchedules.clear();
    await refused(
      c.schedule!.copyWith(
        programs: {
          ..._loaded,
          1: const Program(mode: ThermostatMode.heat, heat: 4.5),
        },
      ),
      c,
    );
  });
}
