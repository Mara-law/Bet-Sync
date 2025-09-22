# Bet Sync - Social Betting with Friend Leagues

A decentralized social betting platform built on the Stacks blockchain that enables users to create private betting leagues with friends, place bets on various outcomes, and build reputation through successful predictions.

## 🎯 Overview

Bet Sync transforms traditional betting into a social experience where friends can create private leagues, propose betting markets, and compete based on their prediction accuracy. The platform features a comprehensive reputation system, automated payouts, and transparent fee structure.

## ✨ Key Features

### 🏆 Friend Leagues
- Create private betting groups with custom names and descriptions
- Invite-only leagues for betting with trusted friends
- League admin controls for managing members

### 📊 Reputation System
- Dynamic reputation scoring based on betting performance
- Win rate tracking and historical statistics
- Tiered ranking system (Beginner → Expert → Legend)
- Reputation boosts for profitable bets

### 💰 Smart Betting Markets
- Binary outcome betting (A vs B scenarios)
- Automated pool-based payout calculations
- Time-based betting and resolution deadlines
- Creator-controlled bet resolution

### 🔒 Security & Transparency
- On-chain execution with full transparency
- Secure STX token handling
- Anti-fraud measures and access controls
- Platform fee transparency

## 🏗️ Contract Architecture

### Core Components

#### User Management
```clarity
users: principal → {
  username: string,
  total-bets: uint,
  won-bets: uint,
  reputation-score: uint,
  total-wagered: uint,
  total-won: uint,
  join-date: uint
}
```

#### League System
```clarity
leagues: uint → {
  name: string,
  description: string,
  creator: principal,
  created-at: uint,
  member-count: uint,
  is-active: bool
}
```

#### Betting Markets
```clarity
bets: uint → {
  title: string,
  description: string,
  creator: principal,
  league-id: uint,
  outcome-a: string,
  outcome-b: string,
  total-pool: uint,
  outcome-a-pool: uint,
  outcome-b-pool: uint,
  resolution-deadline: uint,
  betting-deadline: uint,
  resolved: bool,
  winning-outcome: optional bool
}
```

## 🚀 Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) for local development
- [Stacks Wallet](https://wallet.hiro.so/) for testnet/mainnet interaction
- Basic understanding of Clarity smart contracts

### Installation & Setup

1. **Clone and Setup**
```bash
git clone <your-repo>
cd bet-sync
clarinet check  # Verify contract syntax
```

2. **Local Testing**
```bash
clarinet console
```

3. **Deploy to Testnet**
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

## 📝 Usage Guide

### For Users

#### 1. Register on Platform
```clarity
(contract-call? .bet-sync register-user "YourUsername")
```

#### 2. Create or Join a League
```clarity
;; Create new league
(contract-call? .bet-sync create-league "Friends League" "Betting with college buddies")

;; Join existing league
(contract-call? .bet-sync join-league u1)
```

#### 3. Create a Betting Market
```clarity
(contract-call? .bet-sync create-bet 
  "Super Bowl Winner" 
  "Who will win Super Bowl 2026?"
  u1  ;; league-id
  "Team A"
  "Team B" 
  u1000100  ;; betting-deadline (block height)
  u1000200) ;; resolution-deadline (block height)
```

#### 4. Place Bets
```clarity
;; Bet 1000000 micro-STX on outcome A (true)
(contract-call? .bet-sync place-bet u1 true u1000000)
```

#### 5. Resolve & Claim
```clarity
;; Resolve bet (creator only)
(contract-call? .bet-sync resolve-bet u1 true)

;; Claim winnings
(contract-call? .bet-sync claim-winnings u1)
```

### For Developers

#### Read-Only Functions
```clarity
;; Get user profile
(contract-call? .bet-sync get-user 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Get bet information
(contract-call? .bet-sync get-bet u1)

;; Check league membership
(contract-call? .bet-sync is-league-member u1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Calculate potential payout
(contract-call? .bet-sync calculate-potential-payout u1 true u1000000)

;; Get reputation ranking
(contract-call? .bet-sync get-reputation-rank 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## 💡 How It Works

### Betting Mechanics

1. **Market Creation**: League members create binary betting markets with specific deadlines
2. **Bet Placement**: Users choose outcomes and stake STX tokens
3. **Pool Formation**: All stakes form outcome-specific pools
4. **Resolution**: Market creators resolve bets after deadline
5. **Payout**: Winners receive proportional shares of the total pool (minus platform fee)

### Payout Calculation
```
User Payout = (User Stake × Total Payout Pool) ÷ Winning Pool
Platform Fee = Total Pool × 2.5%
Payout Pool = Total Pool - Platform Fee
```

### Reputation System
- **Starting Score**: 1000 points
- **Win Bonus**: +10 points for profitable bets, +5 for break-even
- **Ranking Tiers**:
  - Beginner: 0-799 points
  - Intermediate: 800-1199 points  
  - Advanced: 1200-1499 points
  - Expert: 1500-1999 points
  - Legend: 2000+ points

## 🛡️ Security Features

### Access Controls
- League-only betting (members must join leagues first)
- Creator-only bet resolution
- One bet per user per market
- Time-based deadline enforcement

### Economic Security  
- STX tokens held in contract escrow
- Automated payout calculations
- Platform fee capping (max 10%)
- Anti-reentrancy via claim flags

### Data Integrity
- Immutable bet records
- Transparent reputation scoring
- Auditable transaction history

## ⚙️ Configuration

### Platform Settings
- **Default Fee**: 2.5% (25 basis points)
- **Max Fee**: 10% (admin configurable)
- **Starting Reputation**: 1000 points
- **String Limits**: Usernames (50 chars), Descriptions (500-1000 chars)

### Error Codes
| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Admin function called by non-owner |
| u101 | err-not-found | Requested resource doesn't exist |
| u102 | err-already-exists | Duplicate resource creation |
| u103 | err-insufficient-funds | Not enough STX balance |
| u104 | err-unauthorized | Access denied |
| u105 | err-invalid-bet | Invalid bet parameters |
| u106 | err-bet-closed | Betting period ended |
| u107 | err-bet-not-resolved | Bet outcome not determined |

## 🧪 Testing

### Unit Tests
```bash
npm install
npm test
```

### Test Scenarios
- User registration and profile management
- League creation and membership
- Bet creation with various parameters
- Multiple users placing bets
- Payout calculations and distributions
- Reputation updates
- Edge cases and error conditions

## 🔮 Future Enhancements

### Planned Features
- Multi-outcome betting (beyond binary)
- Automated market makers
- League tournaments and seasons
- NFT achievements and badges
- Integration with external oracles
- Mobile application interface
- Advanced analytics dashboard

### Technical Improvements
- Gas optimization
- Batch operations
- Enhanced security audits
- Cross-chain compatibility

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request
