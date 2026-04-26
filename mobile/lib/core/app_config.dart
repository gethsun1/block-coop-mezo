import 'dart:convert';

import 'package:blockcoop_mezo/core/constants.dart';
import 'package:flutter/services.dart';

class AppConfig {
  const AppConfig({
    required this.rpcUrl,
    required this.walletRpcUrl,
    required this.walletExtraRpcUrls,
    required this.ownerAddress,
    required this.vaultAddress,
    required this.reserveAddress,
    required this.governorAddress,
    required this.musdAddress,
    required this.wrappedBtcAddress,
    required this.passportRegistryAddress,
    required this.btcPriceOracleAddress,
    required this.memberAddress,
    required this.privateKey,
    required this.chainId,
    required this.governanceMode,
    required this.explorerBaseUrl,
    required this.reownProjectId,
    required this.goldskyGraphqlUrl,
  });

  final String rpcUrl;
  final String walletRpcUrl;
  final List<String> walletExtraRpcUrls;
  final String ownerAddress;
  final String vaultAddress;
  final String reserveAddress;
  final String governorAddress;
  final String musdAddress;
  final String wrappedBtcAddress;
  final String passportRegistryAddress;
  final String btcPriceOracleAddress;
  final String memberAddress;
  final String privateKey;
  final int chainId;
  final String governanceMode;
  final String explorerBaseUrl;
  final String reownProjectId;
  final String goldskyGraphqlUrl;

  static const String _envRpcUrl = String.fromEnvironment(
    'MEZO_TESTNET_RPC_URL',
    defaultValue: '',
  );
  static const String _envSpectrumRpcUrl = String.fromEnvironment(
    'SPECTRUM_MEZO_TESTNET_RPC',
    defaultValue: '',
  );
  static const String _envOwnerAddress = String.fromEnvironment(
    'BLOCKCOOP_OWNER_ADDRESS',
    defaultValue: '',
  );
  static const String _envReserveAddress = String.fromEnvironment(
    'BLOCKCOOP_RESERVE_ADDRESS',
    defaultValue: '',
  );
  static const String _envGovernorAddress = String.fromEnvironment(
    'BLOCKCOOP_GOVERNOR_ADDRESS',
    defaultValue: '',
  );
  static const String _envWrappedBtcAddress = String.fromEnvironment(
    'WRAPPED_BTC_ADDRESS',
    defaultValue: '',
  );
  static const String _envPassportRegistryAddress = String.fromEnvironment(
    'PASSPORT_REGISTRY_ADDRESS',
    defaultValue: '',
  );
  static const String _envBtcPriceOracleAddress = String.fromEnvironment(
    'BTC_PRICE_ORACLE_ADDRESS',
    defaultValue: '',
  );
  static const String _envMemberAddress = String.fromEnvironment(
    'MEZO_MEMBER_ADDRESS',
    defaultValue: '',
  );
  static const String _envPrivateKey = String.fromEnvironment(
    'MEZO_PRIVATE_KEY',
    defaultValue: '',
  );
  static const String _envGovernanceMode = String.fromEnvironment(
    'BLOCKCOOP_GOVERNANCE_MODE',
    defaultValue: '',
  );
  static const String _envExplorerBaseUrl = String.fromEnvironment(
    'BLOCKCOOP_EXPLORER_BASE_URL',
    defaultValue: '',
  );
  static const String _envReownProjectId = String.fromEnvironment(
    'REOWN_PROJECT_ID',
    defaultValue: '',
  );
  static const String _envGoldskyGraphqlUrl = String.fromEnvironment(
    'GOLDSKY_GRAPHQL_URL',
    defaultValue: '',
  );

  static AppConfig _instance = AppConfig(
    rpcUrl: _resolvedEnvRpcUrl.isNotEmpty
        ? _resolvedEnvRpcUrl
        : 'https://rpc.test.mezo.org/',
    walletRpcUrl: _resolvedEnvWalletRpcUrl.isNotEmpty
        ? _resolvedEnvWalletRpcUrl
        : (_resolvedEnvRpcUrl.isNotEmpty
              ? _resolvedEnvRpcUrl
              : 'https://rpc.test.mezo.org/'),
    walletExtraRpcUrls: _buildRpcAlternates(
      primaryRpcUrl: _resolvedEnvWalletRpcUrl.isNotEmpty
          ? _resolvedEnvWalletRpcUrl
          : (_resolvedEnvRpcUrl.isNotEmpty
                ? _resolvedEnvRpcUrl
                : 'https://rpc.test.mezo.org/'),
      candidates: [_resolvedEnvRpcUrl, 'https://rpc.test.mezo.org/'],
    ),
    ownerAddress: _envOwnerAddress,
    vaultAddress: CoreConstants.mezoVaultAddress,
    reserveAddress: _envReserveAddress,
    governorAddress: _envGovernorAddress,
    musdAddress: CoreConstants.mezoMusdAddress,
    wrappedBtcAddress: _envWrappedBtcAddress,
    passportRegistryAddress: _envPassportRegistryAddress,
    btcPriceOracleAddress: _envBtcPriceOracleAddress,
    memberAddress: _envMemberAddress,
    privateKey: _envPrivateKey,
    chainId: CoreConstants.mezoChainId,
    governanceMode: _envGovernanceMode,
    explorerBaseUrl: _envExplorerBaseUrl,
    reownProjectId: _envReownProjectId,
    goldskyGraphqlUrl: _envGoldskyGraphqlUrl,
  );

