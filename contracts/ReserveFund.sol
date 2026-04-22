// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

import {IMUSD} from "./interfaces/IMUSD.sol";
import {IReserveFund} from "./interfaces/IReserveFund.sol";

contract ReserveFund is Ownable2Step, ReentrancyGuard, IReserveFund {
    using SafeERC20 for IERC20;

    IMUSD public immutable musd;
    address public vault;
    address public governor;

    uint256 public totalRecordedReserves;
    uint256 public totalCoveredLosses;
    uint256 public totalGovernanceWithdrawals;

    event VaultUpdated(address indexed oldVault, address indexed newVault);
    event GovernorUpdated(address indexed oldGovernor, address indexed newGovernor);

    modifier onlyVault() {
        require(msg.sender == vault, "ReserveFund: caller is not vault");
        _;
    }

    modifier onlyGovernor() {
        require(msg.sender == governor, "ReserveFund: caller is not governor");
        _;
    }

    constructor(address owner_, address musd_, address vault_, address governor_) Ownable(owner_) {
        require(musd_ != address(0), "ReserveFund: zero MUSD");
        require(vault_ != address(0), "ReserveFund: zero vault");
        require(governor_ != address(0), "ReserveFund: zero governor");

        musd = IMUSD(musd_);
        vault = vault_;
        governor = governor_;
    }

    function setVault(address newVault) external onlyOwner {
        require(newVault != address(0), "ReserveFund: zero vault");
        emit VaultUpdated(vault, newVault);
        vault = newVault;
    }

    function setGovernor(address newGovernor) external onlyOwner {
        require(newGovernor != address(0), "ReserveFund: zero governor");
        emit GovernorUpdated(governor, newGovernor);
        governor = newGovernor;
    }

    function depositFromVault(uint256 amount) external onlyVault nonReentrant {
        require(amount > 0, "ReserveFund: zero amount");
        IERC20(address(musd)).safeTransferFrom(msg.sender, address(this), amount);
        totalRecordedReserves += amount;
        emit YieldDeposited(msg.sender, amount);
    }

    function coverLoss(address recipient, uint256 amount) external onlyGovernor nonReentrant {
        require(recipient != address(0), "ReserveFund: zero recipient");
        require(amount > 0, "ReserveFund: zero amount");
        require(amount <= availableReserves(), "ReserveFund: insufficient reserves");

        totalRecordedReserves -= amount;
        totalCoveredLosses += amount;
        IERC20(address(musd)).safeTransfer(recipient, amount);
        emit LossCovered(recipient, amount);
    }

    function governanceWithdraw(address recipient, uint256 amount) external onlyGovernor nonReentrant {
        require(recipient != address(0), "ReserveFund: zero recipient");
        require(amount > 0, "ReserveFund: zero amount");
        require(amount <= availableReserves(), "ReserveFund: insufficient reserves");

        totalRecordedReserves -= amount;
        totalGovernanceWithdrawals += amount;
        IERC20(address(musd)).safeTransfer(recipient, amount);
        emit ReserveWithdrawn(recipient, amount);
    }

    function availableReserves() public view returns (uint256) {
        return IERC20(address(musd)).balanceOf(address(this));
    }
}
