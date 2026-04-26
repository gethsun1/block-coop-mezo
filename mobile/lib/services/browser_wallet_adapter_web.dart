import 'package:flutter_web3/flutter_web3.dart';

import 'browser_wallet_adapter_base.dart';

BrowserWalletAdapter createBrowserWalletAdapter() => BrowserWalletAdapterWeb();

class BrowserWalletAdapterWeb implements BrowserWalletAdapter {
  BrowserWalletAdapterWeb() {
    _registerWalletListeners();
  }

  Web3Provider? _provider;
  String? _connectedAddress;
  bool _listenersRegistered = false;

  @override
  bool get isSupported => ethereum != null;

  @override
  bool get isConnected =>
      _connectedAddress != null && _connectedAddress!.isNotEmpty;

  @override
  Future<String?> activeAddress() async {
    if (!isSupported) {
      return null;
    }

    final accounts = await ethereum!.getAccounts();
    if (accounts.isEmpty) {
      _connectedAddress = null;
      _provider = null;
      return null;
    }

    _provider ??= Web3Provider.fromEthereum(ethereum!);
    _connectedAddress = accounts.first.toString();
    return _connectedAddress;
  }

  @override
  Future<int?> activeChainId() async {
    if (!isSupported) {
      return null;
    }

    final chainIdHex = await ethereum!.request<String>('eth_chainId');
    return int.tryParse(chainIdHex.replaceFirst('0x', ''), radix: 16);
  }

  @override
  Future<String?> connect({
    required int chainId,
    required String chainName,
    required String rpcUrl,
    List<String> extraRpcUrls = const [],
    required String explorerUrl,
  }) async {
    if (!isSupported) {
      return null;
    }

    await _ensureChain(
      chainId: chainId,
      chainName: chainName,
      rpcUrl: rpcUrl,
      extraRpcUrls: extraRpcUrls,
      explorerUrl: explorerUrl,
    );

    final accounts = await ethereum!.requestAccount();
    if (accounts.isEmpty) {
      return null;
    }

    _provider = Web3Provider.fromEthereum(ethereum!);
    _connectedAddress = await activeAddress() ?? accounts.first.toString();
    return _connectedAddress;
  }

  @override
  Future<bool> switchToChain({
    required int chainId,
    required String chainName,
    required String rpcUrl,
    List<String> extraRpcUrls = const [],
    required String explorerUrl,
  }) async {
    if (!isSupported) {
      return false;
    }

    await _ensureChain(
      chainId: chainId,
      chainName: chainName,
      rpcUrl: rpcUrl,
      extraRpcUrls: extraRpcUrls,
      explorerUrl: explorerUrl,
    );
    return true;
  }

  @override
  Future<String> sendContractTransaction({
    required String contractAddress,
    required String abiJson,
    required String functionName,
    List<dynamic> parameters = const [],
    BigInt? valueWei,
  }) async {
    final address = await activeAddress();
    if (address == null) {
      throw Exception('Connect a browser wallet before sending transactions.');
    }

    _provider ??= Web3Provider.fromEthereum(ethereum!);

    final contract = Contract(contractAddress, abiJson, _provider!.getSigner());
    final tx = await contract.send(
      functionName,
      parameters,
      valueWei == null ? null : TransactionOverride(value: valueWei),
    );

    return tx.hash;
  }

  @override
  Future<void> disconnect() async {
    _provider = null;
    _connectedAddress = null;
  }

  void _registerWalletListeners() {
    if (!isSupported || _listenersRegistered) {
      return;
    }

    ethereum!.onAccountsChanged((accounts) {
      _connectedAddress = accounts.isEmpty ? null : accounts.first;
      if (_connectedAddress == null) {
        _provider = null;
      }
    });
    ethereum!.onChainChanged((_) {
      activeAddress();
    });
    ethereum!.onDisconnect((_) {
      _provider = null;
      _connectedAddress = null;
    });

    _listenersRegistered = true;
  }

  Future<void> _ensureChain({
    required int chainId,
    required String chainName,
    required String rpcUrl,
    List<String> extraRpcUrls = const [],
    required String explorerUrl,
  }) async {
    final targetChainId = _chainHex(chainId);
    final currentChainId = await ethereum!.request<String>('eth_chainId');
    if (currentChainId.toLowerCase() == targetChainId.toLowerCase()) {
      return;
    }

    try {
      await ethereum!.request<void>('wallet_switchEthereumChain', [
        {'chainId': targetChainId},
      ]);
      return;
    } catch (_) {
      await ethereum!.request<void>('wallet_addEthereumChain', [
        {
          'chainId': targetChainId,
          'chainName': chainName,
          'rpcUrls': [rpcUrl, ...extraRpcUrls],
          'blockExplorerUrls': [explorerUrl],
          'nativeCurrency': {
            'name': 'Bitcoin',
            'symbol': 'BTC',
            'decimals': 18,
          },
        },
      ]);
    }

    await ethereum!.request<void>('wallet_switchEthereumChain', [
      {'chainId': targetChainId},
    ]);
  }

  String _chainHex(int chainId) => '0x${chainId.toRadixString(16)}';
}
