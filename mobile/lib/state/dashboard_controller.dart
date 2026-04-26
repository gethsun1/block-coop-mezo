import 'package:blockcoop_mezo/models/dashboard_models.dart';
import 'package:blockcoop_mezo/core/web3_service.dart';
import 'package:flutter/material.dart';

class DashboardController extends ChangeNotifier {
  DashboardController({required Web3Service web3Service})
    : _web3Service = web3Service {
    _bootstrap();
  }

  final Web3Service _web3Service;
  late final TextEditingController memberAddressController =
      TextEditingController();
  late final TextEditingController signerPrivateKeyController =
      TextEditingController();

  CoopStats? stats;
  MemberSnapshot? member;
  String? signerAddress;
  String? lastTransactionHash;
  String? lastDepositTransactionHash;
  String? lastPassportTransactionHash;
  String? lastCreditLimitTransactionHash;
  String? lastBorrowTransactionHash;
  String? lastApprovalTransactionHash;
  String? lastRepayTransactionHash;
  String? successTitle;
  String? successMessage;
  String? successTransactionHash;
  String? errorMessage;
  TransactionProgress? activeTransaction;
  bool? walletOnExpectedNetwork;
  bool isBootstrapping = true;
  bool isRefreshing = false;
  bool isConnectingWallet = false;
  bool isConfiguringSigner = false;
  bool isUpdatingPassport = false;
  bool isDepositingNative = false;
  bool isJoiningCoop = false;
  bool isSettingCreditLimit = false;
  bool isBorrowing = false;
  bool isApprovingMusd = false;
  bool isRepaying = false;
  bool isAttachingWalletContext = false;
  double depositPreviewAmount = 0.05;
  double mintPreviewAmount = 0;
  double creditLimitPreviewAmount = 25000;
  double repayPreviewAmount = 0;

  bool get hasVaultAddress => _web3Service.hasVaultAddress;
  bool get supportsWalletConnection => _web3Service.supportsWalletConnection;
  bool get walletConnectionReady => _web3Service.walletConnectionReady;
  bool get nativeWalletSetupRequired => _web3Service.nativeWalletSetupRequired;
  bool get hasConnectedWallet => _web3Service.hasConnectedWallet;
  bool get isWalletOnMezoTestnet => walletOnExpectedNetwork == true;
  bool get walletNeedsNetworkSwitch =>
      hasConnectedWallet && walletOnExpectedNetwork == false;
  bool get canDisconnectWallet => hasConnectedWallet && !isConnectingWallet;
  String get rpcUrl => _web3Service.rpcUrl;
  String get vaultAddress => _web3Service.configuredVaultAddress;
  String get ownerAddress => _web3Service.configuredOwnerAddress;
  String get governorAddress => _web3Service.configuredGovernorAddress;
  String get governanceMode => _web3Service.governanceMode;
  bool get hasDashboardAddress =>
      memberAddressController.text.trim().isNotEmpty;
  bool get signerMatchesOwner =>
      signerAddress != null &&
      ownerAddress.isNotEmpty &&
      signerAddress!.toLowerCase() == ownerAddress.toLowerCase();
  bool get signerMatchesGovernor =>
      signerAddress != null &&
      governorAddress.isNotEmpty &&
      signerAddress!.toLowerCase() == governorAddress.toLowerCase();

  double get maxDepositPreview => 2;

  double get maxMintPreview {
    if (member == null) {
      return 0;
    }

    return _musdToDouble(member!.availableCredit);
  }

  double get maxCreditLimitPreview {
    if (member == null) {
      return 100000;
    }

    final debtHeadroom = _musdToDouble(member!.totalDebt) + 100000;
    return debtHeadroom < 100000 ? 100000 : debtHeadroom;
  }

  double get maxRepayPreview {
    if (member == null) {
      return 0;
    }

    return _musdToDouble(_minBigInt(member!.totalDebt, member!.musdBalance));
  }

  String get walletButtonLabel {
    if (isConnectingWallet) {
      return 'Connecting Wallet';
    }
    if (nativeWalletSetupRequired) {
      return 'Add Reown Project ID';
    }
    if (!hasConnectedWallet) {
      return 'Connect Wallet';
    }
    if (walletOnExpectedNetwork == false) {
      return 'Switch to Mezo Testnet';
    }
    if (hasConnectedWallet) {
      return 'Connected';
    }
    return 'Connect Wallet';
  }

