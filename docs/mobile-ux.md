# BlockCoop Mobile UX

## UX Flow

1. User opens app and connects through Mezo Passport.
2. App resolves member status and shows onboarding gate if the passport is not verified.
3. Verified member lands on Dashboard with:
   credit available,
   outstanding MUSD debt,
   coop TVL,
   reserve safety badge,
   active proposals.
4. Borrow flow shows approved limit first, then amount entry, then impact preview.
5. Repay flow defaults to “repay interest first” messaging so users understand reserve/yield mechanics.
6. Governance screen highlights pending credit approvals and one-tap vote actions.

## Component Breakdown

### Dashboard

- `CreditLineCard`
- `DebtBalanceCard`
- `ReserveHealthCard`
- `TVLTrendChart`
- `ActiveProposalStrip`

### Borrow Screen

- `BorrowAmountInput`
- `AvailableCreditMeter`
- `CollateralHealthCard`
- `BorrowPreviewSheet`
- `SubmitBorrowButton`

### Repay Screen

- `RepayAmountInput`
- `DebtCompositionCard`
- `ReserveSplitRow`
- `RepayPreviewSheet`
- `SubmitRepayButton`

### Governance Screen

- `ProposalList`
- `ProposalVoteCard`
- `CreateCreditProposalSheet`

### Analytics Screen

- `ProtocolStatsGrid`
- `TVLAreaChart`
- `MintedMUSDChart`
- `ReserveBalanceChart`
- `DebtDistributionTable`

## UX Direction

- Banking-first visual language, not a trading terminal.
- Big numeric hierarchy for credit line and debt.
- Clear confidence markers:
  verified member,
  reserve healthy,
  borrow capacity remaining.
- Every transaction screen should explain the fixed 1% rate and the reserve-fund split in plain language.

