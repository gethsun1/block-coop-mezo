import 'dart:convert';

import 'package:blockcoop_mezo/core/app_config.dart';
import 'package:blockcoop_mezo/core/constants.dart';
import 'package:http/http.dart' as http;

class GoldskySnapshot {
  const GoldskySnapshot({
    required this.totalValueLocked,
    required this.totalPrincipalBorrowed,
    required this.members,
  });

  final BigInt totalValueLocked;
  final BigInt totalPrincipalBorrowed;
  final List<GoldskyMemberRow> members;
}

class GoldskyMemberRow {
  const GoldskyMemberRow({
    required this.address,
    required this.collateralBtcWei,
    required this.principalDebtWei,
    required this.accruedInterestWei,
    required this.creditLimitWei,
  });

  final String address;
  final BigInt collateralBtcWei;
  final BigInt principalDebtWei;
  final BigInt accruedInterestWei;
  final BigInt creditLimitWei;

  BigInt get totalDebtWei => principalDebtWei + accruedInterestWei;

  double get collateralBtc => collateralBtcWei.toDouble() / 1e18;
  double get debtMusd => totalDebtWei.toDouble() / 1e18;
  double get creditLimitMusd => creditLimitWei.toDouble() / 1e18;

  double get icrPercent {
    final debt = debtMusd;
    if (debt <= 0) {
      return double.infinity;
    }
    final collateralUsd = collateralBtc * CoreConstants.referenceBtcPriceUsd;
    return (collateralUsd / debt) * 100;
  }
}

class GoldskyService {
  GoldskyService({http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client();

  final http.Client _httpClient;

  bool get isConfigured => AppConfig.instance.goldskyGraphqlUrl.isNotEmpty;
  String get endpoint => AppConfig.instance.goldskyGraphqlUrl;

  Future<GoldskySnapshot> fetchSnapshot({int memberLimit = 200}) async {
    if (!isConfigured) {
      throw Exception(
        'Goldsky GraphQL endpoint is not configured. Set GOLDSKY_GRAPHQL_URL.',
      );
    }

    const query = r'''
      query AdminSnapshot($limit: Int!) {
        protocolMetrics(first: 1, orderBy: updatedAt, orderDirection: desc) {
          totalValueLocked
          totalPrincipalBorrowed
        }
        members(first: $limit, orderBy: updatedAt, orderDirection: desc) {
          id
          normalizedCollateral
          principalDebt
          accruedInterest
          creditLimit
        }
      }
    ''';

    final response = await _httpClient.post(
      Uri.parse(endpoint),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode({
        'query': query,
        'variables': {'limit': memberLimit},
      }),
    );

    if (response.statusCode >= 400) {
      throw Exception(
        'Goldsky query failed with status ${response.statusCode}.',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Goldsky returned an invalid payload.');
    }

    final errors = decoded['errors'];
    if (errors is List && errors.isNotEmpty) {
      throw Exception('Goldsky returned query errors.');
    }

    final data = decoded['data'];
    if (data is! Map<String, dynamic>) {
      throw Exception('Goldsky returned no data.');
    }

    final metrics = (data['protocolMetrics'] as List<dynamic>? ?? const [])
        .cast<Map<dynamic, dynamic>>();
    final members = (data['members'] as List<dynamic>? ?? const [])
        .cast<Map<dynamic, dynamic>>();

    final latestMetric = metrics.isEmpty ? const {} : metrics.first;

    return GoldskySnapshot(
      totalValueLocked: _asBigInt(latestMetric['totalValueLocked']),
      totalPrincipalBorrowed: _asBigInt(latestMetric['totalPrincipalBorrowed']),
      members: members
          .map(
            (row) => GoldskyMemberRow(
              address: (row['id'] ?? '').toString(),
              collateralBtcWei: _asBigInt(row['normalizedCollateral']),
              principalDebtWei: _asBigInt(row['principalDebt']),
              accruedInterestWei: _asBigInt(row['accruedInterest']),
              creditLimitWei: _asBigInt(row['creditLimit']),
            ),
          )
          .toList(growable: false),
    );
  }

  BigInt _asBigInt(Object? value) {
    if (value is int) {
      return BigInt.from(value);
    }
    if (value is String && value.trim().isNotEmpty) {
      return BigInt.tryParse(value.trim()) ?? BigInt.zero;
    }
    return BigInt.zero;
  }

  void dispose() {
    _httpClient.close();
  }
}
