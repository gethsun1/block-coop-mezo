// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

interface IMezoPassport {
    event MemberVerified(address indexed account, bytes32 indexed mezoId);
    event MembershipStatusUpdated(address indexed account, bool isActive);

    function isVerified(address account) external view returns (bool);

    function isMember(address account) external view returns (bool);

    function mezoIdOf(address account) external view returns (bytes32);
}

