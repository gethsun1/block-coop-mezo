import 'dart:async';
import 'dart:convert';

import 'package:blockcoop_mezo/core/abi_catalog.dart';
import 'package:blockcoop_mezo/core/app_config.dart';
import 'package:blockcoop_mezo/core/constants.dart';
import 'package:blockcoop_mezo/models/dashboard_models.dart';
import 'package:blockcoop_mezo/services/browser_wallet_adapter.dart';
import 'package:blockcoop_mezo/services/native_wallet_adapter.dart';
import 'package:blockcoop_mezo/services/rpc_http_client.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:web3dart/crypto.dart';
import 'package:web3dart/web3dart.dart';

class Web3Service {
  Web3Service({http.Client? httpClient})
    : this._(
        httpClient ?? createRpcHttpClient(rpcUrl: AppConfig.instance.rpcUrl),
      );

  Web3Service._(this._httpClient)
    : _client = Web3Client(AppConfig.instance.rpcUrl, _httpClient);

  final http.Client _httpClient;
  final Web3Client _client;
  final _browserWallet = createBrowserWalletAdapter();
  final _nativeWallet = NativeWalletAdapter();

  Credentials? _credentials;
  String? _sessionPrivateKey;
  String? _signerAddress;
  DeployedContract? _vaultContract;
  DeployedContract? _passportReadContract;
  DeployedContract? _passportAdminContract;
  DeployedContract? _musdContract;

  String get rpcUrl => AppConfig.instance.rpcUrl;
  String get walletRpcUrl => AppConfig.instance.walletRpcUrl;
  List<String> get walletExtraRpcUrls => AppConfig.instance.walletExtraRpcUrls;
  String get configuredOwnerAddress => AppConfig.instance.ownerAddress;
  String get configuredVaultAddress => AppConfig.instance.vaultAddress;
  String get configuredGovernorAddress => AppConfig.instance.governorAddress;
  String get configuredMusdAddress => AppConfig.instance.musdAddress;
  String get configuredPassportRegistryAddress =>
      AppConfig.instance.passportRegistryAddress;
  String get explorerBaseUrl => AppConfig.instance.explorerBaseUrl;
  String get governanceMode => AppConfig.instance.governanceMode;
  String get reownProjectId => AppConfig.instance.reownProjectId;
  bool get hasVaultAddress => configuredVaultAddress.isNotEmpty;
  bool get hasOwnerAddress => configuredOwnerAddress.isNotEmpty;
  bool get hasGovernorAddress => configuredGovernorAddress.isNotEmpty;
  bool get _usesBrowserWallet => kIsWeb;
  bool get _usesNativeWallet =>
      !_usesBrowserWallet && _nativeWallet.isPlatformSupported;
  bool get supportsWalletConnection =>
      _usesBrowserWallet ? _browserWallet.isSupported : _usesNativeWallet;
  bool get walletConnectionReady => _usesBrowserWallet
      ? _browserWallet.isSupported
      : (_usesNativeWallet && reownProjectId.isNotEmpty);
  bool get nativeWalletSetupRequired =>
      _usesNativeWallet && reownProjectId.isEmpty;
  bool get hasConnectedWallet => _usesBrowserWallet
      ? _browserWallet.isConnected
      : _nativeWallet.isConnected;
  bool get hasSigner => hasConnectedWallet || _activePrivateKey.isNotEmpty;
  int get expectedChainId => AppConfig.instance.chainId;

  String get _activePrivateKey => _sessionPrivateKey?.trim().isNotEmpty == true
      ? _sessionPrivateKey!.trim()
      : AppConfig.instance.privateKey.trim();

  Future<String?> configureSessionPrivateKey(String privateKey) async {
    if (_usesBrowserWallet) {
      await _browserWallet.disconnect();
    }
    if (_usesNativeWallet) {
      await _nativeWallet.disconnect();
    }
    final normalized = privateKey.trim();
    _sessionPrivateKey = normalized.isEmpty ? null : normalized;
    _credentials = null;
    _signerAddress = null;
    return signerAddress();
  }

