// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

import {IMezoPassport} from "./interfaces/IMezoPassport.sol";
import {IPassport} from "./interfaces/IPassport.sol";

contract PassportRegistry is Ownable2Step, IMezoPassport, IPassport {
    struct PassportRecord {
        bool registered;
        bool verified;
        bool member;
        bytes32 mezoId;
    }

    mapping(address => PassportRecord) private records;

    constructor(address owner_) Ownable(owner_) {}

    function setStatus(
        address account,
        bool registered_,
        bool verified_,
        bool member_,
        bytes32 mezoId_
    ) external onlyOwner {
        _setStatus(account, registered_, verified_, member_, mezoId_);
    }

    function batchSetStatus(
        address[] calldata accounts,
        bool[] calldata registered_,
        bool[] calldata verified_,
        bool[] calldata member_,
        bytes32[] calldata mezoIds
    ) external onlyOwner {
        uint256 length = accounts.length;
        require(length > 0, "PassportRegistry: empty batch");
        require(
            length == registered_.length &&
                length == verified_.length &&
                length == member_.length &&
                length == mezoIds.length,
            "PassportRegistry: batch length mismatch"
        );

        for (uint256 i = 0; i < length; ++i) {
            _setStatus(accounts[i], registered_[i], verified_[i], member_[i], mezoIds[i]);
        }
    }

    function isRegistered(address account) external view returns (bool) {
        return records[account].registered;
    }

    function isVerified(address account) external view returns (bool) {
        return records[account].verified;
    }

    function isMember(address account) external view returns (bool) {
        return records[account].member;
    }

    function mezoIdOf(address account) external view returns (bytes32) {
        return records[account].mezoId;
    }

    function _setStatus(
        address account,
        bool registered_,
        bool verified_,
        bool member_,
        bytes32 mezoId_
    ) internal {
        require(account != address(0), "PassportRegistry: zero account");

        PassportRecord storage record = records[account];
        bool wasVerified = record.verified;
        bool wasMember = record.member;
        bytes32 previousMezoId = record.mezoId;

        record.registered = registered_;
        record.verified = verified_;
        record.member = member_;
        record.mezoId = mezoId_;

        if (verified_ && (!wasVerified || previousMezoId != mezoId_)) {
            emit MemberVerified(account, mezoId_);
        }

        if (wasMember != member_) {
            emit MembershipStatusUpdated(account, member_);
        }
    }
}