  static AppConfig get instance => _instance;

  static Future<void> load() async {
    Map<String, dynamic> runtime = const {};

    try {
      final raw = await rootBundle.loadString('assets/config/runtime.json');
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        runtime = decoded;
      }
    } catch (_) {
      runtime = const {};
    }

    final resolvedRpcUrl = _normalizeRpcUrl(
      _pickString(
        override: _resolvedEnvRpcUrl,
        runtimeValue: runtime['rpcUrl'],
        fallback: 'https://rpc.test.mezo.org/',
      ),
    );
    final resolvedWalletRpcUrl = _normalizeRpcUrl(
      _pickString(
        override: _resolvedEnvWalletRpcUrl,
        runtimeValue: runtime['walletRpcUrl'],
        fallback: resolvedRpcUrl,
      ),
    );
    final resolvedWalletExtraRpcUrls = _buildRpcAlternates(
      primaryRpcUrl: resolvedWalletRpcUrl,
      candidates: [
        runtime['walletExtraRpcUrls'],
        runtime['rpcFallbackUrls'],
        resolvedRpcUrl,
        'https://rpc.test.mezo.org/',
      ],
    );

    _instance = AppConfig(
      rpcUrl: resolvedRpcUrl,
      walletRpcUrl: resolvedWalletRpcUrl,
      walletExtraRpcUrls: resolvedWalletExtraRpcUrls,
      ownerAddress: _pickString(
        override: _envOwnerAddress,
        runtimeValue: runtime['ownerAddress'],
      ),
      vaultAddress: CoreConstants.mezoVaultAddress,
      reserveAddress: _pickString(
        override: _envReserveAddress,
        runtimeValue: runtime['reserveAddress'],
      ),
      governorAddress: _pickString(
        override: _envGovernorAddress,
        runtimeValue: runtime['governorAddress'],
      ),
      musdAddress: CoreConstants.mezoMusdAddress,
      wrappedBtcAddress: _pickString(
        override: _envWrappedBtcAddress,
        runtimeValue: runtime['wrappedBtcAddress'],
      ),
      passportRegistryAddress: _pickString(
        override: _envPassportRegistryAddress,
        runtimeValue: runtime['passportRegistryAddress'],
      ),
      btcPriceOracleAddress: _pickString(
        override: _envBtcPriceOracleAddress,
        runtimeValue: runtime['btcPriceOracleAddress'],
      ),
      memberAddress: _pickString(
        override: _envMemberAddress,
        runtimeValue: runtime['defaultMemberAddress'],
      ),
      privateKey: _pickString(
        override: _envPrivateKey,
        runtimeValue: runtime['signerPrivateKey'],
      ),
      chainId: CoreConstants.mezoChainId,
      governanceMode: _pickString(
        override: _envGovernanceMode,
        runtimeValue: runtime['governanceMode'],
      ),
      explorerBaseUrl: _pickString(
        override: _envExplorerBaseUrl,
        runtimeValue: runtime['explorerBaseUrl'],
        fallback: 'https://explorer.test.mezo.org',
      ),
      reownProjectId: _pickString(
        override: _envReownProjectId,
        runtimeValue: runtime['reownProjectId'],
      ),
      goldskyGraphqlUrl: _pickString(
        override: _envGoldskyGraphqlUrl,
        runtimeValue: runtime['goldskyGraphqlUrl'],
      ),
    );
  }

  static String _pickString({
    required String override,
    Object? runtimeValue,
    String fallback = '',
  }) {
    if (override.trim().isNotEmpty) {
      return override.trim();
    }

    if (runtimeValue is String && runtimeValue.trim().isNotEmpty) {
      return runtimeValue.trim();
    }

    return fallback;
  }

  static String get _resolvedEnvRpcUrl {
    if (_envRpcUrl.trim().isNotEmpty) {
      return _normalizeRpcUrl(_envRpcUrl.trim());
    }

    return _normalizeRpcUrl(_envSpectrumRpcUrl.trim());
  }

  static String get _resolvedEnvWalletRpcUrl {
    if (_envSpectrumRpcUrl.trim().isNotEmpty) {
      return _normalizeRpcUrl(_envSpectrumRpcUrl.trim());
    }

    return _resolvedEnvRpcUrl;
  }

  static String _normalizeRpcUrl(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return '';
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return trimmed;
    }

    if (uri.path.isEmpty) {
      return uri.replace(path: '/').toString();
    }

    return trimmed;
  }

  static List<String> _buildRpcAlternates({
    required String primaryRpcUrl,
    List<Object?> candidates = const [],
  }) {
    final alternates = <String>[];

    for (final candidate in candidates) {
      _appendRpcCandidates(
        alternates,
        primaryRpcUrl: primaryRpcUrl,
        candidate: candidate,
      );
    }

    return List.unmodifiable(alternates);
  }

  static void _appendRpcCandidates(
    List<String> alternates, {
    required String primaryRpcUrl,
    Object? candidate,
  }) {
    if (candidate is String) {
      final normalized = _normalizeRpcUrl(candidate);
      if (normalized.isEmpty ||
          normalized == primaryRpcUrl ||
          alternates.contains(normalized)) {
        return;
      }
      alternates.add(normalized);
      return;
    }

    if (candidate is Iterable) {
      for (final nested in candidate) {
        _appendRpcCandidates(
          alternates,
          primaryRpcUrl: primaryRpcUrl,
          candidate: nested,
        );
      }
    }
  }
}