  Future<void> ensureWalletSession(BuildContext context) async {
    if (!_usesNativeWallet) {
      return;
    }

    await _nativeWallet.ensureInitialized(
      context: context,
      projectId: reownProjectId,
      chainId: expectedChainId,
      rpcUrl: walletRpcUrl,
      extraRpcUrls: walletExtraRpcUrls,
      explorerUrl: explorerBaseUrl,
    );
  }

  Future<String?> connectWallet() async {
    _sessionPrivateKey = null;
    _credentials = null;
    if (_usesBrowserWallet && _browserWallet.isSupported) {
      _signerAddress = await _browserWallet.connect(
        chainId: expectedChainId,
        chainName: CoreConstants.mezoNetworkName,
        rpcUrl: walletRpcUrl,
        extraRpcUrls: walletExtraRpcUrls,
        explorerUrl: explorerBaseUrl,
      );
    } else if (_usesNativeWallet) {
      _signerAddress = await _nativeWallet.connect();
    } else {
      _signerAddress = null;
    }
    return signerAddress();
  }

  Future<void> disconnectWallet() async {
    if (_usesBrowserWallet) {
      await _browserWallet.disconnect();
    }
    if (_usesNativeWallet) {
      await _nativeWallet.disconnect();
    }
    _signerAddress = null;
  }

  Future<bool> isConnectedWalletOnExpectedNetwork() async {
    if (!hasConnectedWallet) {
      return false;
    }

    if (_usesBrowserWallet && _browserWallet.isConnected) {
      final chainId = await _browserWallet.activeChainId();
      return chainId == expectedChainId;
    }

    if (_usesNativeWallet && _nativeWallet.isConnected) {
      final chainId = await _nativeWallet.activeChainId();
      return chainId == expectedChainId;
    }

    return false;
  }

  Future<bool> switchConnectedWalletToExpectedNetwork() async {
    if (_usesBrowserWallet && _browserWallet.isConnected) {
      return _browserWallet.switchToChain(
        chainId: expectedChainId,
        chainName: CoreConstants.mezoNetworkName,
        rpcUrl: walletRpcUrl,
        extraRpcUrls: walletExtraRpcUrls,
        explorerUrl: explorerBaseUrl,
      );
    }

    if (_usesNativeWallet && _nativeWallet.isConnected) {
      return _nativeWallet.switchToMezoChain();
    }

    return false;
  }

  Future<String> defaultMemberAddress() async {
    if (AppConfig.instance.memberAddress.isNotEmpty) {
      return AppConfig.instance.memberAddress;
    }

    return (await signerAddress()) ?? '';
  }

  Future<String?> signerAddress() async {
    final walletAddress = _usesBrowserWallet
        ? await _browserWallet.activeAddress()
        : null;
    if (walletAddress != null && walletAddress.isNotEmpty) {
      _signerAddress = walletAddress;
      return _signerAddress;
    }

    final nativeWalletAddress = _usesNativeWallet
        ? await _nativeWallet.activeAddress()
        : null;
    if (nativeWalletAddress != null && nativeWalletAddress.isNotEmpty) {
      _signerAddress = nativeWalletAddress;
      return _signerAddress;
    }

    _signerAddress = null;

    if (_activePrivateKey.isEmpty) {
      return null;
    }

    final address = _credentialsForWrites().address;
    _signerAddress = address.hexEip55;
    return _signerAddress;
  }

  Future<CoopStats> getCoopStats() async {
    final contract = await _loadVaultContract();
    final tvl = await _callUint256(contract, 'totalValueLocked');
    final debt = await _callUint256(contract, 'totalOutstandingPrincipal');

    return CoopStats(totalValueLocked: tvl, totalMusdDebt: debt);
  }

