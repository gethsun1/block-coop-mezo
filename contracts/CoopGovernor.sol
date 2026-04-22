// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

import {IMezoPassport} from "./interfaces/IMezoPassport.sol";
import {IVault} from "./interfaces/IVault.sol";

contract CoopGovernor is Ownable2Step, ReentrancyGuard {
    enum ProposalKind {
        GenericCall,
        CreditLimit
    }

    struct Proposal {
        ProposalKind kind;
        address proposer;
        address target;
        uint256 value;
        uint64 startTime;
        uint64 endTime;
        uint32 forVotes;
        uint32 againstVotes;
        bool executed;
        string description;
        bytes callData;
    }

    IMezoPassport public passport;
    IVault public vault;

    uint64 public votingDelay;
    uint64 public votingPeriod;
    uint32 public quorumVotes;

    uint256 public proposalCount;

    mapping(uint256 => Proposal) private proposals;
    mapping(uint256 => mapping(address => bool)) public hasVoted;

    event ProposalCreated(
        uint256 indexed proposalId,
        ProposalKind indexed kind,
        address indexed proposer,
        address target,
        uint256 value,
        uint256 startTime,
        uint256 endTime,
        string description
    );
    event VoteCast(uint256 indexed proposalId, address indexed voter, bool support);
    event ProposalExecuted(uint256 indexed proposalId, address indexed executor);
    event GovernanceConfigUpdated(uint64 votingDelay, uint64 votingPeriod, uint32 quorumVotes);
    event PassportUpdated(address indexed oldPassport, address indexed newPassport);
    event VaultUpdated(address indexed oldVault, address indexed newVault);

    modifier onlyVerifiedMember() {
        require(_canParticipate(msg.sender), "CoopGovernor: member not eligible");
        _;
    }

    constructor(address owner_, address passport_, address vault_) Ownable(owner_) {
        require(passport_ != address(0), "CoopGovernor: zero passport");
        require(vault_ != address(0), "CoopGovernor: zero vault");

        passport = IMezoPassport(passport_);
        vault = IVault(vault_);
        votingDelay = 0;
        votingPeriod = 3 days;
        quorumVotes = 3;
    }

    receive() external payable {}

    function setPassport(address newPassport) external onlyOwner {
        require(newPassport != address(0), "CoopGovernor: zero passport");
        emit PassportUpdated(address(passport), newPassport);
        passport = IMezoPassport(newPassport);
    }

    function setVault(address newVault) external onlyOwner {
        require(newVault != address(0), "CoopGovernor: zero vault");
        emit VaultUpdated(address(vault), newVault);
        vault = IVault(newVault);
    }

    function setGovernanceConfig(
        uint64 newVotingDelay,
        uint64 newVotingPeriod,
        uint32 newQuorumVotes
    ) external onlyOwner {
        require(newVotingPeriod >= 1 days, "CoopGovernor: voting period too short");
        require(newQuorumVotes > 0, "CoopGovernor: zero quorum");

        votingDelay = newVotingDelay;
        votingPeriod = newVotingPeriod;
        quorumVotes = newQuorumVotes;

        emit GovernanceConfigUpdated(newVotingDelay, newVotingPeriod, newQuorumVotes);
    }

    function createProposal(
        address target,
        uint256 value,
        bytes calldata callData,
        string calldata description
    ) external onlyVerifiedMember returns (uint256 proposalId) {
        require(target != address(0), "CoopGovernor: zero target");
        require(callData.length > 0, "CoopGovernor: empty calldata");

        proposalId = ++proposalCount;
        uint64 startTime = uint64(block.timestamp + votingDelay);
        uint64 endTime = startTime + votingPeriod;

        proposals[proposalId] = Proposal({
            kind: ProposalKind.GenericCall,
            proposer: msg.sender,
            target: target,
            value: value,
            startTime: startTime,
            endTime: endTime,
            forVotes: 0,
            againstVotes: 0,
            executed: false,
            description: description,
            callData: callData
        });

        emit ProposalCreated(
            proposalId,
            ProposalKind.GenericCall,
            msg.sender,
            target,
            value,
            startTime,
            endTime,
            description
        );
    }

    function createCreditLimitProposal(
        address borrower,
        uint256 newLimit,
        string calldata description
    ) external onlyVerifiedMember returns (uint256 proposalId) {
        require(passport.isVerified(borrower) && passport.isMember(borrower), "CoopGovernor: borrower not verified");

        bytes memory callData = abi.encodeCall(IVault.setCreditLimit, (borrower, newLimit));

        proposalId = ++proposalCount;
        uint64 startTime = uint64(block.timestamp + votingDelay);
        uint64 endTime = startTime + votingPeriod;

        proposals[proposalId] = Proposal({
            kind: ProposalKind.CreditLimit,
            proposer: msg.sender,
            target: address(vault),
            value: 0,
            startTime: startTime,
            endTime: endTime,
            forVotes: 0,
            againstVotes: 0,
            executed: false,
            description: description,
            callData: callData
        });

        emit ProposalCreated(
            proposalId,
            ProposalKind.CreditLimit,
            msg.sender,
            address(vault),
            0,
            startTime,
            endTime,
            description
        );
    }

    function vote(uint256 proposalId, bool support) external onlyVerifiedMember {
        Proposal storage proposal = proposals[proposalId];
        require(proposal.proposer != address(0), "CoopGovernor: unknown proposal");
        require(block.timestamp >= proposal.startTime, "CoopGovernor: voting not started");
        require(block.timestamp <= proposal.endTime, "CoopGovernor: voting closed");
        require(!hasVoted[proposalId][msg.sender], "CoopGovernor: already voted");

        hasVoted[proposalId][msg.sender] = true;
        if (support) {
            proposal.forVotes += 1;
        } else {
            proposal.againstVotes += 1;
        }

        emit VoteCast(proposalId, msg.sender, support);
    }

    function executeProposal(uint256 proposalId) external nonReentrant {
        Proposal storage proposal = proposals[proposalId];
        require(proposal.proposer != address(0), "CoopGovernor: unknown proposal");
        require(!proposal.executed, "CoopGovernor: already executed");
        require(block.timestamp > proposal.endTime, "CoopGovernor: voting active");
        require(proposal.forVotes >= quorumVotes, "CoopGovernor: quorum not met");
        require(proposal.forVotes > proposal.againstVotes, "CoopGovernor: proposal rejected");

        proposal.executed = true;

        (bool success, bytes memory returndata) = proposal.target.call{value: proposal.value}(proposal.callData);
        require(success, _revertMessage(returndata));

        emit ProposalExecuted(proposalId, msg.sender);
    }

    function getProposal(uint256 proposalId) external view returns (Proposal memory) {
        return proposals[proposalId];
    }

    function _canParticipate(address account) internal view returns (bool) {
        return passport.isVerified(account) && passport.isMember(account) && vault.isActiveMember(account);
    }

    function _revertMessage(bytes memory returndata) internal pure returns (string memory) {
        if (returndata.length < 68) {
            return "CoopGovernor: execution failed";
        }
        assembly {
            returndata := add(returndata, 0x04)
        }
        return abi.decode(returndata, (string));
    }
}
