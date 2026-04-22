// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

interface IReserveFund {
    event YieldDeposited(address indexed vault, uint256 amount);
    event LossCovered(address indexed recipient, uint256 amount);
    event ReserveWithdrawn(address indexed recipient, uint256 amount);

    function depositFromVault(uint256 amount) external;

    function coverLoss(address recipient, uint256 amount) external;

    function governanceWithdraw(address recipient, uint256 amount) external;

    function availableReserves() external view returns (uint256);
}