  Future<MemberSnapshot> getMemberSnapshot({
    required String memberAddress,
  }) async {
    final member = _addressFrom(memberAddress);
    final vault = await _loadVaultContract();

    final positionResult = await _client.call(
      contract: vault,
      function: vault.function('getPosition'),
      params: [member],
    );
    final position = List<dynamic>.from(positionResult.first as List<dynamic>);

    final joinedCoopAt = await _callUint256(
      vault,
      'joinedCoopAt',
      params: [member],
    );
    final isActiveMember = await _callBool(
      vault,
      'isActiveMember',
      params: [member],
    );
    final musd = await _loadMusdContract(vault);
    final musdBalance = await _callUint256(musd, 'balanceOf', params: [member]);
    final musdAllowanceToVault = await _callUint256(
      musd,
      'allowance',
      params: [member, vault.address],
    );
    final passportRegistered = await _isPassportRegistered(vault, member);

    return MemberSnapshot(
      address: member.hexEip55,
      nativeCollateral: position[1] as BigInt,
      wrappedCollateral: position[2] as BigInt,
      normalizedCollateral: position[3] as BigInt,
      principalDebt: position[4] as BigInt,
      accruedInterest: position[5] as BigInt,
      creditLimit: position[6] as BigInt,
      claimableYield: position[7] as BigInt,
      pendingYield: position[8] as BigInt,
      availableCredit: position[9] as BigInt,
      musdBalance: musdBalance,
      musdAllowanceToVault: musdAllowanceToVault,
      passportRegistered: passportRegistered,
      joinedCoopAt: joinedCoopAt,
      isActiveMember: isActiveMember,
    );
  }

  Future<String> updatePassportStatus({
    required String memberAddress,
    required bool registered,
    required bool verified,
    required bool member,
    String mezoId = '',
  }) async {
    final registryAddress = configuredPassportRegistryAddress;
    if (registryAddress.isEmpty) {
      throw Exception('Passport registry address is missing from app config.');
    }

    final passport = await _loadPassportAdminContract(
      _addressFrom(registryAddress),
    );
    final txHash = await _sendWriteTransaction(
      contract: passport,
      abiAssetPath: AbiCatalog.passportWrite,
      functionName: 'setStatus',
      parameters: [
        _addressFrom(memberAddress),
        registered,
        verified,
        member,
        _bytes32Value(mezoId),
      ],
    );

    return txHash;
  }

  Future<String> joinCoop({required String memberAddress}) async {
    final normalizedAddress = _addressFrom(memberAddress).hexEip55;
    final signer = await signerAddress();

    if (signer == null) {
      throw Exception(
        'A connected wallet or signer key is required to submit joinCoop.',
      );
    }

    if (signer.toLowerCase() != normalizedAddress.toLowerCase()) {
      throw Exception(
        'The active signer does not match the dashboard wallet address.',
      );
    }

    final snapshot = await getMemberSnapshot(memberAddress: normalizedAddress);
    if (!snapshot.passportRegistered) {
      throw Exception('Mezo Passport is not registered for this address.');
    }
    if (snapshot.hasJoinedCoop) {
      throw Exception('This address already joined the coop.');
    }

    final vault = await _loadVaultContract();
    final txHash = await _sendWriteTransaction(
      contract: vault,
      abiAssetPath: AbiCatalog.vault,
      functionName: 'joinCoop',
    );

    return txHash;
  }

  Future<String> depositNative({
    required String memberAddress,
    required BigInt amount,
  }) async {
    final normalizedAddress = _addressFrom(memberAddress).hexEip55;
    final signer = await signerAddress();

    if (amount <= BigInt.zero) {
      throw Exception('Deposit amount must be greater than zero.');
    }

    if (signer == null) {
      throw Exception(
        'A connected wallet or signer key is required to deposit collateral.',
      );
    }

    if (signer.toLowerCase() != normalizedAddress.toLowerCase()) {
      throw Exception(
        'The active signer does not match the dashboard wallet address.',
      );
    }

    final snapshot = await getMemberSnapshot(memberAddress: normalizedAddress);
    if (!snapshot.passportRegistered) {
      throw Exception('Register this wallet in the passport registry first.');
    }

    final vault = await _loadVaultContract();
    final txHash = await _sendWriteTransaction(
      contract: vault,
      abiAssetPath: AbiCatalog.vault,
      functionName: 'depositNative',
      value: EtherAmount.inWei(amount),
    );

    return txHash;
  }

