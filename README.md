# BlockCoop Mezo

BlockCoop Mezo is a decentralized cooperative lending protocol for the Mezo hackathon "Bank on Bitcoin" track. The repo contains:

- a lean Solidity architecture for pooled BTC/WBTC collateral
- MUSD-based credit issuance with a fixed 1% debt model
- Mezo Passport-gated membership access
- a reserve fund for cooperative insurance
- lightweight DAO approvals for member credit lines
- Goldsky indexing scaffolding
- Tenderly simulation scripts
- Flutter mobile architecture and UX documentation

## Contracts

- [contracts/BlockCoopVault.sol](./contracts/BlockCoopVault.sol)
- [contracts/ReserveFund.sol](./contracts/ReserveFund.sol)
- [contracts/CoopGovernor.sol](./contracts/CoopGovernor.sol)
- [contracts/interfaces](./contracts/interfaces)

## Docs

- [docs/architecture.md](./docs/architecture.md)
- [docs/passport-integration.md](./docs/passport-integration.md)
- [docs/mobile-architecture.md](./docs/mobile-architecture.md)
- [docs/mobile-ux.md](./docs/mobile-ux.md)

## Quick Start

```bash
npm install
npx hardhat compile
```

For Mezo Testnet deployment, set `SPECTRUM_MEZO_TESTNET_RPC` to your Spectrum endpoint or let it fall back to the public testnet RPC.
