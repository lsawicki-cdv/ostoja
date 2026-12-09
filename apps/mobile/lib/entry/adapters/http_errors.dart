import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../domain/errors/errors.dart';

/// Sends [request] and reads the whole answer; transport failures become
/// [NotReachable].
Future<http.Response> sendMapped(
  http.Client client,
  http.BaseRequest request,
  Duration timeout,
) async {
  try {
    return await http.Response.fromStream(
      await client.send(request).timeout(timeout),
    ).timeout(timeout);
  } on TimeoutException {
    throw const NotReachable('The cloud did not answer in time.');
  } on SocketException {
    throw const NotReachable('The cloud is not reachable.');
  } on http.ClientException {
    throw const NotReachable('The cloud is not reachable.');
  } on HandshakeException {
    throw const NotReachable('The secure connection failed.');
  }
}
