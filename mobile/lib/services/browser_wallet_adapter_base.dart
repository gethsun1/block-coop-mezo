abstract class BrowserWalletAdapter {
  bool get isSupported;
  bool get isConnected;

  Future<String?> connect({
    required int chainId,
    required String chainName,
    required String rpcUrl,
    List<String> extraRpcUrls = const [],
    required String explorerUrl,
  });

  Future<String?> activeAddress();

  Future<int?> activeChainId();

  Future<bool> switchToChain({
    required int chainId,
    required String chainName,
    required String rpcUrl,
    List<String> extraRpcUrls = const [],
    required String explorerUrl,
  });

  Future<String> sendContractTransaction({
    required String contractAddress,
    required String abiJson,
    required String functionName,
    List<dynamic> parameters = const [],
    BigInt? valueWei,
  });

  Future<void> disconnect();
}
