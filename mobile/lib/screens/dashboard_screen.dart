import 'dart:async';
import 'dart:ui';

import 'package:blockcoop_mezo/core/constants.dart';
import 'package:blockcoop_mezo/models/dashboard_models.dart';
import 'package:blockcoop_mezo/state/dashboard_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

const _scarlet = Color(0xFFD72245);
const _ember = Color(0xFF1B0408);
const _merlot = Color(0xFF610F20);
const _mauveSmoke = Color(0xFF524448);
const _porcelainRose = Color(0xFFC8C2C7);
const _burgundy = Color(0xFF8F172E);
const _dustyRose = Color(0xFFA26C76);
const _blackCherry = Color(0xFF3D0A15);

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _showContent = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(
        context.read<DashboardController>().attachWalletContext(context),
      );
      setState(() {
        _showContent = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<DashboardController>(
      builder: (context, controller, _) {
        return Scaffold(
          body: Stack(
            children: [
              const _AppBackdrop(),
              SafeArea(
                child: RefreshIndicator(
                  onRefresh: controller.refresh,
                  color: _scarlet,
                  backgroundColor: _blackCherry,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
                    children: [
                      _StaggerReveal(
                        delayMs: 0,
                        show: _showContent,
                        child: _HeroSection(controller: controller),
                      ),
                      const SizedBox(height: 18),
                      _StaggerReveal(
                        delayMs: 70,
                        show: _showContent,
                        child: _SavingsHeartCard(member: controller.member),
                      ),
                      const SizedBox(height: 18),
                      _StaggerReveal(
                        delayMs: 120,
                        show: _showContent,
                        child: _SuccessBanner(controller: controller),
                      ),
                      if (controller.successTitle != null)
                        const SizedBox(height: 18),
                      if (controller.errorMessage != null)
                        _StaggerReveal(
                          delayMs: 160,
                          show: _showContent,
                          child: _NoticeBanner(
                            message: controller.errorMessage!,
                          ),
                        ),
                      if (controller.errorMessage != null)
                        const SizedBox(height: 18),
                      _StaggerReveal(
                        delayMs: 210,
                        show: _showContent,
                        child: _WalletContextCard(controller: controller),
                      ),
                      const SizedBox(height: 18),
                      _StaggerReveal(
                        delayMs: 270,
                        show: _showContent,
                        child: _PassportPanel(controller: controller),
                      ),
                      const SizedBox(height: 18),
                      _StaggerReveal(
                        delayMs: 330,
                        show: _showContent,
                        child: _HealthPanel(controller: controller),
                      ),
                      const SizedBox(height: 18),
                      _StaggerReveal(
                        delayMs: 390,
                        show: _showContent,
                        child: _BalancePanel(member: controller.member),
                      ),
                      const SizedBox(height: 18),
                      _StaggerReveal(
                        delayMs: 450,
                        show: _showContent,
                        child: _DepositPanel(controller: controller),
                      ),
                      const SizedBox(height: 18),
                      _StaggerReveal(
                        delayMs: 510,
                        show: _showContent,
                        child: _JoinCoopPanel(controller: controller),
                      ),
                      const SizedBox(height: 18),
                      _StaggerReveal(
                        delayMs: 570,
                        show: _showContent,
                        child: _CreditLimitPanel(controller: controller),
                      ),
                      const SizedBox(height: 18),
                      _StaggerReveal(
                        delayMs: 630,
                        show: _showContent,
                        child: _MintPanel(controller: controller),
                      ),
                      const SizedBox(height: 18),
                      _StaggerReveal(
                        delayMs: 690,
                        show: _showContent,
                        child: _RepayPanel(controller: controller),
                      ),
                    ],
                  ),
                ),
              ),
              _TransactionProgressOverlay(
                progress: controller.activeTransaction,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TransactionProgressOverlay extends StatelessWidget {
  const _TransactionProgressOverlay({required this.progress});

  final TransactionProgress? progress;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: progress == null,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.97, end: 1).animate(curved),
                child: child,
              ),
            );
          },
          child: progress == null
              ? const SizedBox.shrink()
              : _TransactionProgressSheet(
                  key: ValueKey<String>(
                    '${progress!.action.name}-${progress!.stage.name}-${progress!.txHash}',
                  ),
                  progress: progress!,
                ),
        ),
      ),
    );
  }
}

class _TransactionProgressSheet extends StatelessWidget {
  const _TransactionProgressSheet({super.key, required this.progress});

  final TransactionProgress progress;

