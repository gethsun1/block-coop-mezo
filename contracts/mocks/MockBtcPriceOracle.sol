// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {IBtcPriceOracle} from "../interfaces/IBtcPriceOracle.sol";

contract MockBtcPriceOracle is IBtcPriceOracle {
    uint256 private price;
    uint256 private updatedAt;

    function setPrice(uint256 newPrice) external {
        price = newPrice;
        updatedAt = block.timestamp;
    }

    function latestPriceE18() external view returns (uint256 priceE18, uint256 updatedAt_) {
        return (price, updatedAt);
    }
}

