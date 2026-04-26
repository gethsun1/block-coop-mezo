import 'package:http/http.dart' as http;

http.Client createRpcHttpClient({required String rpcUrl}) {
  return http.Client();
}
