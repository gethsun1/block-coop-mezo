# Goldsky Deployment

1. Install dependencies:
   `npm install -g @graphprotocol/graph-cli @goldsky/cli`
2. Authenticate:
   `goldsky login`
3. Replace placeholder addresses in `subgraph.yaml` with deployed Mezo Testnet addresses.
4. Generate types and build:
   `graph codegen`
   `graph build`
5. Deploy to Goldsky using the Mezo Testnet slug documented by Mezo:
   `goldsky subgraph deploy blockcoop-mezo/1.0.0 --path .`
6. Confirm sync:
   `goldsky subgraph status blockcoop-mezo`

Indexed metrics:
- TVL from `BlockCoopVault.totalValueLocked()`
- cumulative MUSD issuance from `totalMUSDMinted()`
- per-member debt state from `getPosition()`
- reserve balance from `ReserveFund.availableReserves()`

