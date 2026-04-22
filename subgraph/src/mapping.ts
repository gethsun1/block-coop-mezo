import { Address, BigInt, Bytes } from "@graphprotocol/graph-ts";

import {
  BlockCoopVault,
  Borrowed,
  CollateralWithdrawn,
  CreditLimitUpdated,
  DefaultCovered,
  NativeDeposited,
  Repaid,
  ReserveContributionAllocated,
  WrappedDeposited,
  YieldClaimed
} from "../generated/BlockCoopVault/BlockCoopVault";
import {
  LossCovered,
  ReserveFund,
  ReserveWithdrawn,
  YieldDeposited
} from "../generated/ReserveFund/ReserveFund";
import {
  CoopGovernor,
  ProposalCreated,
  ProposalExecuted,
  VoteCast
} from "../generated/CoopGovernor/CoopGovernor";
import { DebtEvent, Member, Proposal, ProtocolMetric, ReserveEvent } from "../generated/schema";

function protocol(): ProtocolMetric {
  let entity = ProtocolMetric.load("protocol");
  if (entity == null) {
    entity = new ProtocolMetric("protocol");
    entity.totalValueLocked = BigInt.zero();
    entity.totalPrincipalBorrowed = BigInt.zero();
    entity.totalMUSDMinted = BigInt.zero();
    entity.totalInterestCollected = BigInt.zero();
    entity.totalReserveAllocated = BigInt.zero();
    entity.reserveBalance = BigInt.zero();
    entity.updatedAt = BigInt.zero();
    entity.updatedBlock = BigInt.zero();
  }
  return entity;
}

function member(id: Address): Member {
  let entity = Member.load(id.toHexString());
  if (entity == null) {
    entity = new Member(id.toHexString());
    entity.shares = BigInt.zero();
    entity.nativeCollateral = BigInt.zero();
    entity.wrappedCollateral = BigInt.zero();
    entity.normalizedCollateral = BigInt.zero();
    entity.creditLimit = BigInt.zero();
    entity.principalDebt = BigInt.zero();
    entity.accruedInterest = BigInt.zero();
    entity.pendingYield = BigInt.zero();
    entity.availableCredit = BigInt.zero();
    entity.updatedAt = BigInt.zero();
  }
  return entity;
}

function syncProtocol(vaultAddress: Address, blockNumber: BigInt, timestamp: BigInt): void {
  let vault = BlockCoopVault.bind(vaultAddress);
  let entity = protocol();
  entity.totalValueLocked = vault.totalValueLocked();
  entity.totalPrincipalBorrowed = vault.totalOutstandingPrincipal();
  entity.totalMUSDMinted = vault.totalMUSDMinted();
  entity.totalInterestCollected = vault.totalInterestCollected();
  entity.totalReserveAllocated = vault.totalReserveAllocated();
  entity.updatedAt = timestamp;
  entity.updatedBlock = blockNumber;
  entity.save();
}

function syncMember(vaultAddress: Address, memberAddress: Address, timestamp: BigInt): void {
  let vault = BlockCoopVault.bind(vaultAddress);
  let state = vault.getPosition(memberAddress);
  let entity = member(memberAddress);
  entity.shares = state.shares;
  entity.nativeCollateral = state.nativeCollateral;
  entity.wrappedCollateral = state.wrappedCollateral;
  entity.normalizedCollateral = state.normalizedCollateral;
  entity.creditLimit = state.creditLimit;
  entity.principalDebt = state.principalDebt;
  entity.accruedInterest = state.accruedInterest;
  entity.pendingYield = state.pendingYield;
  entity.availableCredit = state.availableCredit;
  entity.updatedAt = timestamp;
  entity.save();
}

function saveDebtEvent(
  id: string,
  memberAddress: Address,
  eventType: string,
  amount: BigInt,
  principalPaid: BigInt,
  interestPaid: BigInt,
  fixedRateBps: BigInt | null,
  reserveContribution: BigInt | null,
  blockNumber: BigInt,
  timestamp: BigInt,
  txHash: Bytes
): void {
  let entity = new DebtEvent(id);
  entity.member = memberAddress.toHexString();
  entity.eventType = eventType;
  entity.amount = amount;
  entity.principalPaid = principalPaid;
  entity.interestPaid = interestPaid;
  entity.fixedRateBps = fixedRateBps;
  entity.reserveContribution = reserveContribution;
  entity.blockNumber = blockNumber;
  entity.timestamp = timestamp;
  entity.txHash = txHash;
  entity.save();
}

function saveReserveEvent(
  id: string,
  eventType: string,
  amount: BigInt,
  recipient: Address | null,
  timestamp: BigInt,
  txHash: Bytes
): void {
  let entity = new ReserveEvent(id);
  entity.eventType = eventType;
  entity.amount = amount;
  entity.recipient = recipient;
  entity.timestamp = timestamp;
  entity.txHash = txHash;
  entity.save();
}

export function handleNativeDeposited(event: NativeDeposited): void {
  syncProtocol(event.address, event.block.number, event.block.timestamp);
  syncMember(event.address, event.params.member, event.block.timestamp);
}

export function handleWrappedDeposited(event: WrappedDeposited): void {
  syncProtocol(event.address, event.block.number, event.block.timestamp);
  syncMember(event.address, event.params.member, event.block.timestamp);
}

export function handleCollateralWithdrawn(event: CollateralWithdrawn): void {
  syncProtocol(event.address, event.block.number, event.block.timestamp);
  syncMember(event.address, event.params.member, event.block.timestamp);
}

