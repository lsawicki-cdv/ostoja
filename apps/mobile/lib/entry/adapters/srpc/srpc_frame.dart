// Frame layout from supla-core, supla-common/proto.h (TSuplaDataPacket),
// copyright AC SOFTWARE SP. Z O.O., GPL-2.0-or-later; used under
// GPL-3.0-or-later (ADR-0019).
import 'dart:typed_data';

import '../../../domain/errors/errors.dart';
import 'srpc_proto.dart';

class SrpcFrame {
  const SrpcFrame({
    required this.rrId,
    required this.callId,
    required this.data,
  });

  final int rrId;
  final int callId;
  final List<int> data;
}

/// Encodes [frame] at protocol [version].
Uint8List encodeSrpcFrame(SrpcFrame frame, {int version = srpcProtoVersion}) {
  final out = Uint8List(srpcHeaderSize + frame.data.length + srpcTagSize);
  final view = ByteData.sublistView(out);
  out.setAll(0, srpcTag);
  out[srpcTagSize] = version;
  view.setUint32(6, frame.rrId, Endian.little);
  view.setUint32(10, frame.callId, Endian.little);
  view.setUint32(14, frame.data.length, Endian.little);
  out.setAll(srpcHeaderSize, frame.data);
  out.setAll(srpcHeaderSize + frame.data.length, srpcTag);
  return out;
}

/// Turns incoming chunks into frames. Throws [LiveProtocolError] on a bad tag,
/// trailer, version or size; the header is checked as soon as it is complete,
/// so at most one maximum frame is ever buffered.
class SrpcFrameDecoder {
  final _buffer = BytesBuilder(copy: false);

  int get buffered => _buffer.length;

  List<SrpcFrame> add(List<int> chunk) {
    _buffer.add(chunk);
    var bytes = _buffer.takeBytes();
    final frames = <SrpcFrame>[];
    var pos = 0;
    while (bytes.length - pos >= srpcHeaderSize) {
      final view = ByteData.sublistView(bytes, pos);
      for (var i = 0; i < srpcTagSize; i++) {
        if (bytes[pos + i] != srpcTag[i]) throw const LiveProtocolError();
      }
      final version = bytes[pos + srpcTagSize];
      if (version < srpcProtoVersionMin || version > srpcProtoVersion) {
        throw const LiveProtocolError();
      }
      final size = view.getUint32(14, Endian.little);
      if (size > srpcMaxDataSize) throw const LiveProtocolError();
      final total = srpcHeaderSize + size + srpcTagSize;
      if (bytes.length - pos < total) break;
      final trailer = pos + srpcHeaderSize + size;
      for (var i = 0; i < srpcTagSize; i++) {
        if (bytes[trailer + i] != srpcTag[i]) throw const LiveProtocolError();
      }
      frames.add(
        SrpcFrame(
          rrId: view.getUint32(6, Endian.little),
          callId: view.getUint32(10, Endian.little),
          data: Uint8List.fromList(
            bytes.sublist(pos + srpcHeaderSize, trailer),
          ),
        ),
      );
      pos += total;
    }
    if (pos < bytes.length) _buffer.add(bytes.sublist(pos));
    return frames;
  }
}