  String get signerButtonLabel {
    if (isConfiguringSigner) {
      return 'Connecting Wallet Access';
    }
    if (signerAddress != null) {
      return 'Refresh Access';
    }
    return 'Enable Access';
  }

  String get passportButtonLabel {
    if (isUpdatingPassport) {
      return 'Submitting Verification';
    }
    if (member == null) {
      return 'Load Wallet';
    }
    if (governanceMode.toLowerCase() == 'contract' && !signerMatchesOwner) {
      return 'Verification Required';
    }
    if (signerAddress == null) {
      return 'Verification Required';
    }
    if (member!.passportRegistered) {
      return 'Verified Member';
    }
    return 'Complete Onboarding';
  }

  bool get canSubmitPassportUpdate {
    if (member == null || isUpdatingPassport) {
      return false;
    }

    if (signerAddress == null) {
      return false;
    }

    if (ownerAddress.isNotEmpty && !signerMatchesOwner) {
      return false;
    }

    return !member!.passportRegistered;
  }

  String get depositButtonLabel {
    if (isDepositingNative) {
      return 'Depositing BTC';
    }
    if (member == null) {
      return 'Load Wallet';
    }
    if (!member!.passportRegistered) {
      return 'Complete Onboarding';
    }
    if (!_web3Service.canSignFor(member!.address, signer: signerAddress)) {
      return 'Wallet Match Required';
    }
    if (_selectedDepositAmountWei <= BigInt.zero) {
      return 'Set Deposit Amount';
    }
    return 'Deposit Native BTC';
  }

  bool get canSubmitDepositNative {
    if (member == null || isDepositingNative) {
      return false;
    }

    return member!.passportRegistered &&
        _selectedDepositAmountWei > BigInt.zero &&
        _web3Service.canSignFor(member!.address, signer: signerAddress);
  }

  String get joinButtonLabel {
    if (isJoiningCoop) {
      return 'Submitting Join';
    }
    if (member == null) {
      return 'Load Wallet';
    }
    if (!member!.passportRegistered) {
      return 'Complete Onboarding';
    }
    if (member!.hasJoinedCoop) {
      return 'Coop Joined';
    }
    if (!_web3Service.canSignFor(member!.address, signer: signerAddress)) {
      return 'Wallet Match Required';
    }
    return 'Activate Membership';
  }

  bool get canSubmitJoinCoop {
    if (member == null || isJoiningCoop) {
      return false;
    }

    return member!.passportRegistered &&
        !member!.hasJoinedCoop &&
        _web3Service.canSignFor(member!.address, signer: signerAddress);
  }

  String get creditLimitButtonLabel {
    if (isSettingCreditLimit) {
      return 'Setting Credit Limit';
    }
    if (member == null) {
      return 'Load Wallet';
    }
    if (governanceMode.toLowerCase() == 'contract') {
      return 'Governance Proposal Required';
    }
    if (!member!.hasJoinedCoop) {
      return 'Member Must Join First';
    }
    if (signerAddress == null) {
      return 'Governance Approval Required';
    }
    if (governorAddress.isNotEmpty && !signerMatchesGovernor) {
      return 'Governance Approval Required';
    }
    if (_selectedCreditLimitWei <= BigInt.zero) {
      return 'Set Cooperative Status';
    }
    return 'My Cooperative Status';
  }

  bool get canSubmitCreditLimit {
    if (member == null || isSettingCreditLimit) {
      return false;
    }

    if (governanceMode.toLowerCase() == 'contract') {
      return false;
    }

    final signerReady =
        signerAddress != null &&
        (governorAddress.isEmpty || signerMatchesGovernor);

    return member!.hasJoinedCoop &&
        _selectedCreditLimitWei > BigInt.zero &&
        signerReady;
  }

  String get borrowButtonLabel {
    if (isBorrowing) {
      return 'Submitting Borrow';
    }
    if (member == null) {
      return 'Load Wallet';
    }
    if (!member!.passportRegistered) {
      return 'Complete Onboarding';
    }
    if (!member!.hasJoinedCoop) {
      return 'Join Coop First';
    }
    if (!_web3Service.canSignFor(member!.address, signer: signerAddress)) {
      return 'Wallet Match Required';
    }
    if (_selectedBorrowAmountWei <= BigInt.zero) {
      return 'Get Instant Funds';
    }
    if (member!.availableCredit < _selectedBorrowAmountWei) {
      return 'Amount Above Limit';
    }
    return 'Borrow MUSD';
  }

