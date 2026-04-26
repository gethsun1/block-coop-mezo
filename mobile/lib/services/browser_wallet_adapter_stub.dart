import 'browser_wallet_adapter_base.dart';

BrowserWalletAdapter createBrowserWalletAdapter() =>
    const UnsupportedBrowserWalletAdapter();

class UnsupportedBrowserWalletAdapter implements BrowserWalletAdapter {
  const UnsupportedBrowserWalletAdapter();

  @override
  bool get isConnected => false;

  @override
  bool get isSupported => false;

  @override
  Future<String?> activeAddress() async => null;

  @override
  Future<int?> activeChainId() async => null;

  @override
  Future<String?> connect({
    required int chainId,
    required String chainName,
    required String rpcUrl,
    List<String> extraRpcUrls = const [],
    required String explorerUrl,
  }) async {
    return null;
  }

  @override
  Future<bool> switchToChain({
    required int chainId,
    required String chainName,
    required String rpcUrl,
    List<String> extraRpcUrls = const [],
    required String explorerUrl,
  }) async {
    return false;
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<String> sendContractTransaction({
    required String contractAddress,
    required String abiJson,
    required String functionName,
    List<dynamic> parameters = const [],
    BigInt? valueWei,
  }) async {
    throw UnsupportedError('Browser wallet connection is not supported.');
  }
}
