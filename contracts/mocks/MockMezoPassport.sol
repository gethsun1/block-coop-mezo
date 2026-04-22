// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {IMezoPassport} from "../interfaces/IMezoPassport.sol";

contract MockMezoPassport is IMezoPassport {
    mapping(address => bool) private verified;
    mapping(address => bool) private members;
    mapping(address => bytes32) private ids;

    function setStatus(address account, bool isVerified_, bool isMember_, bytes32 mezoId_) external {
        verified[account] = isVerified_;
        members[account] = isMember_;
        ids[account] = mezoId_;

        if (isVerified_) {
            emit MemberVerified(account, mezoId_);
        }
        emit MembershipStatusUpdated(account, isMember_);
    }

    function isVerified(address account) external view returns (bool) {
        return verified[account];
    }

    function isMember(address account) external view returns (bool) {
        return members[account];
    }

    function mezoIdOf(address account) external view returns (bytes32) {
        return ids[account];
    }
}

