import 'dart:async';

import 'package:blockcoop_mezo/core/constants.dart';
import 'package:blockcoop_mezo/core/goldsky_service.dart';
import 'package:blockcoop_mezo/core/web3_service.dart';
import 'package:blockcoop_mezo/models/dashboard_models.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const _adminBg = Color(0xFF090B11);
const _adminPanel = Color(0xFF121721);
const _adminPanelMuted = Color(0xFF1A2130);
const _adminAccent = Color(0xFF2F7BFF);
const _adminGood = Color(0xFF29B37E);
const _adminWarn = Color(0xFFFFB649);
const _adminAlert = Color(0xFFFF5C5C);

class AdminPortal extends StatelessWidget {
  const AdminPortal({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BlockCoop Mezo Admin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _adminBg,
        textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
        colorScheme: const ColorScheme.dark(
          primary: _adminAccent,
          surface: _adminPanel,
        ),
      ),
      home: const _AdminPortalScreen(),
    );
  }
}

class _AdminPortalScreen extends StatefulWidget {
  const _AdminPortalScreen();

  @override
  State<_AdminPortalScreen> createState() => _AdminPortalScreenState();
}

class _AdminPortalScreenState extends State<_AdminPortalScreen> {
  final Web3Service _web3 = Web3Service();
  final GoldskyService _goldsky = GoldskyService();
  Timer? _poller;

  CoopStats? _stats;
  List<GoldskyMemberRow> _members = const [];
  String? _error;
  DateTime? _lastUpdatedAt;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
    _poller = Timer.periodic(const Duration(seconds: 20), (_) {
      _refresh();
    });
  }

  @override
  void dispose() {
    _poller?.cancel();
    _web3.dispose();
    _goldsky.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final stats = await _web3.getCoopStats();
      List<GoldskyMemberRow> members = const [];

      if (_goldsky.isConfigured) {
        final snapshot = await _goldsky.fetchSnapshot();
        members = snapshot.members;
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _stats = stats;
        _members = members;
        _lastUpdatedAt = DateTime.now();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tcr = _tcrPercent(_stats);
    final recoveryMode = tcr < 150;

    return Scaffold(
      body: Row(
        children: [
          _AdminSidebar(onRefresh: _refresh, refreshing: _loading),
          Expanded(
            child: Column(
              children: [
                if (recoveryMode)
                  Container(
                    width: double.infinity,
                    color: _adminAlert.withValues(alpha: 0.18),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    child: const Text(
                      'Recovery Mode: New Borrows Restricted',
                      style: TextStyle(
                        color: _adminAlert,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _TopHeader(
                          lastUpdatedAt: _lastUpdatedAt,
                          chainId: CoreConstants.mezoChainId,
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: [
                            _TcrGaugeCard(tcrPercent: tcr),
                            _SnapshotCard(
                              title: 'Risk Management',
                              body:
                                  'Monitor collateral coverage, enforce recovery mode thresholds, and keep member-level risk controls responsive.',
                              valueLabel: 'Liquidity Posture',
                              value: _liquidityLabel(tcr),
                            ),
                            _SnapshotCard(
                              title: 'Governance Oversight',
                              body:
                                  'Administrative actions are staged in the Action Center to support policy updates and emergency response.',
                              valueLabel: 'Connected Members',
                              value: _members.length.toString(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        _MembersTableCard(
                          rows: _members,
                          loading: _loading,
                          goldskyConfigured: _goldsky.isConfigured,
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          Text(
                            _error!,
                            style: const TextStyle(
                              color: _adminAlert,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminSidebar extends StatelessWidget {
  const _AdminSidebar({required this.onRefresh, required this.refreshing});

  final VoidCallback onRefresh;
  final bool refreshing;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 300,
      decoration: const BoxDecoration(
        color: Color(0xFF080C14),
        border: Border(right: BorderSide(color: Color(0xFF1E2636), width: 1)),
      ),
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'BlockCoop Mezo',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Operations Terminal',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.68)),
          ),
          const SizedBox(height: 26),
          const _SidebarSection(
            title: 'Risk Management',
            items: [
              'Protocol Vitality',
              'Recovery Mode',
              'Collateral Coverage',
            ],
          ),
          const SizedBox(height: 20),
          const _SidebarSection(
            title: 'Liquidity Posture',
            items: [
              'Update Global Interest Rate',
              'Emergency Liquidity Injection',
            ],
          ),
          const SizedBox(height: 20),
          const _SidebarSection(
            title: 'Governance Oversight',
            items: ['Set Member Credit Limit', 'Member Operations Table'],
          ),
          const Spacer(),
          FilledButton.icon(
            onPressed: refreshing ? null : onRefresh,
            icon: refreshing
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Refresh Telemetry'),
          ),
        ],
      ),
    );
  }
}

class _SidebarSection extends StatelessWidget {
  const _SidebarSection({required this.title, required this.items});

  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white70,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 10),
        for (final item in items) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: _adminPanelMuted,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF2A3447)),
            ),
            child: Text(item, style: const TextStyle(fontSize: 13)),
          ),
        ],
      ],
    );
  }
}

class _TopHeader extends StatelessWidget {
  const _TopHeader({required this.lastUpdatedAt, required this.chainId});

  final DateTime? lastUpdatedAt;
  final int chainId;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Risk Management Dashboard',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
              ),
              SizedBox(height: 6),
              Text('Institutional controls for protocol health and liquidity.'),
            ],
          ),
        ),
        Text(
          lastUpdatedAt == null
              ? 'Sync pending  •  Chain $chainId'
              : 'Updated ${_clock(lastUpdatedAt!)}  •  Chain $chainId',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
        ),
      ],
    );
  }
}