export function handleCreditLimitUpdated(event: CreditLimitUpdated): void {
  syncProtocol(event.address, event.block.number, event.block.timestamp);
  syncMember(event.address, event.params.member, event.block.timestamp);
}

export function handleBorrowed(event: Borrowed): void {
  syncProtocol(event.address, event.block.number, event.block.timestamp);
  syncMember(event.address, event.params.member, event.block.timestamp);
  saveDebtEvent(
    event.transaction.hash.toHexString() + "-" + event.logIndex.toString(),
    event.params.member,
    "BORROW",
    event.params.amount,
    BigInt.zero(),
    BigInt.zero(),
    event.params.fixedRateBps,
    null,
    event.block.number,
    event.block.timestamp,
    event.transaction.hash
  );
}

export function handleRepaid(event: Repaid): void {
  syncProtocol(event.address, event.block.number, event.block.timestamp);
  syncMember(event.address, event.params.member, event.block.timestamp);
  saveDebtEvent(
    event.transaction.hash.toHexString() + "-" + event.logIndex.toString(),
    event.params.member,
    "REPAY",
    event.params.amount,
    event.params.principalPaid,
    event.params.interestPaid,
    null,
    null,
    event.block.number,
    event.block.timestamp,
    event.transaction.hash
  );
}

export function handleYieldClaimed(event: YieldClaimed): void {
  syncProtocol(event.address, event.block.number, event.block.timestamp);
  syncMember(event.address, event.params.member, event.block.timestamp);
}

export function handleReserveContributionAllocated(event: ReserveContributionAllocated): void {
  syncProtocol(event.address, event.block.number, event.block.timestamp);
  syncMember(event.address, event.params.member, event.block.timestamp);
  saveDebtEvent(
    event.transaction.hash.toHexString() + "-" + event.logIndex.toString(),
    event.params.member,
    "RESERVE_ALLOCATION",
    event.params.amount,
    BigInt.zero(),
    BigInt.zero(),
    null,
    event.params.amount,
    event.block.number,
    event.block.timestamp,
    event.transaction.hash
  );
}

export function handleDefaultCovered(event: DefaultCovered): void {
  syncProtocol(event.address, event.block.number, event.block.timestamp);
  syncMember(event.address, event.params.member, event.block.timestamp);
}

export function handleYieldDeposited(event: YieldDeposited): void {
  let reserve = ReserveFund.bind(event.address);
  let entity = protocol();
  entity.reserveBalance = reserve.availableReserves();
  entity.updatedAt = event.block.timestamp;
  entity.updatedBlock = event.block.number;
  entity.save();

  saveReserveEvent(
    event.transaction.hash.toHexString() + "-" + event.logIndex.toString(),
    "YIELD_DEPOSIT",
    event.params.amount,
    null,
    event.block.timestamp,
    event.transaction.hash
  );
}

export function handleLossCovered(event: LossCovered): void {
  let reserve = ReserveFund.bind(event.address);
  let entity = protocol();
  entity.reserveBalance = reserve.availableReserves();
  entity.updatedAt = event.block.timestamp;
  entity.updatedBlock = event.block.number;
  entity.save();

  saveReserveEvent(
    event.transaction.hash.toHexString() + "-" + event.logIndex.toString(),
    "LOSS_COVERED",
    event.params.amount,
    event.params.recipient,
    event.block.timestamp,
    event.transaction.hash
  );
}

export function handleReserveWithdrawn(event: ReserveWithdrawn): void {
  let reserve = ReserveFund.bind(event.address);
  let entity = protocol();
  entity.reserveBalance = reserve.availableReserves();
  entity.updatedAt = event.block.timestamp;
  entity.updatedBlock = event.block.number;
  entity.save();

  saveReserveEvent(
    event.transaction.hash.toHexString() + "-" + event.logIndex.toString(),
    "GOVERNANCE_WITHDRAW",
    event.params.amount,
    event.params.recipient,
    event.block.timestamp,
    event.transaction.hash
  );
}

export function handleProposalCreated(event: ProposalCreated): void {
  let governor = CoopGovernor.bind(event.address);
  let state = governor.getProposal(event.params.proposalId);

  let entity = new Proposal(event.params.proposalId.toString());
  entity.proposer = event.params.proposer;
  entity.target = event.params.target;
  entity.value = event.params.value;
  entity.kind = event.params.kind.toI32() == 0 ? "GENERIC_CALL" : "CREDIT_LIMIT";
  entity.startTime = event.params.startTime;
  entity.endTime = event.params.endTime;
  entity.forVotes = BigInt.fromI32(state.forVotes);
  entity.againstVotes = BigInt.fromI32(state.againstVotes);
  entity.executed = state.executed;
  entity.description = event.params.description;
  entity.save();
}

export function handleVoteCast(event: VoteCast): void {
  let governor = CoopGovernor.bind(event.address);
  let state = governor.getProposal(event.params.proposalId);
  let entity = Proposal.load(event.params.proposalId.toString());
  if (entity == null) {
    return;
  }
  entity.forVotes = BigInt.fromI32(state.forVotes);
  entity.againstVotes = BigInt.fromI32(state.againstVotes);
  entity.executed = state.executed;
  entity.save();
}

export function handleProposalExecuted(event: ProposalExecuted): void {
  let governor = CoopGovernor.bind(event.address);
  let state = governor.getProposal(event.params.proposalId);
  let entity = Proposal.load(event.params.proposalId.toString());
  if (entity == null) {
    return;
  }
  entity.forVotes = BigInt.fromI32(state.forVotes);
  entity.againstVotes = BigInt.fromI32(state.againstVotes);
  entity.executed = state.executed;
  entity.save();
}
