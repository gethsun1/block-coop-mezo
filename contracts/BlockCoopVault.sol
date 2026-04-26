// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";

import {IBtcPriceOracle} from "./interfaces/IBtcPriceOracle.sol";
import {IMUSD} from "./interfaces/IMUSD.sol";
import {IPassport} from "./interfaces/IPassport.sol";
import {IReserveFund} from "./interfaces/IReserveFund.sol";
import {IVault} from "./interfaces/IVault.sol";

contract BlockCoopVault is Ownable2Step, ReentrancyGuard, Pausable, IVault {
    using SafeERC20 for IERC20;

    uint256 public constant BASIS_POINTS = 10_000;
    uint256 public constant FIXED_RATE_BPS = 100;
    uint256 public constant ACC_PRECISION = 1e18;
    uint256 public constant YEAR = 365 days;
    uint256 public constant RECOVERY_MODE_TCR_BPS = 15_000;
    uint256 public constant LIQUIDATION_GAS_COMPENSATION = 200e18;

    struct Position {
        uint256 shares;
        uint256 nativeCollateral;
        uint256 wrappedCollateral;
        uint256 normalizedCollateral;
        uint256 principalDebt;
        uint256 accruedInterest;
        uint256 creditLimit;
        uint256 claimableYield;
        uint256 rewardDebt;
        uint64 lastAccruedAt;
    }

    IERC20Metadata public immutable wrappedBtc;
    IMUSD public immutable musd;

    IPassport public passportRegistry;
    IReserveFund public reserveFund;
    IBtcPriceOracle public btcPriceOracle;

    address public PASSPORT_REGISTRY_ADDRESS;
    address public governor;
    address public treasury;

    uint256 public reserveBps;
    uint256 public maxLtvBps;
    uint256 public liquidationThresholdBps;

    uint256 public totalShares;
    uint256 public totalNativeCollateral;
    uint256 public totalWrappedCollateral;
    uint256 public totalNormalizedCollateral;
    uint256 public totalOutstandingPrincipal;
    uint256 public totalAccruedInterestOutstanding;
    uint256 public totalMUSDMinted;
    uint256 public totalInterestCollected;
    uint256 public totalReserveAllocated;
    uint256 public accYieldPerShare;

    uint8 public immutable wrappedBtcDecimals;
    uint256 public immutable wrappedBtcScale;

    mapping(address => Position) private positions;
    mapping(address => uint64) private coopJoinedAt;

    event GovernorUpdated(address indexed oldGovernor, address indexed newGovernor);
    event TreasuryUpdated(address indexed oldTreasury, address indexed newTreasury);
    event PassportUpdated(address indexed oldPassport, address indexed newPassport);
    event ReserveFundUpdated(address indexed oldReserveFund, address indexed newReserveFund);
    event PriceOracleUpdated(address indexed oldOracle, address indexed newOracle);
    event RiskParametersUpdated(uint256 reserveBps, uint256 maxLtvBps, uint256 liquidationThresholdBps);
    event PositionHealthUpdated(
        address indexed member,
        uint256 collateralRatioBps,
        uint256 healthFactorE18,
        uint256 totalDebt
    );
    event PositionLiquidated(
        address indexed member,
        address indexed liquidator,
        uint256 debtRepaid,
        uint256 principalPaid,
        uint256 interestPaid,
        uint256 collateralRatioBps,
        uint256 nativeCollateralSeized,
        uint256 wrappedCollateralSeized
    );

    modifier onlyGovernor() {
        require(msg.sender == governor, "BlockCoopVault: caller is not governor");
        _;
    }

    modifier onlyVerifiedMember() {
        require(_isVerifiedMember(msg.sender), "BlockCoopVault: member not verified");
        _;
    }

    modifier checkPassport() {
        require(
            IPassport(PASSPORT_REGISTRY_ADDRESS).isRegistered(msg.sender),
            "BlockCoopVault: passport not registered"
        );
        _;
    }

    constructor(
        address owner_,
        address wrappedBtc_,
        address musd_,
        address passport_,
        address reserveFund_,
        address governor_,
        address treasury_,
        address btcPriceOracle_
    ) Ownable(owner_) {
        require(wrappedBtc_ != address(0), "BlockCoopVault: zero WBTC");
        require(musd_ != address(0), "BlockCoopVault: zero MUSD");
        require(passport_ != address(0), "BlockCoopVault: zero passport");
        require(reserveFund_ != address(0), "BlockCoopVault: zero reserve");
        require(governor_ != address(0), "BlockCoopVault: zero governor");
        require(treasury_ != address(0), "BlockCoopVault: zero treasury");
        require(btcPriceOracle_ != address(0), "BlockCoopVault: zero oracle");

        wrappedBtc = IERC20Metadata(wrappedBtc_);
        musd = IMUSD(musd_);
        passportRegistry = IPassport(passport_);
        PASSPORT_REGISTRY_ADDRESS = passport_;
        reserveFund = IReserveFund(reserveFund_);
        governor = governor_;
        treasury = treasury_;
        btcPriceOracle = IBtcPriceOracle(btcPriceOracle_);

        uint8 decimals = IERC20Metadata(wrappedBtc_).decimals();
        require(decimals <= 18, "BlockCoopVault: WBTC decimals > 18");
        wrappedBtcDecimals = decimals;
        wrappedBtcScale = 10 ** (18 - decimals);

        reserveBps = 2_000;
        maxLtvBps = 5_000;
        liquidationThresholdBps = 12_000;
    }

    receive() external payable onlyVerifiedMember whenNotPaused nonReentrant {
        _depositNative(msg.sender, msg.value);
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }

    function setGovernor(address newGovernor) external onlyOwner {
        require(newGovernor != address(0), "BlockCoopVault: zero governor");
        emit GovernorUpdated(governor, newGovernor);
        governor = newGovernor;
    }

    function setTreasury(address newTreasury) external onlyOwner {
        require(newTreasury != address(0), "BlockCoopVault: zero treasury");
        emit TreasuryUpdated(treasury, newTreasury);
        treasury = newTreasury;
    }

    function setPassport(address newPassport) external onlyOwner {
        require(newPassport != address(0), "BlockCoopVault: zero passport");
        emit PassportUpdated(PASSPORT_REGISTRY_ADDRESS, newPassport);
        passportRegistry = IPassport(newPassport);
        PASSPORT_REGISTRY_ADDRESS = newPassport;
    }

    function setReserveFund(address newReserveFund) external onlyOwner {
        require(newReserveFund != address(0), "BlockCoopVault: zero reserve");
        emit ReserveFundUpdated(address(reserveFund), newReserveFund);
        reserveFund = IReserveFund(newReserveFund);
    }

    function setBtcPriceOracle(address newOracle) external onlyOwner {
        require(newOracle != address(0), "BlockCoopVault: zero oracle");
        emit PriceOracleUpdated(address(btcPriceOracle), newOracle);
        btcPriceOracle = IBtcPriceOracle(newOracle);
    }

    function setRiskParameters(
        uint256 newReserveBps,
        uint256 newMaxLtvBps,
        uint256 newLiquidationThresholdBps
    ) external onlyOwner {
        require(newReserveBps <= 5_000, "BlockCoopVault: reserve too high");
        require(newMaxLtvBps > 0 && newMaxLtvBps <= 8_000, "BlockCoopVault: invalid LTV");
        require(
            newLiquidationThresholdBps >= 11_000 && newLiquidationThresholdBps <= 15_000,
            "BlockCoopVault: invalid liquidation threshold"
        );
        reserveBps = newReserveBps;
        maxLtvBps = newMaxLtvBps;
        liquidationThresholdBps = newLiquidationThresholdBps;
        emit RiskParametersUpdated(newReserveBps, newMaxLtvBps, newLiquidationThresholdBps);
    }

    function depositNative() external payable onlyVerifiedMember whenNotPaused nonReentrant {
        _depositNative(msg.sender, msg.value);
    }

    function joinCoop() external checkPassport whenNotPaused nonReentrant {
        require(coopJoinedAt[msg.sender] == 0, "BlockCoopVault: coop already joined");

        coopJoinedAt[msg.sender] = uint64(block.timestamp);

        emit CoopJoined(msg.sender, block.timestamp);
    }

    function depositWrapped(uint256 amount) external onlyVerifiedMember whenNotPaused nonReentrant {
        require(amount > 0, "BlockCoopVault: zero amount");
        _updateAccountYield(msg.sender);

        IERC20(address(wrappedBtc)).safeTransferFrom(msg.sender, address(this), amount);

        uint256 normalizedAmount = _normalizeWrapped(amount);
        uint256 sharesToMint = _previewShares(normalizedAmount);
        require(sharesToMint > 0, "BlockCoopVault: zero shares");

        Position storage position = positions[msg.sender];
        position.shares += sharesToMint;
        position.wrappedCollateral += amount;
        position.normalizedCollateral += normalizedAmount;

        totalShares += sharesToMint;
        totalWrappedCollateral += amount;
        totalNormalizedCollateral += normalizedAmount;

        position.rewardDebt = _rewardDebt(position.shares);

        emit WrappedDeposited(msg.sender, amount, sharesToMint);
    }

    function withdraw(
        uint256 nativeAmount,
        uint256 wrappedAmount
    ) external onlyVerifiedMember whenNotPaused nonReentrant {
        require(nativeAmount > 0 || wrappedAmount > 0, "BlockCoopVault: zero amount");

        Position storage position = positions[msg.sender];
        require(position.nativeCollateral >= nativeAmount, "BlockCoopVault: insufficient native");
        require(position.wrappedCollateral >= wrappedAmount, "BlockCoopVault: insufficient wrapped");

        _accrueInterest(msg.sender);
        _updateAccountYield(msg.sender);

        uint256 normalizedAmount = nativeAmount + _normalizeWrapped(wrappedAmount);
        require(position.normalizedCollateral >= normalizedAmount, "BlockCoopVault: insufficient collateral");

        uint256 sharesToBurn = (normalizedAmount * totalShares) / totalNormalizedCollateral;
        if (sharesToBurn == 0 && normalizedAmount > 0) {
            sharesToBurn = 1;
        }
        require(position.shares >= sharesToBurn, "BlockCoopVault: insufficient shares");

        position.shares -= sharesToBurn;
        position.nativeCollateral -= nativeAmount;
        position.wrappedCollateral -= wrappedAmount;
        position.normalizedCollateral -= normalizedAmount;

        totalShares -= sharesToBurn;
        totalNativeCollateral -= nativeAmount;
        totalWrappedCollateral -= wrappedAmount;
        totalNormalizedCollateral -= normalizedAmount;

        require(_debtBalance(position) <= _creditCapacity(position), "BlockCoopVault: debt exceeds capacity");
        require(_isPositionHealthy(position), "BlockCoopVault: liquidation threshold breached");

        position.rewardDebt = _rewardDebt(position.shares);

        emit PositionHealthUpdated(
            msg.sender,
            _collateralRatioBps(position),
            _healthFactor(position),
            _debtBalance(position)
        );

        if (wrappedAmount > 0) {
            IERC20(address(wrappedBtc)).safeTransfer(msg.sender, wrappedAmount);
        }
        if (nativeAmount > 0) {
            (bool success, ) = payable(msg.sender).call{value: nativeAmount}("");
            require(success, "BlockCoopVault: native transfer failed");
        }

        emit CollateralWithdrawn(msg.sender, nativeAmount, wrappedAmount, sharesToBurn);
    }

    function borrow(uint256 amount) external onlyVerifiedMember checkPassport whenNotPaused nonReentrant {
        require(amount > 0, "BlockCoopVault: zero amount");
        require(_hasJoinedCoop(msg.sender), "BlockCoopVault: coop not joined");

        Position storage position = positions[msg.sender];
        require(position.normalizedCollateral > 0, "BlockCoopVault: no collateral");

        _accrueInterest(msg.sender);

        uint256 debtToBook = amount + LIQUIDATION_GAS_COMPENSATION;
        uint256 availableLine = _availableCredit(position);
        require(debtToBook <= availableLine, "BlockCoopVault: credit limit exceeded");
        require(
            _projectedTotalCollateralRatioBps(debtToBook) >= RECOVERY_MODE_TCR_BPS,
            "BlockCoopVault: recovery mode active"
        );

        position.principalDebt += debtToBook;
        position.lastAccruedAt = uint64(block.timestamp);

        require(_isPositionHealthy(position), "BlockCoopVault: position unsafe");

        totalOutstandingPrincipal += debtToBook;
        totalMUSDMinted += debtToBook;

        musd.mint(msg.sender, amount);
        musd.mint(address(this), LIQUIDATION_GAS_COMPENSATION);

        emit Borrowed(msg.sender, amount, FIXED_RATE_BPS, _debtBalance(position));
        emit PositionHealthUpdated(
            msg.sender,
            _collateralRatioBps(position),
            _healthFactor(position),
            _debtBalance(position)
        );
    }

    function repay(uint256 amount) external whenNotPaused nonReentrant {
        require(amount > 0, "BlockCoopVault: zero amount");

        Position storage position = positions[msg.sender];
        _accrueInterest(msg.sender);

        uint256 totalDebt = _debtBalance(position);
        require(totalDebt > 0, "BlockCoopVault: no debt");

        if (amount > totalDebt) {
            amount = totalDebt;
        }

        IERC20(address(musd)).safeTransferFrom(msg.sender, address(this), amount);

        uint256 interestPayment = amount > position.accruedInterest ? position.accruedInterest : amount;
        uint256 principalPayment = amount - interestPayment;

        if (interestPayment > 0) {
            _allocateInterest(msg.sender, position, interestPayment);
        }

        if (principalPayment > 0) {
            position.principalDebt -= principalPayment;
            totalOutstandingPrincipal -= principalPayment;
            musd.burn(address(this), principalPayment);
        }

        position.lastAccruedAt = uint64(block.timestamp);

        emit Repaid(msg.sender, amount, principalPayment, interestPayment, _debtBalance(position));
        emit PositionHealthUpdated(
            msg.sender,
            _collateralRatioBps(position),
            _healthFactor(position),
            _debtBalance(position)
        );
    }

    function collateralRatioBps(address member) external view returns (uint256) {
        return _collateralRatioBps(positions[member]);
    }

    function healthFactor(address member) external view returns (uint256) {
        return _healthFactor(positions[member]);
    }

    function isLiquidatable(address member) public view returns (bool) {
        Position storage position = positions[member];
        return position.principalDebt > 0 && !_isPositionHealthy(position);
    }

    function liquidate(address member) external whenNotPaused nonReentrant {
        require(member != address(0), "BlockCoopVault: zero member");

        Position storage position = positions[member];
        require(position.principalDebt > 0, "BlockCoopVault: no debt");

        _accrueInterest(member);
        _updateAccountYield(member);

        uint256 debtRepaid = _debtBalance(position);
        uint256 collateralRatioBefore = _collateralRatioBps(position);
        require(
            collateralRatioBefore < liquidationThresholdBps,
            "BlockCoopVault: position above liquidation threshold"
        );

        uint256 principalPayment = position.principalDebt;
        uint256 interestPayment = position.accruedInterest;
        uint256 nativeCollateralSeized = position.nativeCollateral;
        uint256 wrappedCollateralSeized = position.wrappedCollateral;
        uint256 normalizedCollateral = position.normalizedCollateral;
        uint256 burnedShares = position.shares;

        IERC20(address(musd)).safeTransferFrom(msg.sender, address(this), debtRepaid);

        totalShares -= burnedShares;
        totalNativeCollateral -= nativeCollateralSeized;
        totalWrappedCollateral -= wrappedCollateralSeized;
        totalNormalizedCollateral -= normalizedCollateral;

        position.shares = 0;
        position.nativeCollateral = 0;
        position.wrappedCollateral = 0;
        position.normalizedCollateral = 0;
        position.rewardDebt = 0;

        if (interestPayment > 0) {
            _allocateInterest(member, position, interestPayment);
        }

        totalOutstandingPrincipal -= principalPayment;
        musd.burn(address(this), principalPayment);
        position.principalDebt = 0;
        position.accruedInterest = 0;
        position.creditLimit = 0;
        position.lastAccruedAt = uint64(block.timestamp);

        if (wrappedCollateralSeized > 0) {
            IERC20(address(wrappedBtc)).safeTransfer(msg.sender, wrappedCollateralSeized);
        }
        if (nativeCollateralSeized > 0) {
            (bool success, ) = payable(msg.sender).call{value: nativeCollateralSeized}("");
            require(success, "BlockCoopVault: native transfer failed");
        }

        emit PositionLiquidated(
            member,
            msg.sender,
            debtRepaid,
            principalPayment,
            interestPayment,
            collateralRatioBefore,
            nativeCollateralSeized,
            wrappedCollateralSeized
        );
        emit PositionHealthUpdated(member, type(uint256).max, type(uint256).max, 0);
    }

    function claimYield() external onlyVerifiedMember whenNotPaused nonReentrant returns (uint256 claimedAmount) {
        Position storage position = positions[msg.sender];
        _updateAccountYield(msg.sender);

        claimedAmount = position.claimableYield;
        require(claimedAmount > 0, "BlockCoopVault: no yield");

        position.claimableYield = 0;
        position.rewardDebt = _rewardDebt(position.shares);

        IERC20(address(musd)).safeTransfer(msg.sender, claimedAmount);

        emit YieldClaimed(msg.sender, claimedAmount);
    }

    function setCreditLimit(address member, uint256 newLimit) external onlyGovernor {
        require(member != address(0), "BlockCoopVault: zero member");
        require(_hasJoinedCoop(member), "BlockCoopVault: coop not joined");
        uint256 oldLimit = positions[member].creditLimit;
        positions[member].creditLimit = newLimit;
        emit CreditLimitUpdated(member, oldLimit, newLimit, msg.sender);
    }

    function coverPrincipalDefault(address member, uint256 amount) external onlyGovernor nonReentrant {
        require(member != address(0), "BlockCoopVault: zero member");
        require(amount > 0, "BlockCoopVault: zero amount");

        Position storage position = positions[member];
        _accrueInterest(member);

        uint256 coverAmount = amount > position.principalDebt ? position.principalDebt : amount;
        require(coverAmount > 0, "BlockCoopVault: no principal debt");

        reserveFund.coverLoss(address(this), coverAmount);

        position.principalDebt -= coverAmount;
        totalOutstandingPrincipal -= coverAmount;
        musd.burn(address(this), coverAmount);

        emit DefaultCovered(member, coverAmount);
    }

    function getPosition(address member) external view returns (PositionData memory) {
        Position storage position = positions[member];
        (uint256 principalDebt, uint256 accruedInterest, uint256 totalDebt) = debtOf(member);

        return
            PositionData({
                shares: position.shares,
                nativeCollateral: position.nativeCollateral,
                wrappedCollateral: position.wrappedCollateral,
                normalizedCollateral: position.normalizedCollateral,
                principalDebt: principalDebt,
                accruedInterest: accruedInterest,
                creditLimit: position.creditLimit,
                claimableYield: position.claimableYield,
                pendingYield: pendingYield(member),
                availableCredit: _creditCapacity(position) > totalDebt ? _creditCapacity(position) - totalDebt : 0,
                lastAccruedAt: uint256(position.lastAccruedAt)
            });
    }

    function debtOf(
        address member
    ) public view returns (uint256 principalDebt, uint256 accruedInterest, uint256 totalDebt) {
        Position storage position = positions[member];
        principalDebt = position.principalDebt;
        accruedInterest = _previewAccruedInterest(position);
        totalDebt = principalDebt + accruedInterest;
    }

    function availableCredit(address member) public view returns (uint256) {
        Position storage position = positions[member];
        return _availableCredit(position);
    }

    function pendingYield(address member) public view returns (uint256) {
        Position storage position = positions[member];
        uint256 accumulated = _rewardDebt(position.shares);
        uint256 pending = accumulated > position.rewardDebt ? accumulated - position.rewardDebt : 0;
        return position.claimableYield + pending;
    }

    function totalValueLocked() public view returns (uint256) {
        return _valueInMUSD(totalNormalizedCollateral);
    }

    function totalCollateralRatioBps() public view returns (uint256) {
        uint256 debt = _totalSystemDebt();
        if (debt == 0) {
            return type(uint256).max;
        }
        return (totalValueLocked() * BASIS_POINTS) / debt;
    }

    function inRecoveryMode() public view returns (bool) {
        return totalCollateralRatioBps() < RECOVERY_MODE_TCR_BPS;
    }

    function isActiveMember(address member) external view returns (bool) {
        return _isVerifiedMember(member) && _hasJoinedCoop(member);
    }

    function joinedCoopAt(address member) external view returns (uint256) {
        return coopJoinedAt[member];
    }

    function _depositNative(address member, uint256 amount) internal whenNotPaused {
        require(_isVerifiedMember(member), "BlockCoopVault: member not verified");
        require(amount > 0, "BlockCoopVault: zero amount");

        _updateAccountYield(member);

        uint256 sharesToMint = _previewShares(amount);
        require(sharesToMint > 0, "BlockCoopVault: zero shares");

        Position storage position = positions[member];
        position.shares += sharesToMint;
        position.nativeCollateral += amount;
        position.normalizedCollateral += amount;

        totalShares += sharesToMint;
        totalNativeCollateral += amount;
        totalNormalizedCollateral += amount;

        position.rewardDebt = _rewardDebt(position.shares);

        emit NativeDeposited(member, amount, sharesToMint);
    }

    function _updateAccountYield(address member) internal {
        Position storage position = positions[member];

        if (position.shares == 0) {
            position.rewardDebt = 0;
            return;
        }

        uint256 accumulated = _rewardDebt(position.shares);
        if (accumulated > position.rewardDebt) {
            position.claimableYield += accumulated - position.rewardDebt;
        }
        position.rewardDebt = accumulated;
    }

    function _accrueInterest(address member) internal {
        Position storage position = positions[member];

        if (position.principalDebt == 0) {
            position.lastAccruedAt = uint64(block.timestamp);
            return;
        }

        uint64 lastAccrued = position.lastAccruedAt;
        if (lastAccrued == 0) {
            position.lastAccruedAt = uint64(block.timestamp);
            return;
        }

        uint256 elapsed = block.timestamp - uint256(lastAccrued);
        if (elapsed == 0) {
            return;
        }

        uint256 accrued = (position.principalDebt * FIXED_RATE_BPS * elapsed) / BASIS_POINTS / YEAR;
        if (accrued > 0) {
            position.accruedInterest += accrued;
            totalAccruedInterestOutstanding += accrued;
        }
        position.lastAccruedAt = uint64(block.timestamp);
    }

    function _previewAccruedInterest(Position storage position) internal view returns (uint256) {
        if (position.principalDebt == 0) {
            return position.accruedInterest;
        }

        uint64 lastAccrued = position.lastAccruedAt;
        if (lastAccrued == 0) {
            return position.accruedInterest;
        }

        uint256 elapsed = block.timestamp - uint256(lastAccrued);
        if (elapsed == 0) {
            return position.accruedInterest;
        }

        return position.accruedInterest + (position.principalDebt * FIXED_RATE_BPS * elapsed) / BASIS_POINTS / YEAR;
    }

    function _previewShares(uint256 normalizedAmount) internal view returns (uint256) {
        if (totalShares == 0 || totalNormalizedCollateral == 0) {
            return normalizedAmount;
        }
        return (normalizedAmount * totalShares) / totalNormalizedCollateral;
    }

    function _rewardDebt(uint256 shares) internal view returns (uint256) {
        return (shares * accYieldPerShare) / ACC_PRECISION;
    }

    function _allocateInterest(address member, Position storage position, uint256 interestPayment) internal {
        position.accruedInterest -= interestPayment;
        totalAccruedInterestOutstanding -= interestPayment;
        totalInterestCollected += interestPayment;

        uint256 reserveCut = (interestPayment * reserveBps) / BASIS_POINTS;
        uint256 depositorYield = interestPayment - reserveCut;

        if (depositorYield > 0 && totalShares > 0) {
            accYieldPerShare += (depositorYield * ACC_PRECISION) / totalShares;
        }

        if (reserveCut > 0) {
            IERC20(address(musd)).forceApprove(address(reserveFund), 0);
            IERC20(address(musd)).forceApprove(address(reserveFund), reserveCut);
            reserveFund.depositFromVault(reserveCut);
            totalReserveAllocated += reserveCut;
            emit ReserveContributionAllocated(member, reserveCut);
        }
    }

    function _availableCredit(Position storage position) internal view returns (uint256) {
        uint256 capacity = _creditCapacity(position);
        uint256 debt = _debtBalance(position);
        return capacity > debt ? capacity - debt : 0;
    }

    function _creditCapacity(Position storage position) internal view returns (uint256) {
        uint256 collateralCapacity = (_valueInMUSD(position.normalizedCollateral) * maxLtvBps) / BASIS_POINTS;
        return position.creditLimit < collateralCapacity ? position.creditLimit : collateralCapacity;
    }

    function _debtBalance(Position storage position) internal view returns (uint256) {
        return position.principalDebt + _previewAccruedInterest(position);
    }

    function _collateralRatioBps(Position storage position) internal view returns (uint256) {
        uint256 debt = _debtBalance(position);
        if (debt == 0) {
            return type(uint256).max;
        }

        uint256 collateralValue = _valueInMUSD(position.normalizedCollateral);
        return (collateralValue * BASIS_POINTS) / debt;
    }

    function _healthFactor(Position storage position) internal view returns (uint256) {
        uint256 debt = _debtBalance(position);
        if (debt == 0) {
            return type(uint256).max;
        }

        return (_collateralRatioBps(position) * ACC_PRECISION) / liquidationThresholdBps;
    }

    function _isPositionHealthy(Position storage position) internal view returns (bool) {
        return _collateralRatioBps(position) >= liquidationThresholdBps;
    }

    function _totalSystemDebt() internal view returns (uint256) {
        return totalOutstandingPrincipal + totalAccruedInterestOutstanding;
    }

    function _projectedTotalCollateralRatioBps(uint256 additionalDebt) internal view returns (uint256) {
        uint256 projectedDebt = _totalSystemDebt() + additionalDebt;
        if (projectedDebt == 0) {
            return type(uint256).max;
        }
        return (totalValueLocked() * BASIS_POINTS) / projectedDebt;
    }

    function _normalizeWrapped(uint256 amount) internal view returns (uint256) {
        if (amount == 0) {
            return 0;
        }
        return amount * wrappedBtcScale;
    }

    function _valueInMUSD(uint256 normalizedCollateral) internal view returns (uint256) {
        if (normalizedCollateral == 0) {
            return 0;
        }
        (uint256 btcPriceE18, ) = btcPriceOracle.latestPriceE18();
        require(btcPriceE18 > 0, "BlockCoopVault: invalid oracle price");
        return (normalizedCollateral * btcPriceE18) / ACC_PRECISION;
    }

    function _isVerifiedMember(address account) internal view returns (bool) {
        return passportRegistry.isRegistered(account);
    }

    function _hasJoinedCoop(address account) internal view returns (bool) {
        return coopJoinedAt[account] != 0;
    }
}
