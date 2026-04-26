import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:reown_appkit/reown_appkit.dart';

import 'native_deep_link_handler.dart';

class NativeWalletAdapter {
  static bool _chainsConfigured = false;
  static const _connectTimeout = Duration(seconds: 45);
  static const _callbackPollInterval = Duration(seconds: 1);
  static const _appMetadataUrl = 'https://github.com/gethsun1/block-coop-mezo';
  static const _appMetadataIcon =
      'https://raw.githubusercontent.com/gethsun1/block-coop-mezo/main/mobile/assets/blockcoop_mezo_icon.png';

  ReownAppKitModal? _modal;
  ReownAppKitModalNetworkInfo? _mezoNetwork;
  String? _projectId;
  String? _connectedAddress;
  bool _isInitializing = false;
  Completer<String?>? _connectCompleter;

  bool get isPlatformSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  bool get isConfigured => isPlatformSupported && _projectId != null;

  bool get isConnected =>
      _connectedAddress != null && _connectedAddress!.trim().isNotEmpty;

  Future<int?> activeChainId() async {
    if (!isConnected || _mezoNetwork == null) {
      return null;
    }
    final chain = _mezoNetwork!.chainId;
    final parts = chain.split(':');
    if (parts.length != 2) {
      return null;
    }
    return int.tryParse(parts[1]);
  }

  Future<void> ensureInitialized({
    required BuildContext context,
    required String projectId,
    required int chainId,
    required String rpcUrl,
    List<String> extraRpcUrls = const [],
    required String explorerUrl,
  }) async {
    if (!isPlatformSupported) {
      return;
    }

    final normalizedProjectId = projectId.trim();
    if (normalizedProjectId.isEmpty) {
      _projectId = null;
      return;
    }

    if (_isInitializing) {
      while (_isInitializing) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      return;
    }

    if (_modal != null &&
        _projectId == normalizedProjectId &&
        _mezoNetwork?.chainId == 'eip155:$chainId') {
      return;
    }

    _isInitializing = true;
    try {
      _projectId = normalizedProjectId;
      _mezoNetwork = ReownAppKitModalNetworkInfo(
        name: 'Mezo Testnet',
        chainId: 'eip155:$chainId',
        currency: 'BTC',
        rpcUrl: rpcUrl,
        explorerUrl: explorerUrl,
        extraRpcUrls: extraRpcUrls,
        isTestNetwork: true,
      );

      _configureSupportedChains(_mezoNetwork!);

      final modal = ReownAppKitModal(
        context: context,
        projectId: normalizedProjectId,
        metadata: const PairingMetadata(
          name: 'BlockCoop Mezo',
          description: 'BlockCoop Mezo cooperative credit dashboard',
          url: _appMetadataUrl,
          icons: [_appMetadataIcon],
          redirect: Redirect(native: 'blockcoopmezo://'),
        ),
        optionalNamespaces: {
          NetworkUtils.eip155: RequiredNamespace(
            chains: [_mezoNetwork!.chainId],
            methods: NetworkUtils.defaultNetworkMethods[NetworkUtils.eip155]!,
            events: NetworkUtils.defaultNetworkEvents[NetworkUtils.eip155]!,
          ),
        },
        enableAnalytics: true,
        logLevel: LogLevel.nothing,
        disconnectOnDispose: false,
      );

      await modal.init();
      await modal.selectChain(_mezoNetwork!);

      _modal = modal;
      _connectedAddress = _extractAddress(modal);
      _registerModalListeners(modal);
      NativeDeepLinkHandler.attach(modal);
      await NativeDeepLinkHandler.checkInitialLink();
      _connectedAddress = _extractAddress(modal);
    } finally {
      _isInitializing = false;
    }
  }

  Future<String?> activeAddress() async {
    final modal = _modal;
    if (modal == null || !modal.isConnected) {
      _connectedAddress = null;
      return null;
    }

    _connectedAddress = _extractAddress(modal);
    return _connectedAddress;
  }

  Future<String?> connect() async {
    final modal = _modal;
    if (modal == null) {
      throw Exception(
        'Native wallet bridge is not initialized. Open the dashboard first and configure Reown project ID.',
      );
    }

    final existing = await activeAddress();
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }

    final completer = Completer<String?>();
    _connectCompleter = completer;
    Timer? callbackPoller;

