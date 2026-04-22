// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

interface IMUSD is IERC20 {
    event MUSDMinted(address indexed caller, address indexed account, uint256 amount);
    event MUSDBurned(address indexed caller, address indexed account, uint256 amount);
    event MUSDRepaid(
        address indexed caller,
        address indexed borrower,
        uint256 principalPaid,
        uint256 interestPaid
    );
    event DebtSnapshotUpdated(
        address indexed borrower,
        uint256 principalDebt,
        uint256 accruedInterest,
        uint256 updatedAt
    );

    function mint(address account, uint256 amount) external;

    function burn(address account, uint256 amount) external;

    function repay(address borrower, uint256 principalAmount, uint256 interestAmount) external;

    function debtOf(
        address borrower
    ) external view returns (uint256 principalDebt, uint256 accruedInterest, uint256 lastUpdatedAt);

    function totalDebtIssued() external view returns (uint256);
}