  Future<String> setCreditLimit({
    required String memberAddress,
    required BigInt amount,
  }) async {
    if (amount < BigInt.zero) {
      throw Exception('Credit limit cannot be negative.');
    }

    if (governanceMode.toLowerCase() == 'contract') {
      throw Exception(
        'This deployment is using the governor contract. Credit limit changes must go through proposals, voting, and execution.',
      );
    }

    final signer = await signerAddress();
    if (signer == null) {
      throw Exception(
        'A connected wallet or signer key is required to set credit limits.',
      );
    }

    if (hasGovernorAddress &&
        signer.toLowerCase() != configuredGovernorAddress.toLowerCase()) {
      throw Exception(
        'The active signer does not match the configured governor address.',
      );
    }

    final vault = await _loadVaultContract();
    final txHash = await _sendWriteTransaction(
      contract: vault,
      abiAssetPath: AbiCatalog.vault,
      functionName: 'setCreditLimit',
      parameters: [_addressFrom(memberAddress), amount],
    );

    return txHash;
  }

  Future<String> borrow({
    required String memberAddress,
    required BigInt amount,
  }) async {
    final normalizedAddress = _addressFrom(memberAddress).hexEip55;
    final signer = await signerAddress();

    if (amount <= BigInt.zero) {
      throw Exception('Borrow amount must be greater than zero.');
    }

    if (signer == null) {
      throw Exception(
        'A connected wallet or signer key is required to submit borrow.',
      );
    }

    if (signer.toLowerCase() != normalizedAddress.toLowerCase()) {
      throw Exception(
        'The active signer does not match the dashboard wallet address.',
      );
    }

    final snapshot = await getMemberSnapshot(memberAddress: normalizedAddress);
    if (!snapshot.passportRegistered) {
      throw Exception('Mezo Passport is not registered for this address.');
    }
    if (!snapshot.hasJoinedCoop) {
      throw Exception('Join the coop before borrowing MUSD.');
    }
    if (snapshot.availableCredit < amount) {
      throw Exception('Borrow amount exceeds available credit.');
    }

    final vault = await _loadVaultContract();
    final txHash = await _sendWriteTransaction(
      contract: vault,
      abiAssetPath: AbiCatalog.vault,
      functionName: 'borrow',
      parameters: [amount],
    );

    return txHash;
  }

  Future<String> approveMusd({
    required String memberAddress,
    required BigInt amount,
  }) async {
    final normalizedAddress = _addressFrom(memberAddress).hexEip55;
    final signer = await signerAddress();

    if (amount <= BigInt.zero) {
      throw Exception('Approval amount must be greater than zero.');
    }

    if (signer == null) {
      throw Exception(
        'A connected wallet or signer key is required to approve MUSD.',
      );
    }

    if (signer.toLowerCase() != normalizedAddress.toLowerCase()) {
      throw Exception(
        'The active signer does not match the dashboard wallet address.',
      );
    }

    final vault = await _loadVaultContract();
    final musd = await _loadMusdContract(vault);

    final txHash = await _sendWriteTransaction(
      contract: musd,
      abiAssetPath: AbiCatalog.musd,
      functionName: 'approve',
      parameters: [vault.address, amount],
    );

    return txHash;
  }

  Future<String> repay({
    required String memberAddress,
    required BigInt amount,
  }) async {
    final normalizedAddress = _addressFrom(memberAddress).hexEip55;
    final signer = await signerAddress();

    if (amount <= BigInt.zero) {
      throw Exception('Repay amount must be greater than zero.');
    }

    if (signer == null) {
      throw Exception(
        'A connected wallet or signer key is required to submit repay.',
      );
    }

    if (signer.toLowerCase() != normalizedAddress.toLowerCase()) {
      throw Exception(
        'The active signer does not match the dashboard wallet address.',
      );
    }

    final snapshot = await getMemberSnapshot(memberAddress: normalizedAddress);
    if (!snapshot.passportRegistered) {
      throw Exception('Mezo Passport is not registered for this address.');
    }
    if (snapshot.totalDebt == BigInt.zero) {
      throw Exception('There is no debt to repay.');
    }
    if (snapshot.musdBalance < amount) {
      throw Exception('Repay amount exceeds wallet MUSD balance.');
    }
    if (snapshot.musdAllowanceToVault < amount) {
      throw Exception('Approve MUSD to the vault before repaying.');
    }

    final vault = await _loadVaultContract();
    final txHash = await _sendWriteTransaction(
      contract: vault,
      abiAssetPath: AbiCatalog.vault,
      functionName: 'repay',
      parameters: [amount],
    );

    return txHash;
  }

