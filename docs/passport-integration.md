# Mezo Passport Integration

## Solidity Snippet

```solidity
modifier onlyVerifiedMember() {
    require(
        passport.isVerified(msg.sender) && passport.isMember(msg.sender),
        "BlockCoopVault: member not verified"
    );
    _;
}
```

## Example Usage In Vault

```solidity
function borrow(uint256 amount)
    external
    onlyVerifiedMember
    whenNotPaused
    nonReentrant
{
    // credit checks, interest accrual, MUSD mint
}
```

## Integration Note

The current Mezo docs position Passport as the official wallet connection layer for Mezo dApps. This repo models an onchain `IMezoPassport` adapter so borrowing logic can remain simple and testable while the app team maps Passport sessions or attestations into a verification registry.

