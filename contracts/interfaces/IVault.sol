// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

interface IVault {
    struct PositionData {
        uint256 shares;
        uint256 nativeCollateral;
        uint256 wrappedCollateral;
        uint256 normalizedCollateral;
        uint256 principalDebt;
        uint256 accruedInterest;
        uint256 creditLimit;
        uint256 claimableYield;
        uint256 pendingYield;
        uint256 availableCredit;
        uint256 lastAccruedAt;
    }

    event CoopJoined(address indexed member, uint256 joinedAt);
    event NativeDeposited(address indexed member, uint256 amount, uint256 sharesMinted);
    event WrappedDeposited(address indexed member, uint256 amount, uint256 sharesMinted);
    event CollateralWithdrawn(
        address indexed member,
        uint256 nativeAmount,
        uint256 wrappedAmount,
        uint256 sharesBurned
    );
    event CreditLimitUpdated(address indexed member, uint256 oldLimit, uint256 newLimit, address indexed approver);
    event Borrowed(address indexed member, uint256 amount, uint256 fixedRateBps, uint256 newDebtBalance);
    event Repaid(
        address indexed member,
        uint256 amount,
        uint256 principalPaid,
        uint256 interestPaid,
        uint256 newDebtBalance
    );
    event YieldClaimed(address indexed member, uint256 amount);
    event ReserveContributionAllocated(address indexed member, uint256 amount);
    event DefaultCovered(address indexed member, uint256 amountCovered);

    function depositNative() external payable;

    function joinCoop() external;

    function depositWrapped(uint256 amount) external;

    function withdraw(uint256 nativeAmount, uint256 wrappedAmount) external;

    function borrow(uint256 amount) external;

    function repay(uint256 amount) external;

    function claimYield() external returns (uint256 claimedAmount);

    function setCreditLimit(address member, uint256 newLimit) external;

    function coverPrincipalDefault(address member, uint256 amount) external;

    function getPosition(address member) external view returns (PositionData memory);

    function debtOf(
        address member
    ) external view returns (uint256 principalDebt, uint256 accruedInterest, uint256 totalDebt);

    function availableCredit(address member) external view returns (uint256);

    function pendingYield(address member) external view returns (uint256);

    function totalValueLocked() external view returns (uint256);

    function isActiveMember(address member) external view returns (bool);

    function joinedCoopAt(address member) external view returns (uint256);
}