  Future<TransactionReceipt> waitForTransactionReceipt(
    String txHash, {
    Duration timeout = const Duration(minutes: 2),
    Duration pollInterval = const Duration(seconds: 2),
  }) async {
    final startedAt = DateTime.now();

    while (true) {
      final receipt = await _client.getTransactionReceipt(txHash);
      if (receipt != null) {
        return receipt;
      }

      if (DateTime.now().difference(startedAt) >= timeout) {
        throw Exception(
          'Transaction submitted, but confirmation is taking longer than expected. Refresh later with tx $txHash.',
        );
      }

      await Future<void>.delayed(pollInterval);
    }
  }

  bool canSignFor(String memberAddress, {String? signer}) {
    if (!hasSigner) {
      return false;
    }

    final normalized = memberAddress.trim();
    if (normalized.isEmpty) {
      return false;
    }

    final activeSigner = signer ?? _signerAddress;
    if (activeSigner == null) {
      return false;
    }

    return activeSigner.toLowerCase() == normalized.toLowerCase();
  }

  void dispose() {
    unawaited(_nativeWallet.dispose());
    _client.dispose();
    _httpClient.close();
  }

  Future<DeployedContract> _loadVaultContract() async {
    if (!hasVaultAddress) {
      throw Exception(
        'BLOCKCOOP_VAULT_ADDRESS is missing. Deploy the contracts first or update mobile/assets/config/runtime.json.',
      );
    }

    if (_vaultContract != null) {
      return _vaultContract!;
    }

    final abi = await rootBundle.loadString(AbiCatalog.vault);
    _vaultContract = DeployedContract(
      ContractAbi.fromJson(abi, 'BlockCoopVault'),
      _addressFrom(configuredVaultAddress),
    );
    return _vaultContract!;
  }

  Future<DeployedContract> _loadPassportReadContract(
    EthereumAddress registryAddress,
  ) async {
    if (_passportReadContract != null &&
        _passportReadContract!.address.hex.toLowerCase() ==
            registryAddress.hex.toLowerCase()) {
      return _passportReadContract!;
    }

    final abi = await rootBundle.loadString(AbiCatalog.passportRead);
    _passportReadContract = DeployedContract(
      ContractAbi.fromJson(abi, 'IPassport'),
      registryAddress,
    );
    return _passportReadContract!;
  }

  Future<DeployedContract> _loadPassportAdminContract(
    EthereumAddress registryAddress,
  ) async {
    if (_passportAdminContract != null &&
        _passportAdminContract!.address.hex.toLowerCase() ==
            registryAddress.hex.toLowerCase()) {
      return _passportAdminContract!;
    }

    final abi = await rootBundle.loadString(AbiCatalog.passportWrite);
    _passportAdminContract = DeployedContract(
      ContractAbi.fromJson(abi, 'PassportRegistry'),
      registryAddress,
    );
    return _passportAdminContract!;
  }

  Future<DeployedContract> _loadMusdContract(DeployedContract vault) async {
    if (_musdContract != null) {
      return _musdContract!;
    }

    EthereumAddress musdAddress;
    if (configuredMusdAddress.trim().isNotEmpty) {
      musdAddress = _addressFrom(configuredMusdAddress);
    } else {
      final result = await _client.call(
        contract: vault,
        function: vault.function('musd'),
        params: const [],
      );
      musdAddress = result.first as EthereumAddress;
    }

    final abi = await rootBundle.loadString(AbiCatalog.musd);
    _musdContract = DeployedContract(
      ContractAbi.fromJson(abi, 'IMUSD'),
      musdAddress,
    );
    return _musdContract!;
  }

