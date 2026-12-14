import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/entry/adapters/web/memory_history_store.dart';

void main() {
  late MemoryHistoryStore store;
  const fn = ChannelFunction.thermometer;
  const samples = [
    HistorySample(at: 100, temperature: 20.5),
    HistorySample(at: 200, temperature: 21, humidity: 40.5, total: 3.25),
  ];

  setUp(() => store = MemoryHistoryStore());

  test('an unknown channel reads as null', () async {
    expect(await store.read(1, fn), isNull);
  });

  test('write then read returns the samples', () async {
    await store.write(1, fn, samples);
    expect(await store.read(1, fn), samples);
  });

  test('another function reads as null', () async {
    await store.write(1, fn, samples);
    expect(await store.read(1, ChannelFunction.humidity), isNull);
  });

  test('an empty write deletes the entry', () async {
    await store.write(1, fn, samples);
    await store.write(1, fn, const []);
    expect(await store.read(1, fn), isNull);
  });

  test('retain drops other channels', () async {
    await store.write(1, fn, samples);
    await store.write(2, fn, samples);
    await store.retain({1});
    expect(await store.read(1, fn), samples);
    expect(await store.read(2, fn), isNull);
  });

  test('clear empties the store and later writes are ignored', () async {
    await store.write(1, fn, samples);
    await store.clear();
    expect(await store.read(1, fn), isNull);
    await store.write(1, fn, samples);
    expect(await store.read(1, fn), isNull);
  });
}
