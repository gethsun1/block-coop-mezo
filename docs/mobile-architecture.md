# Flutter Mobile-First Architecture

## Folder Structure

```text
lib/
  app/
    app.dart
    router.dart
    theme/
  core/
    config/
    errors/
    utils/
  data/
    clients/
      spectrum_rpc_client.dart
      goldsky_client.dart
      tenderly_client.dart
    models/
    repositories/
  features/
    auth/
      passport_connect/
    dashboard/
    borrow/
    repay/
    governance/
    analytics/
    wallet/
  state/
    app_session_controller.dart
    coop_metrics_controller.dart
    member_position_controller.dart
  widgets/
    cards/
    charts/
    forms/
    layout/
```

## State Management

- Recommended: `Riverpod` with `StateNotifier` or `AsyncNotifier`.
- Wallet/passport session state lives in `app_session_controller`.
- Chain reads come from Spectrum-backed repository classes.
- Goldsky powers dashboard and analytics screens to avoid expensive RPC polling.
- Mutations use direct RPC writes plus optimistic local refresh from Goldsky/Tenderly traces.

## Screen Breakdown

### Dashboard

- Credit line summary
- current debt
- reserve health
- coop TVL
- yield earned

### Borrow

- approved limit
- available credit
- health/LTV meter
- fixed 1% rate disclosure
- confirm borrow action

### Repay

- outstanding principal
- accrued interest
- reserve allocation preview
- repay full / repay partial actions

### Governance

- open proposals
- member vote status
- create credit-limit proposal
- executed proposal history

### Analytics

- TVL chart
- MUSD minted chart
- reserve balance trend
- member debt distribution

## Technical Notes

- Use Flutter for iOS/Android and Flutter Web for judges.
- Passport web/native wallet connect should sit behind a repository interface so the rest of the app stays platform-agnostic.
- Goldsky should be the default read path for dashboards; direct RPC should be reserved for user-specific, latest-state checks before signing.

