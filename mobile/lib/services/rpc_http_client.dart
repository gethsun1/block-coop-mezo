import 'package:http/http.dart' as http;

import 'rpc_http_client_stub.dart'
    if (dart.library.io) 'rpc_http_client_io.dart'
    as impl;

http.Client createRpcHttpClient({required String rpcUrl}) {
  return impl.createRpcHttpClient(rpcUrl: rpcUrl);
}
