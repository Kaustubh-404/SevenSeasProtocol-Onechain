<div align="center">
  <img src="./public/logo_high.png" alt="Seven Seas Protocol Logo" width="300" height="300">

  # 🏴‍☠️ Seven Seas Protocol

  **Conquer the Seven Seas on OneChain**

  *A fully on-chain naval strategy game where you command your ship, explore vast oceans, engage in epic battles, form powerful guilds, mint yield-bearing NFTs, and rise through the ranks in this immersive blockchain-powered maritime adventure—now running on OneChain’s Move-based, zero‑gas infrastructure!*[web:19][web:21][web:28]

  [![OneChain](https://img.shields.io/badge/OneChain-Move--based-blue)](https://onehackathon.com/)
  [![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
  [![Next.js 15](https://img.shields.io/badge/Next.js-15.3.2-black)](https://nextjs.org/)
</div>

---

## 🌊 Overview

**Seven Seas Protocol** is a fully on-chain naval strategy game that showcases **OneChain’s capabilities for high-performance GameFi and AI-powered applications on a Move-based, zero‑gas L1.**[web:19][web:21][web:28] Players become naval commanders, choosing between the disciplined Navy or rebellious Pirates, while engaging in strategic gameplay powered entirely by smart contracts on the OneChain testnet.

### 🎯 OneHack 3.0 Alignment

This project is built for **OneHack 3.0 – AI & GameFi Edition**, highlighting OneChain’s strengths for builders:

- ✅ **High-Performance GameFi**: Optimized for OneChain’s **zero gas mechanism and fast finality**, enabling 10‑second GPM cycles and frequent on-chain actions without UX friction[web:19][web:21]
- ✅ **RWA Integration**: Ship NFTs as yield-bearing assets (foundation for OneChain’s RWA and RealFi focus)[web:19][web:28]
- ✅ **DeFi Primitives**: ARMADA token with staking-like yield via Ship NFTs, Battle Pass economics, and Guild treasury accounting
- ✅ **Ecosystem Growth**: Social features (Guilds), competitive elements (Battle Pass), and NFT‑marketplace‑ready assets
- ✅ **User Experience**: Smooth gameplay with modern React/Next stack, social login, and gasless in‑game interactions on OneChain[web:19][web:21]

---

## ✨ Key Features

### 🎮 Core Gameplay
- **🏴‍☠️ Faction System**: Choose Navy ⚓ or Pirates 🏴‍☠️
- **⚔️ Strategic Combat**: Skill-based battles with transparent, on-chain damage calculations
- **🚢 Ship Upgrades**: Enhance attack, defense, speed, and crew capacity
- **🗺️ Ocean Exploration**: 100-location map with travel cooldowns
- **💰 Economic System**: Gold Per Minute (GPM), daily check-ins, crew management
- **🔧 Repair System**: Multiple repair options (free, gold, diamond)
- **🏆 Ranking System**: Global leaderboard with on-chain stats and rewards

### 🆕 Advanced Features

#### ⚓ **Guilds System**
- **Create & Join Guilds**: Form alliances with fellow Navy captains or pirates
- **Guild Treasury**: Shared resources funded from member victories
- **Dividend System**: Claim your share of guild earnings
- **Guild Wars**: Compete against other guilds (coming soon)
- **Leadership & Officers**: Hierarchical guild structure with roles

#### 🎖️ **Battle Pass**
- **Seasonal Progression**: Level up through gameplay
- **Free & Premium Tiers**: Basic rewards for all, enhanced rewards for premium
- **XP System**: Earn XP from battles, check-ins, upgrades, GPM claims
- **Reward Tiers**: Gold, diamonds, and ARMADA tokens
- **100 ARMADA Cost**: Premium upgrade using the in‑game token

#### 🚢 **Ship NFTs (RWA Foundation)**
- **Mint Ship NFTs**: Convert your ship into a tradeable NFT on OneChain
- **Yield-Bearing Assets**: Ships generate passive ARMADA token yield
- **APY Tiers**: 0.1% – 1.0% daily based on battle power
- **Staking System**: Stake ships for 2x yield multiplier
- **Ship Classes**: Sloop, Brigantine, Frigate, Man-of-War
- **Secondary Market Ready**: Tradeable NFTs with on-chain metadata, built for OneChain’s RWA narrative[web:19][web:28]

#### 💎 **ARMADA Token**
- **Fungible Utility Token**: Core game currency for rewards and sinks
- **Earn from Gameplay**: Win battles, complete Battle Pass, claim NFT yield
- **Staking-like Rewards**: Enhanced yield when Ship NFTs are staked
- **Premium Features**: Upgrade Battle Pass, cosmetics, and future governance hooks

#### 🎁 **Referral System**
- **Viral Growth Mechanics**: Invite friends and earn rewards
- **Auto-Generated Codes**: Each player gets unique code (e.g., REF_A3F2B1)
- **Two-Way Rewards**: Both referrer and new player benefit
- **Referrer Rewards**: +50 ARMADA + 1 Diamond per successful referral
- **New Player Bonus**: +100 ARMADA + 200 Gold + 1 Diamond
- **Social Sharing**: Easy sharing via Twitter, Telegram, and direct links
- **On-Chain Tracking**: All referrals stored on OneChain for transparency and anti-abuse

---

## 🛠️ Technology Stack

### 🎯 Frontend Technologies

- **[Next.js 15.3.2](https://nextjs.org/)** – React framework with App Router
- **[React 19](https://reactjs.org/)** – Concurrent React features
- **[TypeScript 5.8](https://www.typescriptlang.org/)** – End‑to‑end type safety
- **[Tailwind CSS 4.0](https://tailwindcss.com/)** – Utility-first styling
- **[Framer Motion](https://www.framer.com/motion/)** – Smooth UI animations
- **[PixiJS](https://pixijs.com/)** – High-performance 2D rendering for effects
- **[Sonner](https://sonner.emilkowal.ski/)** – Toast notifications

### ⛓️ Blockchain & Web3

- **[OneChain](https://onehackathon.com/)** – Move-based, zero‑gas L1 for AI & GameFi[web:19][web:21][web:28]
- **Move Smart Contracts** – Resource‑oriented game logic for ships, battles, guilds, and yields
- **OneChain Tooling** – CLI and SDK patterns inspired by Sui‑style Move workflows[web:21]
- **On-Chain Game Logic** – All core systems run on OneChain testnet

*(If your current implementation is still EVM‑based, you can adapt this section to mention the compatibility layer; the hackathon narrative is centered on Move + OneChain.)*

### 🔧 Development Tools

- **Node.js + pnpm** – Package and script management
- **ESLint** – Code linting and standards
- **Type-safe contract bindings / SDK** – Typed client APIs for Move modules

### 💳 Wallet Integration

- OneChain‑compatible wallets (browser and mobile)
- Social login / email-based onboarding layer for non‑crypto‑native users

---

## 📜 Smart Contracts (OneChain Testnet)

All core game logic is implemented as **Move modules on the OneChain testnet**, leveraging its low-latency and zero‑gas design.[web:19][web:21]

| Module / Contract | Purpose |
|-------------------|---------|
| **SevenSeasGame** | Main game logic + referrals + PvP |
| **ArmadaToken**   | Fungible utility token logic |
| **GuildModule**   | Guilds, membership, treasury, dividends |
| **BattlePass**    | Seasonal progression, rewards, tiers |
| **ShipNFT**       | Yield-bearing Ship NFTs and staking |

**Network Details (OneChain Testnet):**
- Chain: **OneChain Testnet** (Move-based, fork-of-Sui architecture)[web:21]
- Fees: **Zero Gas Mechanism** – users can transact without holding native tokens[web:19]
- Explorer / RPC: Use latest endpoints from OneChain’s official docs / hackathon resources.

*(Replace with actual module IDs and explorer links once deployed.)*

---

## 🎮 Game Mechanics

### 🏗️ Account Creation
- Choose ship name (up to 12 characters)
- Select faction: Navy ⚓ or Pirates 🏴‍☠️
- Pick starting location (0–100 on the map)
- Begin with basic stats and 100 gold

### ⚔️ Combat System
- **Strategic Battles**: Attack vs Defense calculations on-chain
- **Ship Destruction**: 0 HP ships auto‑teleport to the nearest port
- **Safe Zones**: Ports (25, 55, 89) are safe and cannot be attacked
- **Loot System**: Winners steal gold based on crew size and ship stats
- **Faction Warfare**: Pirates can attack anyone (including pirates), Navy can only attack Pirates

### 🚢 Ship Management
- **Upgrades**: Attack, Defense, Speed, Max HP, Max Crew, GPM
- **Exponential Pricing**: 1.5x multiplier per purchase for long-term sinks
- **Crew Hiring**: 10 gold per crew member at ports
- **Repair Options**:
  - **Free**: Time-based (30 min per 25 maxHP)
  - **Gold**: Faster (5 min per 25 maxHP)
  - **Diamond**: Instant repair

### 💰 Economic Features
- **Daily Check-ins**: Earn gold + XP with streak bonuses
- **Gold Per Minute (GPM)**: Passive income with 10‑second claim cycles enabled by zero‑gas operations on OneChain[web:19]
- **Diamond Purchases**: Premium currency via the native OneChain ecosystem token (e.g., OCT)[web:21]
- **Revenue Sharing**: Top 3 players receive a share of diamond purchase revenue

### ⚓ Guild Features
- **Create Guild**: 500 gold cost
- **Join Existing**: Free to join open guilds
- **Guild Treasury**: 10% of member battle loot streamed into guild treasury
- **Dividends**: Members claim proportional share based on contribution
- **Guild Levels**: Activity-based progression system

### 🎖️ Battle Pass Progression
- **XP Sources**:
  - Battle wins: 10 XP
  - Daily check-ins: 5 XP
  - GPM claims: 1 XP
  - Ship upgrades: 3 XP
- **Levels**: 100 levels per season
- **Rewards Per Level**: Gold, Diamonds, ARMADA tokens
- **Premium Benefits**: 2x rewards, exclusive cosmetics, bonus ARMADA

### 🚢 Ship NFT System
- **Minting Requirements**: 10+ battle power
- **Yield Calculation**: Based on ship battle power and time held
- **APY Tiers**:
  - Power 10–25: 0.1% daily
  - Power 26–50: 0.25% daily
  - Power 51–100: 0.5% daily
  - Power 100+: 1.0% daily
- **Staking Bonus**: 2x yield when staked
- **Claim Anytime**: Accumulated ARMADA tokens claimable on OneChain

---

## 📜 Deployed Modules (OneChain Testnet)

*(Fill these once you deploy to OneChain – placeholders shown for now.)*

| Module Name      | On-Chain ID / Address          | Purpose |
|------------------|---------------------------------|---------|
| 🎮 SevenSeasGame | `0x...::sevenseas::game`       | Main game logic + referrals + PvP |
| 💎 ArmadaToken   | `0x...::armada::token`         | Fungible ARMADA token            |
| ⚓ GuildModule   | `0x...::guild::module`         | Guild system                     |
| 🎖️ BattlePass   | `0x...::battlepass::module`    | Seasonal progression             |
| 🚢 ShipNFT       | `0x...::ship::nft`             | Yield-bearing NFTs               |

---

## 🚀 Getting Started

### Prerequisites

- Node.js 18+ and pnpm
- OneChain‑compatible wallet
- Access to **OneChain Testnet** (no gas token required due to zero‑gas mechanism)[web:19]

### Installation

```bash
# Clone the repository
git clone https://github.com/Kaustubh-404/seven-seas-protocol-onechain.git
cd seven-seas-protocol-onechain

# Install dependencies
pnpm install

# Set up environment variables
cp .env.example .env.local
```

### Environment Variables

Create `.env.local` with:

```env
NEXT_PUBLIC_ONECHAIN_NETWORK=testnet
NEXT_PUBLIC_GAME_MODULE_ID=0x...::sevenseas::game
NEXT_PUBLIC_SHIP_NFT_MODULE_ID=0x...::ship::nft
NEXT_PUBLIC_ARMADA_TOKEN_MODULE_ID=0x...::armada::token
NEXT_PUBLIC_ONECHAIN_RPC=https://<onechain-testnet-rpc>
```

### Development

```bash
# Start development server
pnpm dev

# Open browser
# Visit http://localhost:3000
```

*(Update deploy scripts if you have a Move deployment pipeline; the old Hardhat/Solidity deploy commands can be removed or kept only if you still support an EVM version.)*

---

## 🏗️ Smart Contract Architecture

### SevenSeasGame (Move Module)
**Main game logic module** featuring:
- Account creation and player state
- Combat system with damage and loot calculations
- Upgrade system with exponential pricing
- Travel mechanics with cooldowns
- GPM (Gold Per Minute) distribution
- Diamond economy with revenue sharing
- Integration with Guild, BattlePass, ShipNFT modules

### ArmadaToken (Move Resource)
**Fungible ARMADA token** with:
- Mint/burn controlled by game and reward modules
- In‑game sinks (Battle Pass, upgrades, cosmetics)
- Hooks for future governance and AI‑agent incentives

### GuildModule
**Social coordination layer** featuring:
- Guild creation and membership
- Contribution tracking and guild XP
- Treasury accounting and dividend claims
- Basis for guild wars and AI‑driven guild strategies (future)

### BattlePass
**Seasonal progression module** with:
- XP tracking from multiple game actions
- Level‑based rewards (gold, diamonds, ARMADA)
- Free and premium tiers
- Season lifecycle management

### ShipNFT
**RWA-focused yield-bearing NFTs**:
- NFT‑like resource model on OneChain
- Yield generation based on battle power and time
- Staking for enhanced rewards
- On-chain metadata and ship classes
- Marketplace‑ready design aligned with OneChain’s RWA vision[web:19][web:28]

**Security Features:**
- Resource safety from Move’s type system (no double‑spend)[web:21]
- Access control on privileged operations
- Time‑based guards on repeatable actions

---

## 💎 Diamond Economy

| Package   | Cost (OneChain native / OCT) | Diamonds | Uses                            |
|----------|------------------------------:|---------:|---------------------------------|
| Starter  | 10 OCT                        | 1 💎     | Fast travel, instant repairs    |
| Adventurer | 45 OCT                      | 5 💎     | 10% discount per diamond        |
| Captain  | 90 OCT                        | 10 💎    | 12.5% discount per diamond      |

**Revenue Distribution (On-Chain):**
- 40% → Rank #1 Player
- 20% → Rank #2 Player
- 10% → Rank #3 Player
- 30% → Protocol Treasury (for future RWA vaults, events, and AI agents)

---

## 🏆 Why OneChain?

### ⚡ Performance Benefits
- **Zero Gas Mechanism**: Users interact without holding tokens, perfect for casual gamers and AI agents[web:19]
- **Fast Finality & High Throughput**: Built for real-time GameFi and autonomous agent workloads[web:21]
- **Move-Based Security**: Resource‑oriented language ideal for assets, treasuries, and RWA logic[web:21][web:28]

### 🎯 RWA & RealFi Alignment
- **Ship NFTs as Yield-Bearing Assets**: Directly aligned with OneChain’s RWA focus—tokenized assets with yield and liquidity[web:19]
- **Future RealFi Hooks**: Treasury bonds, port vaults, and fractional ownership map well onto OneChain’s institutional narrative[web:19][web:28]

### 🤖 AI & GameFi Synergy
- **AI‑Friendly Environment**: Zero‑gas and fast finality make it feasible for AI agents to farm, trade, and fight continuously[web:19][web:21][web:22]
- **Move + AI Tools**: OneChain is explicitly positioning for AI + GameFi use cases via OneHack 3.0 and ecosystem tooling[web:2][web:28]

### 💪 Unique Features Enabled by OneChain
1. **Real‑time GPM**: 10‑second cycles without pricing out players
2. **Complex On-Chain Logic**: Multiple interacting modules (game, NFTs, guilds, battle pass) with good UX
3. **RWA‑Style NFT Yield**: On-chain yield accounting without prohibitive fees
4. **AI-Compatible Economics**: Continuous micro‑actions feasible for bots and AI captains

---

## 🎯 OneHack 3.0 Tracks

This project fits multiple **OneHack 3.0** tracks on OneChain[web:2][web:28]:

### 🏆 GameFi & Social
- Fully on-chain GameFi loop
- Guilds, referrals, leaderboards, Battle Pass
- High-frequency gameplay leveraging zero‑gas moves

### 🏆 RWA / RealFi
- Ships as yield-bearing tokenized assets
- Transparent yield logic, treasuries, and future vaults
- Extensible to bonds, fractionalization, and port‑level strategies

### 🏆 AI & Autonomous Agents (Forward-Looking)
- Design space for AI captains / fleets executing on OneChain
- Zero‑gas, fast finality environment ideal for autonomous strategies

---

## 📜 Smart Contracts (OneChain Testnet)

All core game logic is deployed as a **Move package on OneChain OCT Testnet** and wired into a set of shared objects.[web:40]

### Package

- **Move Package ID**  
  `0x7fb9c555a6c9333f4ca93646b87805171c7802b8fe2b77d1198f055eceeca67f`

### Shared Objects

| Object                | ID                                                                                                         | Purpose                                   |
|-----------------------|------------------------------------------------------------------------------------------------------------|-------------------------------------------|
| **Game State**        | `0xeea4dc88de3cde6a684dc5c30db021b0d973190abd4000aa1850aa66a8dd5d9f`                                       | Global game state (players, battles, GPM) |
| **Token Stats**       | `0xd93da8fecb041135021928a80961b169bcb6f43b2567c9ad7bd89f01a05047fb`                                       | ARMADA token & economy stats              |
| **Guild Registry**    | `0x65a1afc7c519fac0a718fa18796801bb23a39efce46886b3e033fa9f4fc8c055`                                       | Guilds, membership, and treasury mapping  |
| **Battle Pass Config**| `0xf1977b02b25d232f9ceb60786ea3f7276e44b5ca75264bb850443e9d3f1e3486`                                       | Battle Pass seasons, tiers, rewards       |
| **Ship Registry**     | `0xbd4fc658ab814e894adedeeea69953abcc6beb356f878154b87dab916f22ca99`                                       | Ship NFTs, yield tiers, staking metadata  |

> All of these IDs are on **OneChain OCT Testnet**, using the standard Sui‑style clock object at `0x6` for time‑based mechanics.[web:39][web:42]

### Core Move Entry Functions

These are the main entry functions the frontend calls (built dynamically from the package ID):

- **Game module**:  
  `game::create_account`, `game::create_account_with_referral`, `game::check_in`, `game::claim_gpm`,  
  `game::buy_upgrade`, `game::attack_player`, `game::travel`,  
  `game::repair_ship`, `game::complete_repair`, `game::hire_crew`

- **Guild module**:  
  `guild::initialize`, `guild::create_guild`, `guild::join_guild`, `guild::leave_guild`,  
  `guild::add_treasury_reward`, `guild::claim_guild_dividends`,  
  `guild::start_guild_war`, `guild::end_guild_war`,  
  `guild::transfer_leadership`, `guild::promote_to_officer`

- **Battle Pass module**:  
  `battle_pass::create_pass`, `battle_pass::upgrade_to_premium`,  
  `battle_pass::gain_experience`, `battle_pass::claim_level_reward`

- **Ship NFT module**:  
  `ship_nft::mint_ship`, `ship_nft::claim_yield`,  
  `ship_nft::stake_ship`, `ship_nft::unstake_ship`

---

## 🌐 Network Details – OneChain OCT Testnet

Seven Seas Protocol currently runs on **OneChain OCT Testnet**, a Sui‑fork Move chain optimized for zero‑gas GameFi and RWA use cases.[web:40][web:45]

- **Network Name**: `OneChain Testnet`
- **Native Currency**: `OCT` (decimals: 9)
- **RPC**: `https://rpc-testnet.onelabs.cc:443`[web:53]
- **Explorer**: `https://onescan.cc/testnet`[web:40]
- **Faucet**: `https://faucet-testnet.onelabs.cc:443`[web:44]

### Quick Explorer Links

You can inspect on-chain state directly via Onescan:

- **Package**:  
  `https://onescan.cc/testnet/object/0x7fb9c555a6c9333f4ca93646b87805171c7802b8fe2b77d1198f055eceeca67f`
- **Game State Object**:  
  `https://onescan.cc/testnet/object/0xeea4dc88de3cde6a684dc5c30db021b0d973190abd4000aa1850aa66a8dd5d9f`
- **Token Stats Object**:  
  `https://onescan.cc/testnet/object/0xd93da8fecb041135021928a80961b169bcb6f43b2567c9ad7bd89f01a05047fb`
- **Guild Registry Object**:  
  `https://onescan.cc/testnet/object/0x65a1afc7c519fac0a718fa18796801bb23a39efce46886b3e033fa9f4fc8c055`
- **Battle Pass Config Object**:  
  `https://onescan.cc/testnet/object/0xf1977b02b25d232f9ceb60786ea3f7276e44b5ca75264bb850443e9d3f1e3486`
- **Ship Registry Object**:  
  `https://onescan.cc/testnet/object/0xbd4fc658ab814e894adedeeea69953abcc6beb356f878154b87dab916f22ca99`

---

## 🔐 Security & Testing

### Security Measures
- ✅ Move’s resource model prevents double‑spends and invalid asset states[web:21]
- ✅ Access control on admin / reward routes
- ✅ Time-based cooldowns on sensitive actions
- ✅ Separation of concerns across modules
- ✅ Immutable game logic once deployed (no silent rug‑pull upgrades)

### Testing

```bash
# Run frontend tests
pnpm test

# (If using Move unit tests)
move test
```

---

## 🔗 Links

- **Live Demo**: [seven-seas-protocol.vercel.app](https://seven-seas-protocol-onechain.vercel.app/)  
- **Hackathon**: [OneHack 3.0 – AI & GameFi Edition](https://onehackathon.com/)[web:2]  
- **OneChain Ecosystem / Links**: [https://linktr.ee/onechainlabs](https://linktr.ee/onechainlabs)[web:2][web:28]

---

## 🙏 Acknowledgments

- **OneChain Labs** – For OneHack 3.0 and OneChain’s AI + GameFi‑oriented Move infra[web:2][web:21][web:28]
- **Open-Source Ecosystem** – Move, tooling, and libraries we build on
- **The GameFi & AI Community** – For inspiration, feedback, and support

---

<div align="center">
  <h3>⚓ Set sail and conquer the Seven Seas on OneChain! ⚓</h3>
  <p><em>Built for OneHack 3.0 – AI & GameFi Edition</em></p>
  <p><em>Seven Seas Protocol – Where OneChain, GameFi, RWA, and AI meet the high seas.</em></p>

  <br/>

  <a href="https://onehackathon.com/">
    <img src="https://img.shields.io/badge/Powered%20by-OneChain-blue?style=for-the-badge" alt="Powered by OneChain"/>
  </a>
</div>