  Future<String> _sendWriteTransaction({
    required DeployedContract contract,
    required String abiAssetPath,
    required String functionName,
    List<dynamic> parameters = const [],
    EtherAmount? value,
  }) async {
    if (_usesBrowserWallet && _browserWallet.isConnected) {
      final abi = await _loadAbiString(abiAssetPath);
      return _browserWallet.sendContractTransaction(
        contractAddress: contract.address.hexEip55,
        abiJson: abi,
        functionName: functionName,
        parameters: _normalizeWriteParameters(parameters),
        valueWei: value?.getInWei,
      );
    }

    if (_usesNativeWallet && _nativeWallet.isConnected) {
      final abi = await _loadAbiString(abiAssetPath);
      return _nativeWallet.sendContractTransaction(
        contractAddress: contract.address.hexEip55,
        abiJson: abi,
        functionName: functionName,
        parameters: parameters,
        valueWei: value?.getInWei,
      );
    }

    return _client.sendTransaction(
      _credentialsForWrites(),
      Transaction.callContract(
        contract: contract,
        function: contract.function(functionName),
        parameters: parameters,
        value: value,
      ),
      chainId: expectedChainId,
    );
  }

  Future<String> _loadAbiString(String assetPath) {
    return rootBundle.loadString(assetPath);
  }

  Future<bool> _isPassportRegistered(
    DeployedContract vault,
    EthereumAddress member,
  ) async {
    final registryResult = await _client.call(
      contract: vault,
      function: vault.function('PASSPORT_REGISTRY_ADDRESS'),
      params: const [],
    );
    final passport = await _loadPassportReadContract(
      registryResult.first as EthereumAddress,
    );

    final result = await _client.call(
      contract: passport,
      function: passport.function('isRegistered'),
      params: [member],
    );

    return result.first as bool;
  }

  Future<BigInt> _callUint256(
    DeployedContract contract,
    String functionName, {
    List<dynamic> params = const [],
  }) async {
    final result = await _client.call(
      contract: contract,
      function: contract.function(functionName),
      params: params,
    );
    return result.first as BigInt;
  }

  Future<bool> _callBool(
    DeployedContract contract,
    String functionName, {
    List<dynamic> params = const [],
  }) async {
    final result = await _client.call(
      contract: contract,
      function: contract.function(functionName),
      params: params,
    );
    return result.first as bool;
  }

  EthereumAddress _addressFrom(String value) {
    try {
      return EthereumAddress.fromHex(value.trim());
    } catch (_) {
      throw Exception('Invalid EVM address: $value');
    }
  }

  Credentials _credentialsForWrites() {
    if (_credentials != null) {
      return _credentials!;
    }

    if (_activePrivateKey.isEmpty) {
      throw Exception('No active signer private key is configured.');
    }

    _credentials = EthPrivateKey.fromHex(_activePrivateKey);
    return _credentials!;
  }

  Uint8List _bytes32Value(String value) {
    final normalized = value.trim();
    if (normalized.isEmpty) {
      return Uint8List(32);
    }

    if (normalized.startsWith('0x')) {
      final hex = normalized.substring(2);
      if (hex.length > 64) {
        throw Exception('Mezo ID hex value is longer than 32 bytes.');
      }

      final padded = hex.padRight(64, '0');
      return Uint8List.fromList(hexToBytes(padded));
    }

    final encoded = utf8.encode(normalized);
    if (encoded.length > 32) {
      throw Exception('Mezo ID text must be 32 bytes or fewer.');
    }

    return Uint8List.fromList([
      ...encoded,
      ...List.filled(32 - encoded.length, 0),
    ]);
  }

  List<dynamic> _normalizeWriteParameters(List<dynamic> parameters) {
    return parameters.map(_normalizeWriteValue).toList(growable: false);
  }

  dynamic _normalizeWriteValue(dynamic value) {
    if (value is EthereumAddress) {
      return value.hexEip55;
    }

    if (value is Uint8List) {
      return bytesToHex(value, include0x: true);
    }

    if (value is List<dynamic>) {
      return value.map(_normalizeWriteValue).toList(growable: false);
    }

    return value;
  }
}
