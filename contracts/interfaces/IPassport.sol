// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

interface IPassport {
    function isRegistered(address account) external view returns (bool);
}