class _TcrGaugeCard extends StatelessWidget {
  const _TcrGaugeCard({required this.tcrPercent});

  final double tcrPercent;

  @override
  Widget build(BuildContext context) {
    final tone = tcrPercent < 150
        ? _adminAlert
        : tcrPercent < 190
        ? _adminWarn
        : _adminGood;
    final progress = (tcrPercent / 300).clamp(0.0, 1.0);

    return Container(
      width: 350,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _adminPanel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF283247)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Protocol Vitality',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          Center(
            child: SizedBox(
              width: 190,
              height: 190,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 12,
                    color: tone,
                    backgroundColor: const Color(0xFF283247),
                  ),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${tcrPercent.toStringAsFixed(1)}%',
                          style: const TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text('Total Collateral Ratio'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            tcrPercent < 150
                ? 'Recovery threshold breached.'
                : 'Collateralization remains above recovery threshold.',
            style: TextStyle(color: tone, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _SnapshotCard extends StatelessWidget {
  const _SnapshotCard({
    required this.title,
    required this.body,
    required this.valueLabel,
    required this.value,
  });

  final String title;
  final String body;
  final String valueLabel;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 350,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _adminPanel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF283247)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          Text(valueLabel, style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _MembersTableCard extends StatelessWidget {
  const _MembersTableCard({
    required this.rows,
    required this.loading,
    required this.goldskyConfigured,
  });

  final List<GoldskyMemberRow> rows;
  final bool loading;
  final bool goldskyConfigured;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _adminPanel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF283247)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Member Operations Table',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Address, Collateral (BTC), Debt (MUSD), ICR %, and current credit limit.',
          ),
          const SizedBox(height: 14),
          if (loading)
            const LinearProgressIndicator(minHeight: 2)
          else if (!goldskyConfigured)
            const Text(
              'Goldsky endpoint missing. Add GOLDSKY_GRAPHQL_URL or runtime goldskyGraphqlUrl.',
              style: TextStyle(color: _adminWarn),
            )
          else if (rows.isEmpty)
            const Text('No indexed members yet.')
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(_adminPanelMuted),
                dataRowMinHeight: 40,
                dataRowMaxHeight: 48,
                columns: const [
                  DataColumn(label: Text('Address')),
                  DataColumn(label: Text('Collateral (BTC)')),
                  DataColumn(label: Text('Debt (MUSD)')),
                  DataColumn(label: Text('ICR %')),
                  DataColumn(label: Text('Current Limit')),
                ],
                rows: rows
                    .map(
                      (row) => DataRow(
                        cells: [
                          DataCell(Text(_shortAddress(row.address))),
                          DataCell(Text(row.collateralBtc.toStringAsFixed(4))),
                          DataCell(Text(row.debtMusd.toStringAsFixed(2))),
                          DataCell(
                            Text(
                              row.icrPercent.isFinite
                                  ? row.icrPercent.toStringAsFixed(1)
                                  : 'INF',
                            ),
                          ),
                          DataCell(
                            Text(row.creditLimitMusd.toStringAsFixed(2)),
                          ),
                        ],
                      ),
                    )
                    .toList(growable: false),
              ),
            ),
        ],
      ),
    );
  }
}

double _tcrPercent(CoopStats? stats) {
  if (stats == null) {
    return 0;
  }
  final tvl = stats.totalValueLocked.toDouble() / 1e18;
  final debt = stats.totalMusdDebt.toDouble() / 1e18;
  if (debt <= 0) {
    return tvl > 0 ? 999 : 0;
  }
  return (tvl / debt) * 100;
}

String _liquidityLabel(double tcr) {
  if (tcr < 150) {
    return 'Recovery Mode';
  }
  if (tcr < 200) {
    return 'Constrained';
  }
  return 'Healthy';
}

String _shortAddress(String value) {
  if (value.length < 12) {
    return value;
  }
  return '${value.substring(0, 6)}...${value.substring(value.length - 4)}';
}

String _clock(DateTime value) {
  final hh = value.hour.toString().padLeft(2, '0');
  final mm = value.minute.toString().padLeft(2, '0');
  final ss = value.second.toString().padLeft(2, '0');
  return '$hh:$mm:$ss';
}
