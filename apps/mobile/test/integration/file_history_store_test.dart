import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/entry/adapters/file_history_store.dart';

void main() {
  late Directory base;
  late FileHistoryStore store;
  const fn = ChannelFunction.thermometer;
  const samples = [
    HistorySample(at: 100, temperature: 20.5),
    HistorySample(at: 200, temperature: 21, humidity: 40.5, total: 3.25),
    HistorySample(at: 300),
  ];

  File file(int id) => File('${base.path}/history/$id.json');

  setUp(() async {
    base = await Directory.systemTemp.createTemp('history_store');
    store = FileHistoryStore(base);
  });
  tearDown(() => base.delete(recursive: true));

  test('write then read round-trips samples', () async {
    await store.write(1, fn, samples);
    expect(await store.read(1, fn), samples);
  });

  test('the file holds the version, function id and samples', () async {
    await store.write(7, fn, samples);
    final json = jsonDecode(await file(7).readAsString()) as Map;
    expect(json['v'], 1);
    expect(json['function'], 40);
    expect(json['samples'], hasLength(3));
  });

  test('an empty write deletes the file', () async {
    await store.write(1, fn, samples);
    await store.write(1, fn, const []);
    expect(file(1).existsSync(), isFalse);
    expect(await store.read(1, fn), isNull);
  });

  test('a missing or corrupt file reads as null', () async {
    expect(await store.read(1, fn), isNull);
    await file(1).create(recursive: true);
    await file(1).writeAsString('{not json');
    expect(await store.read(1, fn), isNull);
    await file(1).writeAsString('{"v":1,"function":40,"samples":[[1,"x"]]}');
    expect(await store.read(1, fn), isNull);
  });

  test('another version or another function reads as null', () async {
    await store.write(1, fn, samples);
    expect(await store.read(1, ChannelFunction.humidity), isNull);
    await file(1).writeAsString('{"v":2,"function":40,"samples":[]}');
    expect(await store.read(1, fn), isNull);
  });

  test('retain deletes other channels files', () async {
    await store.write(1, fn, samples);
    await store.write(2, fn, samples);
    await store.write(3, fn, samples);
    await store.retain({2});
    expect(file(1).existsSync(), isFalse);
    expect(file(2).existsSync(), isTrue);
    expect(file(3).existsSync(), isFalse);
  });

  test('clear deletes the history directory and nothing else', () async {
    await store.write(1, fn, samples);
    final other = File('${base.path}/other.txt')..writeAsStringSync('x');
    await store.clear();
    expect(Directory('${base.path}/history').existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
  });

  test('a write issued with clear, or after it, leaves no file', () async {
    final w = store.write(1, fn, samples);
    final c = store.clear();
    await Future.wait([w, c]);
    await store.write(2, fn, samples);
    await store.retain({2});
    expect(Directory('${base.path}/history').existsSync(), isFalse);
  });

  test('a write issued after clear started leaves no file', () async {
    final c = store.clear();
    final w = store.write(1, fn, samples);
    await Future.wait([c, w]);
    expect(Directory('${base.path}/history').existsSync(), isFalse);
  });

  test('writes leave no temporary file behind', () async {
    await store.write(1, fn, samples);
    await store.write(1, fn, samples);
    final names = Directory('${base.path}/history')
        .listSync()
        .map((e) => e.uri.pathSegments.last);
    expect(names, ['1.json']);
  });
}
