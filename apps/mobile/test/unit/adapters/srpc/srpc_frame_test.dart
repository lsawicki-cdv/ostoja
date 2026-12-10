import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/adapters/srpc/srpc_frame.dart';
import 'package:ostoja_mobile/entry/adapters/srpc/srpc_proto.dart';

// Bytes written by hand from supla-common/proto.h: tag "SUPLA", version,
// rr_id u32, call_id u32, data_size u32 (all little-endian), data, "SUPLA".
const _tag = [0x53, 0x55, 0x50, 0x4c, 0x41];

// PING_SERVER (40), version 23, rr_id 7, no data.
final _ping = Uint8List.fromList([
  ..._tag, 23, //
  7, 0, 0, 0, //
  40, 0, 0, 0, //
  0, 0, 0, 0, //
  ..._tag,
]);

// GET_NEXT (180), version 23, rr_id 0x01020304, data AA BB CC.
final _withData = Uint8List.fromList([
  ..._tag, 23, //
  4, 3, 2, 1, //
  180, 0, 0, 0, //
  3, 0, 0, 0, //
  0xAA, 0xBB, 0xCC, //
  ..._tag,
]);

Uint8List _frame({
  List<int> tag = _tag,
  int version = 23,
  int size = 0,
  List<int> trailer = _tag,
  List<int> data = const [],
}) => Uint8List.fromList([
  ...tag, version, 1, 0, 0, 0, 40, 0, 0, 0, //
  size & 0xff, (size >> 8) & 0xff, (size >> 16) & 0xff, size >> 24, //
  ...data, ...trailer,
]);

void main() {
  test('encodes PING_SERVER to the fixture bytes', () {
    final bytes = encodeSrpcFrame(
      const SrpcFrame(rrId: 7, callId: srpcCallPingServer, data: []),
    );
    expect(bytes, _ping);
  });

  test('encodes data with little-endian fields', () {
    final bytes = encodeSrpcFrame(
      SrpcFrame(
        rrId: 0x01020304,
        callId: srpcCallGetNext,
        data: Uint8List.fromList([0xAA, 0xBB, 0xCC]),
      ),
    );
    expect(bytes, _withData);
  });

  test('decodes a frame fed in 1-byte chunks', () {
    final decoder = SrpcFrameDecoder();
    final frames = <SrpcFrame>[];
    for (final b in _withData) {
      frames.addAll(decoder.add(Uint8List.fromList([b])));
    }
    expect(frames, hasLength(1));
    expect(frames.single.rrId, 0x01020304);
    expect(frames.single.callId, 180);
    expect(frames.single.data, [0xAA, 0xBB, 0xCC]);
  });

  test('decodes two merged frames from one chunk', () {
    final frames = SrpcFrameDecoder().add(
      Uint8List.fromList([..._ping, ..._withData]),
    );
    expect(frames.map((f) => f.callId), [40, 180]);
  });

  test('a truncated frame yields nothing until the rest arrives', () {
    final decoder = SrpcFrameDecoder();
    expect(decoder.add(_withData.sublist(0, _withData.length - 1)), isEmpty);
    expect(decoder.add(_withData.sublist(_withData.length - 1)), hasLength(1));
  });

  test('accepts versions 1 to 23', () {
    for (final v in [1, 12, 23]) {
      expect(SrpcFrameDecoder().add(_frame(version: v)), hasLength(1));
    }
  });

  group('refuses with LiveProtocolError', () {
    void refused(String name, Uint8List bytes) {
      test(name, () {
        expect(
          () => SrpcFrameDecoder().add(bytes),
          throwsA(isA<LiveProtocolError>()),
        );
      });
    }

    refused('a bad tag', _frame(tag: [0x53, 0x55, 0x50, 0x4c, 0x42]));
    refused('a bad trailer', _frame(trailer: [0, 0, 0, 0, 0]));
    refused('data_size over 10240', _frame(size: 10241));
    refused('version 0', _frame(version: 0));
    refused('version 24', _frame(version: 24));
  });

  test('refuses an oversized data_size before its data arrives', () {
    // Header only: the decoder must not wait for 10241 bytes.
    final header = _frame(size: 10241).sublist(0, 18);
    expect(
      () => SrpcFrameDecoder().add(header),
      throwsA(isA<LiveProtocolError>()),
    );
  });

  test('buffers at most one maximum frame', () {
    final decoder = SrpcFrameDecoder();
    final full = _frame(size: 10240, data: List.filled(10240, 1));
    expect(decoder.add(full.sublist(0, full.length - 1)), isEmpty);
    expect(decoder.buffered, lessThanOrEqualTo(srpcMaxFrameSize));
    expect(decoder.add(full.sublist(full.length - 1)), hasLength(1));
  });

  test('ported sizes and offsets match proto.h', () {
    expect(srpcRegisterClientDSize, 639); // 256+64+16+16+201+21+65
    expect(srpcRegisterResultDSize, 27);
    expect(srpcChannelValueBItemSize, 23); // 1+4+1+(8+8+1)
    expect(srpcChannelPackEFixedSize, 68);
    expect(srpcChannelEId, 1);
    expect(srpcChannelEType, 13);
    expect(srpcChannelEFunc, 17);
    expect(srpcChannelEOnline, 46);
    expect(srpcChannelEValue, 47);
    expect(srpcChannelECaptionSize, 64);
    expect(srpcLocationFixedSize, 9);
    expect(srpcPackHeaderSize, 8);
    expect(srpcCallRegisterClientD, 87);
    expect(srpcCallRegisterResultD, 96);
    expect(srpcCallLocationPack, 140);
    expect(srpcCallChannelPackE, 363);
    expect(srpcCallValuePackB, 401);
    expect(srpcCallValueUpdateB, 171);
    expect(srpcResultCodeTrue, 3);
    expect(srpcOnline, 1);
  });
}
