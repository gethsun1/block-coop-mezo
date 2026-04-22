// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

import {IMUSD} from "../interfaces/IMUSD.sol";

contract MockMUSD is ERC20, IMUSD {
    mapping(address => DebtSnapshot) private snapshots;
    uint256 private issuedDebt;

    struct DebtSnapshot {
        uint256 principalDebt;
        uint256 accruedInterest;
        uint256 lastUpdatedAt;
    }

    constructor() ERC20("Mock Mezo USD", "mMUSD") {}

    function mint(address account, uint256 amount) external {
        _mint(account, amount);
        issuedDebt += amount;
        emit MUSDMinted(msg.sender, account, amount);
    }

    function burn(address account, uint256 amount) external {
        _burn(account, amount);
        if (issuedDebt >= amount) {
            issuedDebt -= amount;
        } else {
            issuedDebt = 0;
        }
        emit MUSDBurned(msg.sender, account, amount);
    }

    function repay(address borrower, uint256 principalAmount, uint256 interestAmount) external {
        DebtSnapshot storage snapshot = snapshots[borrower];
        snapshot.principalDebt = principalAmount;
        snapshot.accruedInterest = interestAmount;
        snapshot.lastUpdatedAt = block.timestamp;

        emit MUSDRepaid(msg.sender, borrower, principalAmount, interestAmount);
        emit DebtSnapshotUpdated(
            borrower,
            snapshot.principalDebt,
            snapshot.accruedInterest,
            snapshot.lastUpdatedAt
        );
    }

    function debtOf(
        address borrower
    ) external view returns (uint256 principalDebt, uint256 accruedInterest, uint256 lastUpdatedAt) {
        DebtSnapshot storage snapshot = snapshots[borrower];
        return (snapshot.principalDebt, snapshot.accruedInterest, snapshot.lastUpdatedAt);
    }

    function totalDebtIssued() external view returns (uint256) {
        return issuedDebt;
    }
}

