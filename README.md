
---

# # BlockCoop Mezo: The Bitcoin-Native Sacco

**BlockCoop Mezo** is a decentralized savings and credit cooperative (Sacco) protocol built natively on the **Mezo Network**. It transforms static Bitcoin holdings into productive communal capital, offering members low-interest, self-custodial credit at a fixed **1.0% APR**.

By combining the trust-minimized security of Bitcoin with the collaborative power of the Sacco model, BlockCoop Mezo enables inclusive financial growth without requiring users to ever sell their BTC.

---

## ## 🏗 System Architecture

```mermaid
graph TD
    subgraph "Retail Layer (Mombasa)"
        A[Flutter Mobile Member App] -->|Deposit BTC / Borrow MUSD| B[BlockCoop Vault]
    end

    subgraph "Operations Layer (Nairobi)"
        C[Flutter Web Admin Portal] -->|Approve Credit / Monitor Risk| B
        C -->|Vercel Hosted| D[Global Managers]
    end

    subgraph "Mezo Protocol (EVM Layer)"
        B -->|1% Fixed Rate| E[MUSD Stablecoin]
        B -->|Identity Check| F[Mezo Passport]
        B -->|Yield Routing| G[Reserve Fund]
        B -->|Price Feeds| H[BTC Oracle]
    end

    subgraph "Analytics Layer"
        I[Goldsky Subgraph] -->|Real-time Events| C
        I -->|Savings Analytics| A
    end

    E -.->|Collateralized By| B
    G -.->|Liquidation Insurance| B
```

---

## ## 🌟 Key Features

### **For Members (Mobile Retail Persona)**
* **Invisible Banking:** A simplified "Member-First" UI focused on "Instant Funds" rather than complex DeFi jargon.
* **The Savings Heart:** A real-time calculator showing interest saved vs. traditional bank benchmarks (18% APR).
* **Self-Custodial Credit:** Borrow MUSD against native BTC while retaining full exposure to Bitcoin's upside.
* **Mezo Passport Integration:** Automatic verification of on-chain identity for instant "Member" status.

### **For Managers (Web Operations Persona)**
* **Institutional Dashboard:** High-density terminal for monitoring protocol health and community credit.
* **Recovery Mode Logic:** Automatic system-wide alerts and borrowing restrictions when the Total Collateral Ratio (TCR) falls below 150%.
* **Communal Risk Management:** Direct governor tools to approve member credit limits and manage the **Reserve Fund**.
* **Reserve Auto-Defense:** A social safety net logic that uses pooled interest to prevent member liquidations during high volatility.

---

## ## 🛡 Protocol Rigor & Security

* **Gas Compensation Buffer:** Implements a mandatory 200 MUSD 'Liquidation Reserve' per borrow, native to Mezo’s architectural requirements.
* **Oracle Circuit Breaker:** Enforces strict staleness checks on BTC price feeds to prevent mispricing during network congestion.
* **Passport Resilience:** Decoupled logic allows members to repay debt and add collateral even if their Passport expires, preventing "position hostage" scenarios.
* **Reentrancy Posture:** Strict `nonReentrant` guards on all asset-moving endpoints with a modular, audited-style internal call structure.

---

## ## 🛠 Tech Stack

* **Blockchain:** Mezo Testnet (Bitcoin-native EVM).
* **Smart Contracts:** Solidity (Hardhat/Foundry).
* **Indexing:** Goldsky (Real-time Sacco analytics).
* **Frontend:** Flutter (Single codebase, Dual-target for iOS/Android & Web).
* **Infrastructure:** Spectrum (RPC) & Vercel (Production Web Hosting).

---

## ## 🚀 Quick Start

### **1. Smart Contract Development**
```bash
# Install dependencies
npm install

# Run local test suite (12/12 passing)
npm test

# Deploy to Mezo Testnet
npm run deploy:mezo
```

### **2. Frontend Dual-Build**
The project uses platform-routing in `main.dart` to determine the persona:

**Mobile (Member App):**
```bash
cd mobile
flutter run
```

**Web (Admin Portal):**
```bash
cd mobile
flutter build web --release
```

---

## ## 🌍 The "Bank on Bitcoin" Impact

BlockCoop Mezo solves the **"Lazy Bitcoin"** problem. In emerging markets where bank interest rates can exceed 20%, BlockCoop provides a revolutionary alternative:

1.  **Community Health:** Interest paid by members doesn't leave the ecosystem; it funds the **Reserve Fund** to protect the community.
2.  **Productive Capital:** Every SATOSHI deposited into the vault becomes the backbone of a new MUSD credit line for real-world commerce.
3.  **Financial Sovereignty:** No credit checks, no banker hours—just programmable, cooperative Bitcoin banking.

---

**Developed with 🧡 for the Mezo Hackathon 2026.**
**By Gethsun Misesi (Quantum Quasar)**

---