  bool get canSubmitBorrow {
    if (member == null || isBorrowing) {
      return false;
    }

    return member!.passportRegistered &&
        member!.hasJoinedCoop &&
        _selectedBorrowAmountWei > BigInt.zero &&
        member!.availableCredit >= _selectedBorrowAmountWei &&
        _web3Service.canSignFor(member!.address, signer: signerAddress);
  }

  String get repayButtonLabel {
    if (isApprovingMusd) {
      return 'Approving MUSD';
    }
    if (isRepaying) {
      return 'Submitting Repay';
    }
    if (member == null) {
      return 'Load Wallet';
    }
    if (!member!.passportRegistered) {
      return 'Complete Onboarding';
    }
    if (!_web3Service.canSignFor(member!.address, signer: signerAddress)) {
      return 'Wallet Match Required';
    }
    if (member!.totalDebt == BigInt.zero) {
      return 'No Debt';
    }
    if (_selectedRepayAmountWei <= BigInt.zero) {
      return 'Set Repay Amount';
    }
    if (member!.musdBalance < _selectedRepayAmountWei) {
      return 'Balance Too Low';
    }
    if (member!.musdAllowanceToVault < _selectedRepayAmountWei) {
      return 'Enable MUSD Spending';
    }
    return 'Repay MUSD';
  }

  bool get canSubmitRepayAction {
    if (member == null || isApprovingMusd || isRepaying) {
      return false;
    }

    return member!.passportRegistered &&
        member!.totalDebt > BigInt.zero &&
        _selectedRepayAmountWei > BigInt.zero &&
        member!.musdBalance >= _selectedRepayAmountWei &&
        _web3Service.canSignFor(member!.address, signer: signerAddress);
  }

  Future<void> refresh() async {
    if (!hasVaultAddress) {
      errorMessage =
          'Deploy the contracts first or populate mobile/assets/config/runtime.json so the app knows which vault to use.';
      isBootstrapping = false;
      notifyListeners();
      return;
    }

    isRefreshing = true;
    errorMessage = null;
    notifyListeners();

    try {
      signerAddress = await _web3Service.signerAddress();
      if (signerAddress != null && signerAddress!.trim().isNotEmpty) {
        memberAddressController.text = signerAddress!;
      }
      walletOnExpectedNetwork = await _web3Service
          .isConnectedWalletOnExpectedNetwork();
      stats = await _web3Service.getCoopStats();

      final memberAddress = memberAddressController.text.trim();
      if (memberAddress.isNotEmpty) {
        member = await _web3Service.getMemberSnapshot(
          memberAddress: memberAddress,
        );
      } else {
        member = null;
      }

      _clampDepositPreview();
      _clampMintPreview();
      _clampCreditLimitPreview();
      _clampRepayPreview();
    } catch (error) {
      errorMessage = _friendlyError(error);
    } finally {
      isRefreshing = false;
      isBootstrapping = false;
      notifyListeners();
    }
  }

  Future<void> loadEnteredAddress() async {
    await refresh();
  }

  Future<void> configureSigner() async {
    isConfiguringSigner = true;
    errorMessage = null;
    notifyListeners();

    try {
      signerAddress = await _web3Service.configureSessionPrivateKey(
        signerPrivateKeyController.text,
      );

      if (signerAddress != null) {
        memberAddressController.text = signerAddress!;
      }

      await refresh();
    } catch (error) {
      errorMessage = _friendlyError(error);
    } finally {
      isConfiguringSigner = false;
      notifyListeners();
    }
  }

  Future<void> attachWalletContext(BuildContext context) async {
    if (isAttachingWalletContext) {
      return;
    }

    isAttachingWalletContext = true;
    try {
      await _web3Service.ensureWalletSession(context);
      signerAddress = await _web3Service.signerAddress();
      await refresh();
    } catch (error) {
      errorMessage = _friendlyError(error);
      notifyListeners();
    } finally {
      isAttachingWalletContext = false;
    }
  }

