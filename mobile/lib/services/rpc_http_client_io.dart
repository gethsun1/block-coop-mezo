import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

const _mezoIpv4Fallbacks = <String, List<String>>{
  'rpc.test.mezo.org': ['104.20.19.243', '172.66.169.66'],
};

http.Client createRpcHttpClient({required String rpcUrl}) {
  final uri = Uri.tryParse(rpcUrl);
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);

  if (uri == null) {
    return IOClient(client);
  }

  final fallbackAddresses = _mezoIpv4Fallbacks[uri.host];
  if (fallbackAddresses == null || fallbackAddresses.isEmpty) {
    return IOClient(client);
  }

  client.findProxy = (_) => 'DIRECT';
  client.connectionFactory = (url, proxyHost, proxyPort) async {
    final socketFuture = _openFallbackSocket(
      url: url,
      fallbackAddresses: fallbackAddresses,
    );

    return ConnectionTask.fromSocket(socketFuture, () {});
  };

  return IOClient(client);
}

Future<Socket> _openFallbackSocket({
  required Uri url,
  required List<String> fallbackAddresses,
}) async {
  final port = url.hasPort
      ? url.port
      : (url.scheme == 'https' || url.scheme == 'wss' ? 443 : 80);

  Object? lastError;
  StackTrace? lastStackTrace;

  for (final address in fallbackAddresses) {
    try {
      final rawSocket = await Socket.connect(
        address,
        port,
        timeout: const Duration(seconds: 12),
      );

      if (url.scheme == 'https' || url.scheme == 'wss') {
        return await SecureSocket.secure(
          rawSocket,
          host: url.host,
          supportedProtocols: const ['h2', 'http/1.1'],
        );
      }

      return rawSocket;
    } catch (error, stackTrace) {
      lastError = error;
      lastStackTrace = stackTrace;
    }
  }

  if (lastError != null) {
    Error.throwWithStackTrace(lastError, lastStackTrace!);
  }

  throw SocketException('Failed to connect to ${url.host}.');
}