  @override
  Widget build(BuildContext context) {
    final accent = _transactionAccent(progress);
    final isConfirmed = progress.stage == TransactionProgressStage.confirmed;

    return SizedBox.expand(
      child: DecoratedBox(
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.44)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(
                    begin: isConfirmed ? 0.96 : 0.94,
                    end: 1,
                  ),
                  duration: Duration(milliseconds: isConfirmed ? 520 : 360),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) {
                    return Transform.scale(scale: value, child: child);
                  },
                  child: _GlassPanel(
                    accent: accent,
                    padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _ProgressBadge(progress: progress),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _transactionEyebrow(progress),
                                    style: GoogleFonts.spaceGrotesk(
                                      color: accent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _transactionActionTitle(progress.action),
                                    style: GoogleFonts.spaceGrotesk(
                                      color: Colors.white,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w700,
                                      height: 1.1,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _transactionStageMessage(progress),
                                    style: TextStyle(
                                      color: _porcelainRose.withValues(
                                        alpha: 0.84,
                                      ),
                                      height: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        _TransactionTimeline(progress: progress),
                        if (progress.txHash != null) ...[
                          const SizedBox(height: 18),
                          _KeyValueRow(
                            label: 'Transaction',
                            value: _shortAddress(progress.txHash!, size: 10),
                          ),
                        ],
                        if (progress.stage == TransactionProgressStage.failed &&
                            progress.failureMessage != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: _scarlet.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: _scarlet.withValues(alpha: 0.22),
                              ),
                            ),
                            child: Text(
                              progress.failureMessage!,
                              style: const TextStyle(
                                color: Colors.white,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressBadge extends StatelessWidget {
  const _ProgressBadge({required this.progress});

  final TransactionProgress progress;

  @override
  Widget build(BuildContext context) {
    final accent = _transactionAccent(progress);
    final confirmed = progress.stage == TransactionProgressStage.confirmed;
    final failed = progress.stage == TransactionProgressStage.failed;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.92, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutBack,
      builder: (context, value, child) {
        return Transform.scale(scale: value, child: child);
      },
      child: Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors: [
              accent.withValues(alpha: confirmed ? 0.95 : 0.82),
              confirmed ? _porcelainRose : _blackCherry,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: confirmed ? 0.34 : 0.24),
              blurRadius: confirmed ? 34 : 24,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: Center(
          child: failed
              ? const Icon(Icons.close_rounded, color: Colors.white, size: 30)
              : confirmed
              ? const Icon(Icons.check_rounded, color: _ember, size: 34)
              : const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                ),
        ),
      ),
    );
  }
}

class _TransactionTimeline extends StatelessWidget {
  const _TransactionTimeline({required this.progress});

  final TransactionProgress progress;

  @override
  Widget build(BuildContext context) {
    final accent = _transactionAccent(progress);
    final activeIndex = progress.stage == TransactionProgressStage.failed
        ? (progress.txHash == null ? 0 : 1)
        : _transactionStageIndex(progress.stage);
    final completedIndex = progress.stage == TransactionProgressStage.confirmed
        ? 2
        : progress.stage == TransactionProgressStage.pending
        ? 0
        : progress.stage == TransactionProgressStage.submitted
        ? 0
        : progress.stage == TransactionProgressStage.failed &&
              progress.txHash != null
        ? 0
        : -1;
    const labels = ['Submitted', 'Pending', 'Confirmed'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Progress Timeline',
          style: TextStyle(
            color: _porcelainRose.withValues(alpha: 0.72),
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < labels.length; i++) ...[
              Expanded(
                child: _TimelineStep(
                  label: labels[i],
                  accent: accent,
                  isComplete: i <= completedIndex,
                  isActive: i == activeIndex,
                ),
              ),
              if (i < labels.length - 1)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 13),
                    child: Container(
                      height: 2,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            i < completedIndex
                                ? accent
                                : accent.withValues(alpha: 0.22),
                            (i + 1) <= completedIndex
                                ? accent
                                : accent.withValues(alpha: 0.12),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ],
    );
  }
}

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({
    required this.label,
    required this.accent,
    required this.isComplete,
    required this.isActive,
  });

  final String label;
  final Color accent;
  final bool isComplete;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final fillColor = isComplete
        ? accent
        : isActive
        ? accent.withValues(alpha: 0.24)
        : Colors.transparent;
    final borderColor = isComplete || isActive
        ? accent
        : _porcelainRose.withValues(alpha: 0.2);
    final textColor = isComplete || isActive
        ? Colors.white
        : _porcelainRose.withValues(alpha: 0.52);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: fillColor,
            shape: BoxShape.circle,
            border: Border.all(color: borderColor, width: 1.6),
            boxShadow: isComplete || isActive
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.18),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : const [],
          ),
          child: Center(
            child: isComplete
                ? const Icon(Icons.check_rounded, size: 16, color: _ember)
                : isActive
                ? Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          label,
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

class _StaggerReveal extends StatefulWidget {
  const _StaggerReveal({
    required this.child,
    required this.delayMs,
    required this.show,
  });

  final Widget child;
  final int delayMs;
  final bool show;

  @override
  State<_StaggerReveal> createState() => _StaggerRevealState();
}

class _StaggerRevealState extends State<_StaggerReveal> {
  bool _visible = false;

  Timer? _timer;

  @override
  void didUpdateWidget(covariant _StaggerReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.show && !_visible) {
      _scheduleReveal();
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.show) {
      _scheduleReveal();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _scheduleReveal() {
    _timer?.cancel();
    _timer = Timer(Duration(milliseconds: widget.delayMs), () {
      if (!mounted) {
        return;
      }
      setState(() {
        _visible = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSlide(
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      offset: _visible ? Offset.zero : const Offset(0, 0.08),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeOutCubic,
        opacity: _visible ? 1 : 0,
        child: widget.child,
      ),
    );
  }
}

class _AppBackdrop extends StatelessWidget {
  const _AppBackdrop();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [_ember, _blackCherry],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Container(),
    );
  }
}

class _HeroSection extends StatelessWidget {
  const _HeroSection({required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final member = controller.member;
    final joined = member?.hasJoinedCoop == true;
    final strong = _healthLabel(_utilization(controller.stats)) == 'Strong';

    return _GlassPanel(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 620;
              final intro = _HeroIntro(compact: compact);
              final verification = _MemberVerificationHeader(member: member);

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    intro,
                    const SizedBox(height: 14),
                    verification,
                    const SizedBox(height: 18),
                    Align(
                      alignment: Alignment.centerRight,
                      child: _RefreshPill(
                        isRefreshing: controller.isRefreshing,
                        onTap: controller.refresh,
                      ),
                    ),
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        intro,
                        const SizedBox(height: 14),
                        verification,
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  _RefreshPill(
                    isRefreshing: controller.isRefreshing,
                    onTap: controller.refresh,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _StatusPill(
                label: joined ? 'Coop Joined' : 'Membership Pending',
                tone: joined ? _scarlet : _dustyRose,
              ),
              _StatusPill(
                label: strong ? 'Reserve Outlook Strong' : 'Monitor Exposure',
                tone: strong ? _porcelainRose : _scarlet,
              ),
              _StatusPill(
                label: controller.signerAddress == null
                    ? 'Read Only Mode'
                    : 'Wallet Active',
                tone: controller.signerAddress == null
                    ? _mauveSmoke
                    : _burgundy,
              ),
            ],
          ),
          const SizedBox(height: 22),
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 680;
              final children = [
                _HeroMetric(
                  label: 'Protocol TVL',
                  numericValue: _toDecimalValue(
                    controller.stats?.totalValueLocked ?? BigInt.zero,
                  ),
                  suffix: ' MUSD',
                  fractionDigits: 2,
                ),
                _HeroMetric(
                  label: 'Outstanding Debt',
                  numericValue: _toDecimalValue(
                    controller.stats?.totalMusdDebt ?? BigInt.zero,
                  ),
                  suffix: ' MUSD',
                  fractionDigits: 2,
                ),
                _HeroMetric(
                  label: 'Connected Wallet',
                  valueText: controller.signerAddress == null
                      ? 'Not connected'
                      : _shortAddress(controller.signerAddress!),
                ),
              ];

              if (compact) {
                return Column(
                  children: [
                    for (final child in children) ...[
                      child,
                      const SizedBox(height: 12),
                    ],
                  ],
                );
              }

              return Row(
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    Expanded(child: children[i]),
                    if (i < children.length - 1) const SizedBox(width: 12),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MemberVerificationHeader extends StatelessWidget {
  const _MemberVerificationHeader({required this.member});

  final MemberSnapshot? member;

  @override
  Widget build(BuildContext context) {
    final verified = member?.passportRegistered == true;
    if (verified) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: _porcelainRose.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: _porcelainRose.withValues(alpha: 0.3)),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.verified_rounded, size: 18, color: _porcelainRose),
            SizedBox(width: 8),
            Text(
              'Verified Member',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    return FilledButton.icon(
      onPressed: _openPassportOnboarding,
      icon: const Icon(Icons.open_in_new_rounded, size: 18),
      label: const Text('Complete Onboarding'),
      style: FilledButton.styleFrom(
        backgroundColor: _scarlet,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }
}

class _SavingsHeartCard extends StatelessWidget {
  const _SavingsHeartCard({required this.member});

  final MemberSnapshot? member;

  @override
  Widget build(BuildContext context) {
    final debt = member?.totalDebt ?? BigInt.zero;
    final savedToday = _dailyInterestSavings(debt);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_scarlet, _burgundy],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66D72245),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.favorite_rounded, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              "You've saved ${savedToday.toStringAsFixed(2)} MUSD in interest today compared to local banks.",
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroIntro extends StatelessWidget {
  const _HeroIntro({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _HeroBrandLockup(),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: _porcelainRose.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _porcelainRose.withValues(alpha: 0.1)),
          ),
          child: Text(
            'MEZO TESTNET  •  COOPERATIVE CREDIT DASHBOARD',
            style: GoogleFonts.spaceGrotesk(
              color: _porcelainRose.withValues(alpha: 0.82),
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
              fontSize: 10.5,
            ),
          ),
        ),
        const SizedBox(height: 18),
        _HeroHeadline(
          lines: const ['Bitcoin-backed cooperative credit', 'on Mezo Testnet'],
          fontSize: compact ? 28 : 36,
        ),
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Text(
            'Connect your wallet, switch to Mezo Testnet, deposit collateral, and start borrowing MUSD through a cooperative flow.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: _porcelainRose.withValues(alpha: 0.84),
              height: 1.65,
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroBrandLockup extends StatelessWidget {
  const _HeroBrandLockup();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 78,
          height: 78,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                _porcelainRose.withValues(alpha: 0.16),
                _blackCherry.withValues(alpha: 0.12),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _porcelainRose.withValues(alpha: 0.16)),
          ),
          child: Image.asset(
            'assets/blockcoop_mezo_logo.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'BLOCKCOOP MEZO',
                style: GoogleFonts.spaceGrotesk(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.8,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Decentralized sacco lending on Bitcoin',
                style: TextStyle(
                  color: _porcelainRose.withValues(alpha: 0.9),
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RefreshPill extends StatelessWidget {
  const _RefreshPill({required this.isRefreshing, required this.onTap});

  final bool isRefreshing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isRefreshing ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [_scarlet, _burgundy]),
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
              color: Color(0x55D72245),
              blurRadius: 26,
              offset: Offset(0, 14),
            ),
          ],
        ),
        child: isRefreshing
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.refresh_rounded, color: Colors.white),
      ),
    );
  }
}

class _WalletContextCard extends StatelessWidget {
  const _WalletContextCard({required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final networkValue = !controller.hasConnectedWallet
        ? 'Not connected'
        : controller.walletNeedsNetworkSwitch
        ? 'Switch required'
        : 'Mezo Testnet';

    return _GlassPanel(
      accent: _dustyRose,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionLead(
            eyebrow: 'Wallet',
            title: 'Connect Wallet',
            subtitle: 'Connect and start exploring on Mezo Testnet.',
          ),
          const SizedBox(height: 18),
          if (controller.supportsWalletConnection) ...[
            _MetaPanel(
              label: 'Member Wallet',
              value: controller.signerAddress == null
                  ? 'Not connected'
                  : _shortAddress(controller.signerAddress!),
            ),
            const SizedBox(height: 12),
            _MetaPanel(label: 'Network', value: networkValue),
            const SizedBox(height: 16),
            _GradientActionButton(
              label: controller.walletButtonLabel,
              colors: const [_scarlet, _burgundy],
              onPressed:
                  controller.hasConnectedWallet &&
                      !controller.walletNeedsNetworkSwitch
                  ? null
                  : () => controller.connectWallet(context),
            ),
            if (controller.canDisconnectWallet) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: controller.disconnectWallet,
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Disconnect Wallet'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  foregroundColor: _porcelainRose,
                  side: BorderSide(
                    color: _porcelainRose.withValues(alpha: 0.3),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
            if (controller.nativeWalletSetupRequired) ...[
              const SizedBox(height: 12),
              Text(
                'Add a Reown project ID to enable Android wallet connection.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: _porcelainRose.withValues(alpha: 0.76),
                ),
              ),
            ],
          ] else ...[
            _MetaPanel(
              label: 'Member Wallet',
              value: 'Wallet connection unavailable',
            ),
          ],
        ],
      ),
    );
  }
}

class _HealthPanel extends StatelessWidget {
  const _HealthPanel({required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final stats = controller.stats;
    final tvl = stats?.totalValueLocked ?? BigInt.zero;
    final debt = stats?.totalMusdDebt ?? BigInt.zero;
    final utilization = _utilization(stats);

    return _GlassPanel(
      accent: _scarlet,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionLead(
            eyebrow: 'Protocol',
            title: 'Credit Union Health',
            subtitle:
                'Track total value locked, debt utilization, and reserve posture in real time.',
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  _scarlet.withValues(alpha: 0.18),
                  _blackCherry.withValues(alpha: 0.05),
                ],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      _healthLabel(utilization),
                      style: GoogleFonts.spaceGrotesk(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 22,
                      ),
                    ),
                    const Spacer(),
                    DefaultTextStyle(
                      style: TextStyle(
                        color: _porcelainRose.withValues(alpha: 0.76),
                        fontWeight: FontWeight.w600,
                      ),
                      child: _AnimatedCounterText(
                        value: utilization * 100,
                        suffix: '% utilization',
                        fractionDigits: 1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: utilization,
                    minHeight: 18,
                    backgroundColor: _mauveSmoke.withValues(alpha: 0.4),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      utilization < 0.45
                          ? _porcelainRose
                          : utilization < 0.75
                          ? _dustyRose
                          : _scarlet,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _MetricWrap(
            children: [
              _DataTile(label: 'TVL', value: '${_formatMusd(tvl)} MUSD'),
              _DataTile(label: 'Debt', value: '${_formatMusd(debt)} MUSD'),
              _DataTile(
                label: 'Reserve Status',
                value: utilization < 0.45
                    ? 'Comfortable'
                    : utilization < 0.75
                    ? 'Balanced'
                    : 'Aggressive',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BalancePanel extends StatelessWidget {
  const _BalancePanel({required this.member});

  final MemberSnapshot? member;

  @override
  Widget build(BuildContext context) {
    return _GlassPanel(
      accent: _porcelainRose,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionLead(
            eyebrow: 'Member',
            title: 'Member Position',
            subtitle:
                'View collateral, debt, allowance, and member status for the selected wallet.',
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _porcelainRose.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _porcelainRose.withValues(alpha: 0.08)),
            ),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [_scarlet, _dustyRose],
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: SvgPicture.asset('assets/icons/btc_badge.svg'),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'My Balance',
                        style: GoogleFonts.spaceGrotesk(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 20,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        member == null
                            ? 'Load a wallet to render personal collateral and debt.'
                            : '${_formatBtc(member!.totalCollateral)} BTC collateral securing ${_formatMusd(member!.totalDebt)} MUSD debt.',
                        style: TextStyle(
                          color: _porcelainRose.withValues(alpha: 0.82),
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _MetricWrap(
            children: [
              _DataTile(
                label: 'Native BTC',
                value: member == null
                    ? '--'
                    : _formatBtc(member!.nativeCollateral),
                animatedValue: member == null
                    ? null
                    : _toDecimalValue(member!.nativeCollateral),
                suffix: '',
                fractionDigits: 4,
              ),
              _DataTile(
                label: 'Wrapped BTC',
                value: member == null
                    ? '--'
                    : _formatBtc(member!.wrappedCollateral),
                animatedValue: member == null
                    ? null
                    : _toDecimalValue(member!.wrappedCollateral),
                suffix: '',
                fractionDigits: 4,
              ),
              _DataTile(
                label: 'Debt',
                value: member == null ? '--' : _formatMusd(member!.totalDebt),
                animatedValue: member == null
                    ? null
                    : _toDecimalValue(member!.totalDebt),
                suffix: '',
                fractionDigits: 2,
              ),
              _DataTile(
                label: 'Wallet MUSD',
                value: member == null ? '--' : _formatMusd(member!.musdBalance),
                animatedValue: member == null
                    ? null
                    : _toDecimalValue(member!.musdBalance),
                suffix: '',
                fractionDigits: 2,
              ),
              _DataTile(
                label: 'Available Credit',
                value: member == null
                    ? '--'
                    : _formatMusd(member!.musdAllowanceToVault),
                animatedValue: member == null
                    ? null
                    : _toDecimalValue(member!.musdAllowanceToVault),
                suffix: '',
                fractionDigits: 2,
              ),
              _DataTile(
                label: 'Pending Yield',
                value: member == null
                    ? '--'
                    : _formatMusd(member!.pendingYield),
                animatedValue: member == null
                    ? null
                    : _toDecimalValue(member!.pendingYield),
                suffix: '',
                fractionDigits: 2,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _StatusPill(
                label: member?.passportRegistered == true
                    ? 'Verified Member'
                    : 'Complete Onboarding',
                tone: member?.passportRegistered == true
                    ? _porcelainRose
                    : _scarlet,
              ),
              _StatusPill(
                label: member?.hasJoinedCoop == true
                    ? 'Coop Joined'
                    : 'Join Pending',
                tone: member?.hasJoinedCoop == true ? _dustyRose : _mauveSmoke,
              ),
              _StatusPill(
                label: member?.isActiveMember == true
                    ? 'Active Member'
                    : 'Inactive',
                tone: member?.isActiveMember == true ? _scarlet : _mauveSmoke,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PassportPanel extends StatelessWidget {
  const _PassportPanel({required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    return _ActionPanel(
      eyebrow: 'Bootstrap',
      title: 'Member Verification',
      subtitle:
          'Mark this wallet as verified so it can proceed from onboarding into member actions.',
      accent: _porcelainRose,
      statRows: [
        _ActionStat(
          label: 'Verification',
          value: controller.signerMatchesOwner
              ? 'Wallet access ready'
              : 'Wallet access required',
        ),
        if (controller.lastPassportTransactionHash != null)
          _ActionStat(
            label: 'Verification Tx',
            value: _shortAddress(
              controller.lastPassportTransactionHash!,
              size: 10,
            ),
          ),
      ],
      button: _GradientActionButton(
        label: controller.passportButtonLabel,
        colors: const [_porcelainRose, _dustyRose],
        foreground: _ember,
        onPressed: controller.canSubmitPassportUpdate
            ? controller.updatePassportStatus
            : null,
      ),
    );
  }
}

class _DepositPanel extends StatelessWidget {
  const _DepositPanel({required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final member = controller.member;

    return _ActionPanel(
      eyebrow: 'Collateral',
      title: 'Deposit Native BTC',
      subtitle:
          'Fund the vault with native BTC on Mezo so the member can establish collateral before cooperative borrowing begins.',
      accent: _scarlet,
      body: [
        _SliderHeader(
          value: member == null
              ? 'Load a wallet to stage a deposit.'
              : 'Deposit ${controller.depositPreviewAmount.toStringAsFixed(4)} BTC',
          cap: 'Limit ${controller.maxDepositPreview.toStringAsFixed(2)}',
        ),
        const SizedBox(height: 12),
        _StyledSlider(
          value: controller.depositPreviewAmount
              .clamp(0.0, controller.maxDepositPreview)
              .toDouble(),
          max: controller.maxDepositPreview,
          activeColor: _scarlet,
          thumbColor: _porcelainRose,
          onChanged: controller.setDepositPreview,
        ),
        const SizedBox(height: 14),
        _MetricWrap(
          children: [
            _DataTile(
              label: 'Native BTC',
              value: member == null
                  ? '--'
                  : _formatBtc(member.nativeCollateral),
            ),
            _DataTile(
              label: 'Passport',
              value: member?.passportRegistered == true ? 'Ready' : 'Required',
            ),
          ],
        ),
      ],
      statRows: [
        if (controller.lastDepositTransactionHash != null)
          _ActionStat(
            label: 'Deposit Tx',
            value: _shortAddress(
              controller.lastDepositTransactionHash!,
              size: 10,
            ),
          ),
      ],
      button: _GradientActionButton(
        label: controller.depositButtonLabel,
        colors: const [_scarlet, _burgundy],
        onPressed: controller.canSubmitDepositNative
            ? controller.depositNative
            : null,
      ),
    );
  }
}

class _JoinCoopPanel extends StatelessWidget {
  const _JoinCoopPanel({required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final member = controller.member;

    return _ActionPanel(
      eyebrow: 'Onboarding',
      title: 'Join The Coop',
      subtitle:
          'Activate membership before cooperative borrowing is enabled for this wallet.',
      accent: _scarlet,
      statRows: [
        if (member != null)
          _ActionStat(
            label: 'Joined At',
            value: member.hasJoinedCoop
                ? _formatTimestamp(member.joinedCoopAt)
                : 'Not joined yet',
          ),
        if (controller.lastTransactionHash != null)
          _ActionStat(
            label: 'Last Tx',
            value: _shortAddress(controller.lastTransactionHash!, size: 10),
          ),
      ],
      button: _GradientActionButton(
        label: controller.joinButtonLabel,
        colors: const [_scarlet, _burgundy],
        onPressed: controller.canSubmitJoinCoop ? controller.joinCoop : null,
      ),
    );
  }
}

class _CreditLimitPanel extends StatelessWidget {
  const _CreditLimitPanel({required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final member = controller.member;
    final maxPreview = controller.maxCreditLimitPreview;

    return _ActionPanel(
      eyebrow: 'Operator',
      title: 'My Cooperative Status',
      subtitle: 'Set the member credit profile directly from this panel.',
      accent: _dustyRose,
      body: [
        _SliderHeader(
          value: member == null
              ? 'Load a wallet to set the cooperative limit.'
              : 'Set ${controller.creditLimitPreviewAmount.toStringAsFixed(2)} MUSD',
          cap: 'Limit ${maxPreview.toStringAsFixed(2)}',
        ),
        const SizedBox(height: 12),
        _StyledSlider(
          value: controller.creditLimitPreviewAmount
              .clamp(0.0, maxPreview == 0 ? 1.0 : maxPreview)
              .toDouble(),
          max: maxPreview == 0 ? 1.0 : maxPreview,
          activeColor: _dustyRose,
          thumbColor: _porcelainRose,
          onChanged: controller.setCreditLimitPreview,
        ),
        const SizedBox(height: 14),
        _MetricWrap(
          children: [
            _DataTile(
              label: 'Current Limit',
              value: member == null ? '--' : _formatMusd(member.creditLimit),
            ),
            _DataTile(
              label: 'Access Mode',
              value: controller.signerMatchesGovernor
                  ? 'Governance ready'
                  : controller.governanceMode.toLowerCase() == 'contract'
                  ? 'Governance contract'
                  : 'Governance approval required',
            ),
          ],
        ),
      ],
      statRows: [
        if (controller.lastCreditLimitTransactionHash != null)
          _ActionStat(
            label: 'Limit Tx',
            value: _shortAddress(
              controller.lastCreditLimitTransactionHash!,
              size: 10,
            ),
          ),
      ],
      button: _GradientActionButton(
        label: controller.creditLimitButtonLabel,
        colors: const [_dustyRose, _merlot],
        onPressed: controller.canSubmitCreditLimit
            ? controller.setCreditLimit
            : null,
      ),
    );
  }
}

class _MintPanel extends StatelessWidget {
  const _MintPanel({required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final member = controller.member;
    final maxPreview = controller.maxMintPreview;

    return _ActionPanel(
      eyebrow: 'Credit',
      title: 'Borrow MUSD',
      subtitle: 'Borrow MUSD against your approved cooperative credit limit.',
      accent: _dustyRose,
      body: [
        _SliderHeader(
          value: member == null
              ? 'Load a wallet to preview borrow capacity.'
              : 'Preview ${controller.mintPreviewAmount.toStringAsFixed(2)} MUSD',
          cap: 'Limit ${maxPreview.toStringAsFixed(2)}',
        ),
        const SizedBox(height: 12),
        _StyledSlider(
          value: controller.mintPreviewAmount
              .clamp(0.0, maxPreview == 0 ? 1.0 : maxPreview)
              .toDouble(),
          max: maxPreview == 0 ? 1.0 : maxPreview,
          activeColor: _scarlet,
          thumbColor: _porcelainRose,
          onChanged: maxPreview == 0 ? null : controller.setMintPreview,
        ),
        const SizedBox(height: 14),
        _MetricWrap(
          children: [
            _DataTile(
              label: 'Available Credit',
              value: member == null
                  ? '--'
                  : _formatMusd(member.availableCredit),
            ),
            _DataTile(
              label: 'Approved Limit',
              value: member == null ? '--' : _formatMusd(member.creditLimit),
            ),
          ],
        ),
      ],
      statRows: [
        if (controller.lastBorrowTransactionHash != null)
          _ActionStat(
            label: 'Borrow Tx',
            value: _shortAddress(
              controller.lastBorrowTransactionHash!,
              size: 10,
            ),
          ),
      ],
      button: _GradientActionButton(
        label: controller.borrowButtonLabel,
        colors: const [_dustyRose, _merlot],
        onPressed: controller.canSubmitBorrow ? controller.borrow : null,
      ),
    );
  }
}

class _RepayPanel extends StatelessWidget {
  const _RepayPanel({required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final member = controller.member;
    final maxPreview = controller.maxRepayPreview;

    return _ActionPanel(
      eyebrow: 'Debt Service',
      title: 'Repay MUSD',
      subtitle:
          'Approve MUSD when needed, then repay principal and interest from the same panel.',
      accent: _porcelainRose,
      body: [
        _SliderHeader(
          value: member == null
              ? 'Load your wallet to preview repayment capacity.'
              : 'Repay ${controller.repayPreviewAmount.toStringAsFixed(2)} MUSD',
          cap: 'Limit ${maxPreview.toStringAsFixed(2)}',
        ),
        const SizedBox(height: 12),
        _StyledSlider(
          value: controller.repayPreviewAmount
              .clamp(0.0, maxPreview == 0 ? 1.0 : maxPreview)
              .toDouble(),
          max: maxPreview == 0 ? 1.0 : maxPreview,
          activeColor: _porcelainRose,
          thumbColor: _scarlet,
          onChanged: maxPreview == 0 ? null : controller.setRepayPreview,
        ),
        const SizedBox(height: 14),
        _MetricWrap(
          children: [
            _DataTile(
              label: 'Wallet MUSD',
              value: member == null ? '--' : _formatMusd(member.musdBalance),
            ),
            _DataTile(
              label: 'Allowance',
              value: member == null
                  ? '--'
                  : _formatMusd(member.musdAllowanceToVault),
            ),
            _DataTile(
              label: 'Total Debt',
              value: member == null ? '--' : _formatMusd(member.totalDebt),
            ),
          ],
        ),
      ],
      statRows: [
        if (controller.lastApprovalTransactionHash != null)
          _ActionStat(
            label: 'Approve Tx',
            value: _shortAddress(
              controller.lastApprovalTransactionHash!,
              size: 10,
            ),
          ),
        if (controller.lastRepayTransactionHash != null)
          _ActionStat(
            label: 'Repay Tx',
            value: _shortAddress(
              controller.lastRepayTransactionHash!,
              size: 10,
            ),
          ),
      ],
      button: _GradientActionButton(
        label: controller.repayButtonLabel,
        colors: const [_porcelainRose, _dustyRose],
        foreground: _ember,
        onPressed: controller.canSubmitRepayAction
            ? controller.submitRepayAction
            : null,
      ),
    );
  }
}

class _ActionPanel extends StatelessWidget {
  const _ActionPanel({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.button,
    this.body = const [],
    this.statRows = const [],
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final Color accent;
  final Widget button;
  final List<Widget> body;
  final List<_ActionStat> statRows;

  @override
  Widget build(BuildContext context) {
    return _GlassPanel(
      accent: accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLead(eyebrow: eyebrow, title: title, subtitle: subtitle),
          if (body.isNotEmpty) const SizedBox(height: 18),
          ...body,
          if (statRows.isNotEmpty) const SizedBox(height: 16),
          for (var i = 0; i < statRows.length; i++) ...[
            _KeyValueRow(label: statRows[i].label, value: statRows[i].value),
            if (i < statRows.length - 1) const SizedBox(height: 10),
          ],
          const SizedBox(height: 18),
          button,
        ],
      ),
    );
  }
}

class _ActionStat {
  const _ActionStat({required this.label, required this.value});

  final String label;
  final String value;
}

class _SuccessBanner extends StatelessWidget {
  const _SuccessBanner({required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.successTitle == null || controller.successMessage == null) {
      return const SizedBox.shrink();
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 550),
      transitionBuilder: (child, animation) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.97, end: 1).animate(curved),
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, -0.05),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          ),
        );
      },
      child: _GlassPanel(
        key: ValueKey<String?>(
          '${controller.successTitle}-${controller.successTransactionHash}',
        ),
        accent: _porcelainRose,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 4,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_porcelainRose, _dustyRose, _scarlet],
                ),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SuccessSignal(),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        controller.successTitle!,
                        style: GoogleFonts.spaceGrotesk(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        controller.successMessage!,
                        style: TextStyle(
                          color: _porcelainRose.withValues(alpha: 0.86),
                          height: 1.45,
                        ),
                      ),
                      if (controller.successTransactionHash != null) ...[
                        const SizedBox(height: 12),
                        _KeyValueRow(
                          label: 'Transaction',
                          value: _shortAddress(
                            controller.successTransactionHash!,
                            size: 10,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                IconButton(
                  onPressed: controller.dismissSuccessState,
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SuccessSignal extends StatelessWidget {
  const _SuccessSignal();

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.9, end: 1),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutBack,
      builder: (context, value, child) {
        return Transform.scale(scale: value, child: child);
      },
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [_porcelainRose, _dustyRose],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
              color: Color(0x44C8C2C7),
              blurRadius: 24,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: const Icon(Icons.check_rounded, color: _ember, size: 30),
      ),
    );
  }
}

class _GradientActionButton extends StatelessWidget {
  const _GradientActionButton({
    required this.label,
    required this.colors,
    required this.onPressed,
    this.foreground = Colors.white,
  });

  final String label;
  final List<Color> colors;
  final VoidCallback? onPressed;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: disabled
              ? [
                  _mauveSmoke.withValues(alpha: 0.55),
                  _mauveSmoke.withValues(alpha: 0.42),
                ]
              : colors,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: disabled
            ? const []
            : [
                BoxShadow(
                  color: colors.first.withValues(alpha: 0.32),
                  blurRadius: 26,
                  offset: const Offset(0, 14),
                ),
              ],
      ),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            foregroundColor: foreground,
            padding: const EdgeInsets.symmetric(vertical: 17),
          ),
          child: Text(
            label,
            style: GoogleFonts.spaceGrotesk(
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ),
      ),
    );
  }
}

class _SliderHeader extends StatelessWidget {
  const _SliderHeader({required this.value, required this.cap});

  final String value;
  final String cap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          cap,
          style: TextStyle(
            color: _porcelainRose.withValues(alpha: 0.74),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _StyledSlider extends StatelessWidget {
  const _StyledSlider({
    required this.value,
    required this.max,
    required this.activeColor,
    required this.thumbColor,
    required this.onChanged,
  });

  final double value;
  final double max;
  final Color activeColor;
  final Color thumbColor;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) {
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        activeTrackColor: activeColor,
        inactiveTrackColor: _mauveSmoke.withValues(alpha: 0.4),
        thumbColor: thumbColor,
        overlayColor: activeColor.withValues(alpha: 0.18),
        trackHeight: 10,
      ),
      child: Slider(value: value, onChanged: onChanged, min: 0, max: max),
    );
  }
}

class _MetricWrap extends StatelessWidget {
  const _MetricWrap({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 680;
        if (compact) {
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final child in children)
                SizedBox(width: (constraints.maxWidth - 12) / 2, child: child),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              Expanded(child: children[i]),
              if (i < children.length - 1) const SizedBox(width: 12),
            ],
          ],
        );
      },
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({
    required this.label,
    this.numericValue,
    this.valueText,
    this.suffix = '',
    this.fractionDigits = 2,
  });

  final String label;
  final double? numericValue;
  final String? valueText;
  final String suffix;
  final int fractionDigits;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _porcelainRose.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _porcelainRose.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: _porcelainRose.withValues(alpha: 0.68),
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          DefaultTextStyle(
            style: GoogleFonts.spaceGrotesk(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 20,
            ),
            child: numericValue != null
                ? _AnimatedCounterText(
                    value: numericValue!,
                    suffix: suffix,
                    fractionDigits: fractionDigits,
                  )
                : Text(valueText ?? '--'),
          ),
        ],
      ),
    );
  }
}

class _HeroHeadline extends StatelessWidget {
  const _HeroHeadline({required this.lines, required this.fontSize});

  final List<String> lines;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final style = GoogleFonts.fraunces(
      color: Colors.white,
      fontSize: fontSize,
      height: 1.04,
      letterSpacing: 0,
      fontWeight: FontWeight.w600,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < lines.length; i++) ...[
          Text(lines[i], style: style),
          if (i < lines.length - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _SectionLead extends StatelessWidget {
  const _SectionLead({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
  });

  final String eyebrow;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow.toUpperCase(),
          style: GoogleFonts.spaceGrotesk(
            color: _dustyRose,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.6,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          title,
          style: GoogleFonts.spaceGrotesk(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w700,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: TextStyle(
            color: _porcelainRose.withValues(alpha: 0.78),
            height: 1.5,
          ),
        ),
      ],
    );
  }
}

class _GlassPanel extends StatelessWidget {
  const _GlassPanel({
    super.key,
    required this.child,
    this.accent = _scarlet,
    this.padding = const EdgeInsets.all(22),
  });

  final Widget child;
  final Color accent;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                _blackCherry.withValues(alpha: 0.9),
                _merlot.withValues(alpha: 0.58),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: accent.withValues(alpha: 0.18)),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.12),
                blurRadius: 34,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _DataTile extends StatelessWidget {
  const _DataTile({
    required this.label,
    required this.value,
    this.animatedValue,
    this.suffix = '',
    this.fractionDigits = 2,
  });

  final String label;
  final String value;
  final double? animatedValue;
  final String suffix;
  final int fractionDigits;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _porcelainRose.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _porcelainRose.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: _dustyRose.withValues(alpha: 0.94),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          DefaultTextStyle(
            style: GoogleFonts.spaceGrotesk(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
            child: animatedValue != null
                ? _AnimatedCounterText(
                    value: animatedValue!,
                    suffix: suffix,
                    fractionDigits: fractionDigits,
                  )
                : Text(value),
          ),
        ],
      ),
    );
  }
}

class _AnimatedCounterText extends StatelessWidget {
  const _AnimatedCounterText({
    required this.value,
    this.suffix = '',
    this.fractionDigits = 2,
  });

  final double value;
  final String suffix;
  final int fractionDigits;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value),
      duration: const Duration(milliseconds: 950),
      curve: Curves.easeOutCubic,
      builder: (context, animatedValue, _) {
        return Text(
          '${animatedValue.toStringAsFixed(fractionDigits)}$suffix',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}

class _MetaPanel extends StatelessWidget {
  const _MetaPanel({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _porcelainRose.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _porcelainRose.withValues(alpha: 0.08)),
      ),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: '$label  ',
              style: TextStyle(
                color: _dustyRose.withValues(alpha: 0.92),
                fontWeight: FontWeight.w700,
              ),
            ),
            TextSpan(
              text: value,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.tone});

  final String label;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tone.withValues(alpha: 0.26)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: tone == _porcelainRose ? Colors.white : tone,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _KeyValueRow extends StatelessWidget {
  const _KeyValueRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            color: _porcelainRose.withValues(alpha: 0.66),
            fontWeight: FontWeight.w600,
          ),
        ),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return _GlassPanel(
      accent: _scarlet,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [_scarlet, _burgundy]),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.priority_high_rounded, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Colors.white, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

Color _transactionAccent(TransactionProgress progress) {
  switch (progress.stage) {
    case TransactionProgressStage.confirmed:
      return _porcelainRose;
    case TransactionProgressStage.failed:
      return _scarlet;
    case TransactionProgressStage.pending:
      return _dustyRose;
    case TransactionProgressStage.submitted:
      return _scarlet;
    case TransactionProgressStage.submitting:
      return _dustyRose;
  }
}

String _transactionActionTitle(TransactionAction action) {
  switch (action) {
    case TransactionAction.configurePassport:
      return 'Complete Onboarding';
    case TransactionAction.depositNative:
      return 'Deposit Native BTC';
    case TransactionAction.joinCoop:
      return 'Join The Coop';
    case TransactionAction.setCreditLimit:
      return 'My Cooperative Status';
    case TransactionAction.borrow:
      return 'Borrow MUSD';
    case TransactionAction.approveMusd:
      return 'Approve MUSD';
    case TransactionAction.repay:
      return 'Repay MUSD';
  }
}

String _transactionEyebrow(TransactionProgress progress) {
  switch (progress.stage) {
    case TransactionProgressStage.submitting:
      return 'PREPARING SIGNATURE';
    case TransactionProgressStage.submitted:
      return 'SUBMITTED TO MEZO';
    case TransactionProgressStage.pending:
      return 'AWAITING CONFIRMATION';
    case TransactionProgressStage.confirmed:
      return 'CONFIRMED ON-CHAIN';
    case TransactionProgressStage.failed:
      return 'ACTION NEEDS REVIEW';
  }
}

String _transactionStageMessage(TransactionProgress progress) {
  switch (progress.stage) {
    case TransactionProgressStage.submitting:
      return 'Preparing the wallet request and handing off the action for signature.';
    case TransactionProgressStage.submitted:
      return 'The network has accepted your request and assigned a transaction hash.';
    case TransactionProgressStage.pending:
      return 'The transaction is now waiting for block confirmation before balances refresh.';
    case TransactionProgressStage.confirmed:
      return 'Transaction confirmed. Refreshing wallet and protocol data now.';
    case TransactionProgressStage.failed:
      return progress.failureMessage ??
          'The action did not complete cleanly. Review the message below, then try again.';
  }
}

int _transactionStageIndex(TransactionProgressStage stage) {
  switch (stage) {
    case TransactionProgressStage.submitting:
    case TransactionProgressStage.submitted:
      return 0;
    case TransactionProgressStage.pending:
    case TransactionProgressStage.failed:
      return 1;
    case TransactionProgressStage.confirmed:
      return 2;
  }
}

double _utilization(CoopStats? stats) {
  final tvl = stats?.totalValueLocked ?? BigInt.zero;
  final debt = stats?.totalMusdDebt ?? BigInt.zero;
  if (tvl == BigInt.zero) {
    return 0;
  }
  return (debt.toDouble() / tvl.toDouble()).clamp(0.0, 1.0);
}

String _healthLabel(double utilization) {
  if (utilization < 0.45) {
    return 'Strong';
  }
  if (utilization < 0.75) {
    return 'Watch';
  }
  return 'High';
}

String _formatMusd(BigInt value) {
  return _formatDecimal(value, decimals: 18, fractionDigits: 2);
}

String _formatBtc(BigInt value) {
  return _formatDecimal(value, decimals: 18, fractionDigits: 4);
}

String _formatDecimal(
  BigInt rawValue, {
  required int decimals,
  required int fractionDigits,
}) {
  final scale = BigInt.from(10).pow(decimals);
  final whole = rawValue ~/ scale;
  final fraction = (rawValue % scale).toString().padLeft(decimals, '0');
  final trimmedFraction = fraction.substring(0, fractionDigits);
  return '${whole.toString()}.$trimmedFraction';
}

String _formatTimestamp(BigInt timestamp) {
  final date = DateTime.fromMillisecondsSinceEpoch(
    timestamp.toInt() * 1000,
    isUtc: true,
  ).toLocal();
  return '${date.year}-${_twoDigits(date.month)}-${_twoDigits(date.day)} '
      '${_twoDigits(date.hour)}:${_twoDigits(date.minute)}';
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');

String _shortAddress(String value, {int size = 6}) {
  if (value.length <= size * 2) {
    return value;
  }
  return '${value.substring(0, size)}...${value.substring(value.length - size)}';
}

double _toDecimalValue(BigInt rawValue, {int decimals = 18}) {
  return rawValue.toDouble() / BigInt.from(10).pow(decimals).toDouble();
}

double _dailyInterestSavings(BigInt activeDebtWei) {
  if (activeDebtWei <= BigInt.zero) {
    return 0;
  }

  final activeDebt = activeDebtWei.toDouble() / 1e18;
  final localBankDaily = activeDebt * 0.18 / 365;
  final coopDaily = activeDebt * 0.01 / 365;
  return localBankDaily - coopDaily;
}

Future<void> _openPassportOnboarding() async {
  await launchUrl(
    Uri.parse(CoreConstants.mezoPassportOnboardingUrl),
    mode: LaunchMode.externalApplication,
  );
}
