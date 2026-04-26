class CoopStats {
  const CoopStats({
    required this.totalValueLocked,
    required this.totalMusdDebt,
  });

  final BigInt totalValueLocked;
  final BigInt totalMusdDebt;
}

enum TransactionAction {
  configurePassport,
  depositNative,
  joinCoop,
  setCreditLimit,
  borrow,
  approveMusd,
  repay,
}

enum TransactionProgressStage {
  submitting,
  submitted,
  pending,
  confirmed,
  failed,
}

class TransactionProgress {
  const TransactionProgress({
    required this.action,
    required this.stage,
    this.txHash,
    this.failureMessage,
  });

  final TransactionAction action;
  final TransactionProgressStage stage;
  final String? txHash;
  final String? failureMessage;

  TransactionProgress copyWith({
    TransactionAction? action,
    TransactionProgressStage? stage,
    String? txHash,
    bool clearTxHash = false,
    String? failureMessage,
    bool clearFailureMessage = false,
  }) {
    return TransactionProgress(
      action: action ?? this.action,
      stage: stage ?? this.stage,
      txHash: clearTxHash ? null : (txHash ?? this.txHash),
      failureMessage: clearFailureMessage
          ? null
          : (failureMessage ?? this.failureMessage),
    );
  }
}

class MemberSnapshot {
  const MemberSnapshot({
    required this.address,
    required this.nativeCollateral,
    required this.wrappedCollateral,
    required this.normalizedCollateral,
    required this.principalDebt,
    required this.accruedInterest,
    required this.creditLimit,
    required this.claimableYield,
    required this.pendingYield,
    required this.availableCredit,
    required this.musdBalance,
    required this.musdAllowanceToVault,
    required this.passportRegistered,
    required this.joinedCoopAt,
    required this.isActiveMember,
  });

  final String address;
  final BigInt nativeCollateral;
  final BigInt wrappedCollateral;
  final BigInt normalizedCollateral;
  final BigInt principalDebt;
  final BigInt accruedInterest;
  final BigInt creditLimit;
  final BigInt claimableYield;
  final BigInt pendingYield;
  final BigInt availableCredit;
  final BigInt musdBalance;
  final BigInt musdAllowanceToVault;
  final bool passportRegistered;
  final BigInt joinedCoopAt;
  final bool isActiveMember;

  bool get hasJoinedCoop => joinedCoopAt > BigInt.zero;
  BigInt get totalDebt => principalDebt + accruedInterest;
  BigInt get totalCollateral => normalizedCollateral;
}