  Future<void> connectWallet(BuildContext context) async {
    if (!supportsWalletConnection) {
      errorMessage =
          'Wallet connection is available on Flutter web with an injected wallet or on Android with Reown configured.';
      notifyListeners();
      return;
    }

    if (!walletConnectionReady) {
      errorMessage =
          'Add a Reown project ID to mobile/assets/config/runtime.json as `reownProjectId`, or pass `--dart-define=REOWN_PROJECT_ID=...`, then rebuild the app.';
      notifyListeners();
      return;
    }

    isConnectingWallet = true;
    errorMessage = null;
    signerPrivateKeyController.clear();
    notifyListeners();

    try {
      await _web3Service.ensureWalletSession(context);
      if (hasConnectedWallet && walletOnExpectedNetwork == false) {
        final switched = await _web3Service
            .switchConnectedWalletToExpectedNetwork();
        if (!switched) {
          throw Exception('Unable to switch wallet network to Mezo Testnet.');
        }
        signerAddress = await _web3Service.signerAddress();
      } else if (!hasConnectedWallet) {
        signerAddress = await _web3Service.connectWallet();
        if (signerAddress == null) {
          throw Exception('No wallet account was returned.');
        }
      } else {
        signerAddress = await _web3Service.signerAddress();
      }

      if (signerAddress != null) {
        memberAddressController.text = signerAddress!;
      }

      await refresh();
    } catch (error) {
      errorMessage = _friendlyError(error);
    } finally {
      isConnectingWallet = false;
      notifyListeners();
    }
  }

