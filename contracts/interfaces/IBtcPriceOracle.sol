// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

interface IBtcPriceOracle {
    function latestPriceE18() external view returns (uint256 priceE18, uint256 updatedAt);
}