    try {
      await modal.selectChain(_mezoNetwork!, switchChain: true);
      await modal.openModalView();

      if (!completer.isCompleted) {
        callbackPoller = Timer.periodic(_callbackPollInterval, (_) {
          NativeDeepLinkHandler.checkInitialLink();
        });
      }

      return await completer.future.timeout(
        _connectTimeout,
        onTimeout: () {
          throw Exception(
            'Wallet connection timed out. If MetaMask opened, switch back to BlockCoop Mezo after approving the request and try again.',
          );
        },
      );
    } finally {
      callbackPoller?.cancel();
      if (identical(_connectCompleter, completer)) {
        _connectCompleter = null;
      }
    }
  }

  Future<bool> switchToMezoChain() async {
    final modal = _modal;
    if (modal == null || _mezoNetwork == null) {
      return false;
    }

    await modal.selectChain(_mezoNetwork!, switchChain: true);
    return true;
  }

  Future<String> sendContractTransaction({
    required String contractAddress,
    required String abiJson,
    required String functionName,
    List<dynamic> parameters = const [],
    BigInt? valueWei,
  }) async {
    final modal = _modal;
    if (modal == null || modal.session == null) {
      throw Exception('Connect a mobile wallet before sending transactions.');
    }

    final walletAddress = await activeAddress();
    if (walletAddress == null) {
      throw Exception('No connected mobile wallet account is active.');
    }

    await modal.selectChain(_mezoNetwork!, switchChain: true);

    final response = await modal.requestWriteContract(
      topic: modal.session!.topic,
      chainId: _mezoNetwork!.chainId,
      deployedContract: DeployedContract(
        ContractAbi.fromJson(abiJson, 'Contract'),
        EthereumAddress.fromHex(contractAddress),
      ),
      functionName: functionName,
      transaction: Transaction(
        from: EthereumAddress.fromHex(walletAddress),
        value: valueWei == null ? null : EtherAmount.inWei(valueWei),
      ),
      parameters: parameters,
    );

    if (response is String) {
      return response;
    }

    if (response is Map && response['hash'] is String) {
      return response['hash'] as String;
    }

    return response.toString();
  }

  Future<void> disconnect() async {
    final modal = _modal;
    if (modal != null && modal.isConnected) {
      await modal.disconnect();
    }
    _connectedAddress = null;
  }

  Future<void> dispose() async {
    _connectCompleter = null;
    _connectedAddress = null;
    final modal = _modal;
    _modal = null;
    if (modal != null) {
      await modal.dispose();
    }
  }

  void _registerModalListeners(ReownAppKitModal modal) {
    modal.onModalConnect.subscribe(_handleConnect);
    modal.onModalUpdate.subscribe(_handleConnect);
    modal.onSessionUpdateEvent.subscribe(_handleSessionUpdate);
    modal.onModalDisconnect.subscribe(_handleDisconnect);
    modal.onModalError.subscribe(_handleError);
  }

  void _handleConnect(ModalConnect? _) {
    _connectedAddress = _extractAddress(_modal);
    final completer = _connectCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete(_connectedAddress);
    }
  }

  void _handleSessionUpdate(SessionUpdate? _) {
    _connectedAddress = _extractAddress(_modal);
  }

  void _handleDisconnect(ModalDisconnect? _) {
    _connectedAddress = null;
    final completer = _connectCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete(null);
    }
  }

  void _handleError(ModalError? error) {
    final completer = _connectCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.completeError(
        Exception(error?.message ?? 'Wallet connection failed.'),
      );
    }
  }

  String? _extractAddress(ReownAppKitModal? modal) {
    if (modal == null || modal.session == null) {
      return null;
    }

    return modal.session!.getAddress(NetworkUtils.eip155);
  }

  void _configureSupportedChains(ReownAppKitModalNetworkInfo mezoNetwork) {
    if (_chainsConfigured) {
      return;
    }

    final namespaces = ReownAppKitModalNetworks.getAllSupportedNamespaces()
        .toList(growable: false);
    for (final namespace in namespaces) {
      ReownAppKitModalNetworks.removeSupportedNetworks(namespace);
    }

    ReownAppKitModalNetworks.addSupportedNetworks(NetworkUtils.eip155, [
      mezoNetwork,
    ]);
    _chainsConfigured = true;
  }
}