  Future<void> disconnectWallet() async {
    if (!canDisconnectWallet) {
      return;
    }

    isConnectingWallet = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _web3Service.disconnectWallet();
      signerAddress = null;
      walletOnExpectedNetwork = null;
      memberAddressController.clear();
      await refresh();
    } catch (error) {
      errorMessage = _friendlyError(error);
    } finally {
      isConnectingWallet = false;
      notifyListeners();
    }
  }

  Future<void> updatePassportStatus() async {
    if (!canSubmitPassportUpdate || member == null) {
      return;
    }

    isUpdatingPassport = true;
    _beginTransaction(TransactionAction.configurePassport);

    try {
      await _runTransactionFlow(
        action: TransactionAction.configurePassport,
        submit: () => _web3Service.updatePassportStatus(
          memberAddress: member!.address,
          registered: true,
          verified: true,
          member: true,
        ),
        onSubmitted: (txHash) {
          lastPassportTransactionHash = txHash;
        },
        successTitle: 'Member Verification Updated',
        successMessage:
            'This wallet is now marked as verified and ready for cooperative actions.',
      );
    } catch (error) {
      errorMessage = _friendlyError(error);
    } finally {
      isUpdatingPassport = false;
      notifyListeners();
    }
  }

  Future<void> depositNative() async {
    if (!canSubmitDepositNative || member == null) {
      return;
    }

    isDepositingNative = true;
    _beginTransaction(TransactionAction.depositNative);

    try {
      await _runTransactionFlow(
        action: TransactionAction.depositNative,
        submit: () => _web3Service.depositNative(
          memberAddress: member!.address,
          amount: _selectedDepositAmountWei,
        ),
        onSubmitted: (txHash) {
          lastDepositTransactionHash = txHash;
        },
        successTitle: 'Collateral Deposit Confirmed',
        successMessage:
            'Native BTC collateral is now in the vault and ready to back cooperative credit.',
      );
    } catch (error) {
      errorMessage = _friendlyError(error);
    } finally {
      isDepositingNative = false;
      notifyListeners();
    }
  }

  Future<void> joinCoop() async {
    if (!canSubmitJoinCoop || member == null) {
      return;
    }

    isJoiningCoop = true;
    _beginTransaction(TransactionAction.joinCoop);

    try {
      await _runTransactionFlow(
        action: TransactionAction.joinCoop,
        submit: () => _web3Service.joinCoop(memberAddress: member!.address),
        onSubmitted: (txHash) {
          lastTransactionHash = txHash;
        },
        successTitle: 'Coop Access Activated',
        successMessage:
            'This wallet is now joined and can proceed with cooperative borrowing after credit approval.',
      );
    } catch (error) {
      errorMessage = _friendlyError(error);
    } finally {
      isJoiningCoop = false;
      notifyListeners();
    }
  }

  Future<void> setCreditLimit() async {
    if (!canSubmitCreditLimit || member == null) {
      return;
    }

    isSettingCreditLimit = true;
    _beginTransaction(TransactionAction.setCreditLimit);

    try {
      await _runTransactionFlow(
        action: TransactionAction.setCreditLimit,
        submit: () => _web3Service.setCreditLimit(
          memberAddress: member!.address,
          amount: _selectedCreditLimitWei,
        ),
        onSubmitted: (txHash) {
          lastCreditLimitTransactionHash = txHash;
        },
        successTitle: 'Credit Line Updated',
        successMessage:
            'The cooperative credit line is now committed on-chain and ready for member borrowing.',
      );
    } catch (error) {
      errorMessage = _friendlyError(error);
    } finally {
      isSettingCreditLimit = false;
      notifyListeners();
    }
  }

  Future<void> borrow() async {
    if (!canSubmitBorrow || member == null) {
      return;
    }

    isBorrowing = true;
    _beginTransaction(TransactionAction.borrow);

    try {
      await _runTransactionFlow(
        action: TransactionAction.borrow,
        submit: () => _web3Service.borrow(
          memberAddress: member!.address,
          amount: _selectedBorrowAmountWei,
        ),
        onSubmitted: (txHash) {
          lastBorrowTransactionHash = txHash;
        },
        successTitle: 'Borrow Confirmed',
        successMessage:
            'Borrow completed. Debt now includes the protocol liquidation buffer and your balances are refreshing.',
      );
    } catch (error) {
      errorMessage = _friendlyError(error);
    } finally {
      isBorrowing = false;
      notifyListeners();
    }
  }

  Future<void> submitRepayAction() async {
    if (!canSubmitRepayAction || member == null) {
      return;
    }

    if (member!.musdAllowanceToVault < _selectedRepayAmountWei) {
      isApprovingMusd = true;
      _beginTransaction(TransactionAction.approveMusd);

      try {
        await _runTransactionFlow(
          action: TransactionAction.approveMusd,
          submit: () => _web3Service.approveMusd(
            memberAddress: member!.address,
            amount: _selectedRepayAmountWei,
          ),
          onSubmitted: (txHash) {
            lastApprovalTransactionHash = txHash;
          },
          successTitle: 'MUSD Approval Confirmed',
          successMessage:
              'Vault spending approval is locked in. Repay is now ready for the selected amount.',
        );
      } catch (error) {
        errorMessage = _friendlyError(error);
      } finally {
        isApprovingMusd = false;
        notifyListeners();
      }

      return;
    }

    isRepaying = true;
    _beginTransaction(TransactionAction.repay);

    try {
      await _runTransactionFlow(
        action: TransactionAction.repay,
        submit: () => _web3Service.repay(
          memberAddress: member!.address,
          amount: _selectedRepayAmountWei,
        ),
        onSubmitted: (txHash) {
          lastRepayTransactionHash = txHash;
        },
        successTitle: 'Debt Service Confirmed',
        successMessage:
            'Repayment is confirmed on-chain. Principal, interest, and available allowance are refreshing now.',
      );
    } catch (error) {
      errorMessage = _friendlyError(error);
    } finally {
      isRepaying = false;
      notifyListeners();
    }
  }

  void setDepositPreview(double value) {
    depositPreviewAmount = value.clamp(0, maxDepositPreview);
    notifyListeners();
  }

  void setMintPreview(double value) {
    mintPreviewAmount = value.clamp(0, maxMintPreview);
    notifyListeners();
  }

  void setCreditLimitPreview(double value) {
    creditLimitPreviewAmount = value.clamp(0, maxCreditLimitPreview);
    notifyListeners();
  }

  void setRepayPreview(double value) {
    repayPreviewAmount = value.clamp(0, maxRepayPreview);
    notifyListeners();
  }

  @override
  void dispose() {
    memberAddressController.dispose();
    signerPrivateKeyController.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    signerAddress = await _web3Service.signerAddress();
    memberAddressController.text = await _web3Service.defaultMemberAddress();
    await refresh();
  }

  void _clampDepositPreview() {
    if (depositPreviewAmount > maxDepositPreview) {
      depositPreviewAmount = maxDepositPreview;
    }
  }

  void _clampMintPreview() {
    if (mintPreviewAmount > maxMintPreview) {
      mintPreviewAmount = maxMintPreview;
    }
  }

  void _clampCreditLimitPreview() {
    if (creditLimitPreviewAmount > maxCreditLimitPreview) {
      creditLimitPreviewAmount = maxCreditLimitPreview;
    }
  }

  void _clampRepayPreview() {
    if (repayPreviewAmount > maxRepayPreview) {
      repayPreviewAmount = maxRepayPreview;
    }
  }

  double _musdToDouble(BigInt value) {
    return value.toDouble() / 1e18;
  }

  String _friendlyError(Object error) {
    final raw = error.toString().replaceFirst('Exception: ', '').trim();
    final normalized = raw.toLowerCase();

    if (normalized.contains('clientinvalidrequest') &&
        normalized.contains('url=')) {
      return 'The configured RPC URL was rejected before the request was sent. Rebuild with the updated Spectrum-based runtime config and try again.';
    }

    if (normalized.contains('user rejected connection')) {
      return 'The wallet did not accept the Mezo connection request. If the wallet prompted to add or switch networks, rebuild with the updated Spectrum RPC config and try again.';
    }

    return raw
        .replaceAll(RegExp('signer', caseSensitive: false), 'wallet access')
        .replaceAll(RegExp('governor', caseSensitive: false), 'governance')
        .replaceAll(RegExp('registry', caseSensitive: false), 'directory')
        .replaceAll(RegExp(r'\bcap\b', caseSensitive: false), 'limit')
        .replaceAll(RegExp('admin', caseSensitive: false), 'operations');
  }

  void dismissSuccessState() {
    successTitle = null;
    successMessage = null;
    successTransactionHash = null;
    notifyListeners();
  }

  void _setSuccessState({
    required String title,
    required String message,
    required String? txHash,
  }) {
    successTitle = title;
    successMessage = message;
    successTransactionHash = txHash;
  }

  void _beginTransaction(TransactionAction action) {
    successTitle = null;
    successMessage = null;
    successTransactionHash = null;
    errorMessage = null;
    activeTransaction = TransactionProgress(
      action: action,
      stage: TransactionProgressStage.submitting,
    );
    notifyListeners();
  }

  Future<void> _runTransactionFlow({
    required TransactionAction action,
    required Future<String> Function() submit,
    required void Function(String txHash) onSubmitted,
    required String successTitle,
    required String successMessage,
  }) async {
    try {
      final txHash = await submit();
      onSubmitted(txHash);
      _updateTransaction(
        stage: TransactionProgressStage.submitted,
        txHash: txHash,
        clearFailureMessage: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 420));
      _updateTransaction(
        stage: TransactionProgressStage.pending,
        txHash: txHash,
      );

      final receipt = await _web3Service.waitForTransactionReceipt(txHash);
      if (receipt.status == false) {
        throw Exception('Transaction reverted during confirmation.');
      }

      _updateTransaction(
        stage: TransactionProgressStage.confirmed,
        txHash: txHash,
      );
      _setSuccessState(
        title: successTitle,
        message: successMessage,
        txHash: txHash,
      );
      notifyListeners();
      try {
        await refresh();
      } catch (error) {
        errorMessage = _friendlyError(error);
        notifyListeners();
      }
      await Future<void>.delayed(const Duration(milliseconds: 900));
      _clearActiveTransaction();
    } catch (error) {
      final friendly = _friendlyError(error);
      errorMessage = friendly;

      if (activeTransaction?.action == action) {
        _updateTransaction(
          stage: TransactionProgressStage.failed,
          failureMessage: friendly,
        );
        await Future<void>.delayed(const Duration(milliseconds: 1200));
        _clearActiveTransaction(notify: false);
      }

      rethrow;
    }
  }

  void _updateTransaction({
    required TransactionProgressStage stage,
    String? txHash,
    String? failureMessage,
    bool clearFailureMessage = false,
  }) {
    if (activeTransaction == null) {
      return;
    }

    activeTransaction = activeTransaction!.copyWith(
      stage: stage,
      txHash: txHash,
      failureMessage: failureMessage,
      clearFailureMessage: clearFailureMessage,
    );
    notifyListeners();
  }

  void _clearActiveTransaction({bool notify = true}) {
    activeTransaction = null;
    if (notify) {
      notifyListeners();
    }
  }

  BigInt get _selectedDepositAmountWei {
    final scaledMicros = (depositPreviewAmount * 1000000).round();
    return BigInt.from(scaledMicros) * BigInt.from(10).pow(12);
  }

  BigInt get _selectedBorrowAmountWei {
    final scaledCents = (mintPreviewAmount * 100).round();
    return BigInt.from(scaledCents) * BigInt.from(10).pow(16);
  }

  BigInt get _selectedCreditLimitWei {
    final scaledCents = (creditLimitPreviewAmount * 100).round();
    return BigInt.from(scaledCents) * BigInt.from(10).pow(16);
  }

  BigInt get _selectedRepayAmountWei {
    final scaledCents = (repayPreviewAmount * 100).round();
    return BigInt.from(scaledCents) * BigInt.from(10).pow(16);
  }

  BigInt _minBigInt(BigInt left, BigInt right) {
    return left < right ? left : right;
  }
}
