# BlockCoop Mezo Architecture

## Text Diagram

```text
Verified Member
  |
  | Mezo Passport onboarding / wallet session
  v
Flutter Mobile + Web App
  |
  | Spectrum RPC (primary) -> Mezo Testnet (chainId 31611)
  | Goldsky GraphQL -> realtime coop analytics
  | Tenderly -> simulations, traces, alerting
  v
CoopGovernor ---------------------> ReserveFund
  |                                   ^
  | approves credit lines             |
  v                                   | reserve share of interest
BlockCoopVault -----------------------+
  |
  | pooled BTC (native) + WBTC collateral
  | mints / burns MUSD
  v
MUSD
```

## Contract Responsibilities

### `BlockCoopVault`

- Main cooperative vault for native BTC on Mezo and ERC-20 WBTC.
- Tracks pooled collateral, member shares, debt, claimable yield, and coop-approved credit limits.
- Mints MUSD on borrow and burns principal on repay.
- Accrues a fixed 1% annual rate using simple time-based interest.
- Routes part of repaid interest to `ReserveFund` and the rest to depositor yield.
- Restricts member actions through Mezo Passport verification.

### `ReserveFund`

- Holds protocol insurance reserves in MUSD.
- Accepts yield contributions from the vault.
- Covers principal write-offs after governance action.
- Allows governance-controlled withdrawals for emergency coop actions.

### `CoopGovernor`

- Lightweight one-member-one-vote governance.
- Verified active members can create proposals and vote.
- Specialized flow for credit-line approvals through `createCreditLimitProposal`.
- Generic execution path for treasury, reserve, or config actions without OpenZeppelin Governor overhead.

### `IMezoPassport` adapter

- Onchain abstraction for verified-member checks.
- Keeps the contracts decoupled from frontend wallet-session details.
- In production, this should wrap whichever Mezo Passport attestation or membership registry the team exposes.

## Data Flow

### Deposit -> Mint -> Borrow -> Repay -> Yield

1. Member connects with Mezo Passport and passes membership checks.
2. Member deposits native BTC on Mezo or WBTC into `BlockCoopVault`.
3. Vault mints internal shares representing the member’s pooled ownership.
4. Member submits a credit-line request; `CoopGovernor` approves a limit by proposal.
5. Borrow call checks:
   member verified,
   governance-approved credit limit,
   oracle-backed collateral capacity,
   fixed-rate debt state.
6. Vault mints MUSD to the member.
7. On repayment:
   principal is burned,
   accrued interest is split,
   reserve share goes to `ReserveFund`,
   remaining yield is distributed to depositors via `accYieldPerShare`.
8. Members claim accumulated MUSD yield without disturbing principal accounting.

## Storage Pattern

- Per-member data is stored in a single `Position` struct to minimize scattered reads.
- Yield distribution uses an accumulator model (`accYieldPerShare` + `rewardDebt`) for scalable rewards.
- Global protocol metrics are stored once on the vault for direct dashboard reads and subgraph indexing.
- WBTC balances are normalized to 18 decimals so native BTC and wrapped BTC can share one collateral accounting unit.

## Upgrade Strategy

- Hackathon MVP recommendation: keep core contracts immutable after deployment and upgrade by governed migration, not proxy complexity.
- If post-hackathon iteration speed matters, only the adapter surfaces should become upgradeable:
  `IMezoPassport` adapter,
  oracle adapter,
  frontend configuration.
- This keeps the debt ledger and reserve accounting stable while still allowing ecosystem integrations to evolve.

## Security Posture

- `ReentrancyGuard` on all asset-moving entrypoints.
- CEI ordering before external reserve and token interactions.
- Tight role boundaries:
  owner for bootstrap config,
  governor for credit approvals and write-offs,
  verified members for deposits, borrowing, and claims.
- Reserve depletion and default coverage are isolated from normal member flows.

