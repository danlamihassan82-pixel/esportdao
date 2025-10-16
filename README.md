
A decentralized autonomous organization for community-driven eSports tournaments built on Stacks blockchain using Clarity smart contracts.

## Overview

eSportDAO is a decentralized governance platform that empowers the gaming community to organize, fund, and manage eSports tournaments. The system enables community members to propose tournaments, vote on game selections, manage prize pools, and ensure fair competition through decentralized governance.

## Features

### Core Functionality
- **Tournament Creation**: Community members can propose and create tournaments
- **Decentralized Governance**: Token-based voting system for all major decisions
- **Prize Pool Management**: Transparent handling of tournament funds and rewards
- **Player Registration**: Secure player registration and verification system
- **Results Management**: Community-driven match results and winner determination
- **Reputation System**: Track player and organizer performance over time

### Smart Contracts
1. **tournament-manager.clar**: Main contract handling tournament creation, registration, and prize distribution
2. **governance-voting.clar**: Manages community voting, proposals, and DAO governance decisions

## Contract Architecture

### Tournament Manager Contract
- Tournament lifecycle management (creation, registration, execution, completion)
- Prize pool escrow and distribution
- Player registration and verification
- Match results and winner determination
- Anti-cheat and dispute resolution mechanisms

### Governance Voting Contract
- Proposal creation and voting mechanisms
- Token-based governance system
- Community treasury management
- Rule changes and tournament approval
- Validator and moderator selection

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing
- Basic understanding of Clarity smart contracts

### Installation

```bash
git clone <repository-url>
cd esportdao
clarinet check
clarinet test
```

### Usage

#### Creating a Tournament
```clarity
(contract-call? .tournament-manager create-tournament 
    "Stacks Gaming Championship" 
    "Counter-Strike 2"
    u1000000      ;; Entry fee in microSTX (1 STX)
    u64           ;; Max 64 players
    u1440)        ;; Registration window (10 days)
```

#### Registering for a Tournament
```clarity
(contract-call? .tournament-manager register-player 
    u1            ;; Tournament ID
    "PlayerName"  ;; Gamer tag
    "team-info")  ;; Team information (optional)
```

#### Creating a Governance Proposal
```clarity
(contract-call? .governance-voting create-proposal 
    "New Game Addition" 
    "Add Valorant to supported games"
    "game-addition"
    u1440)        ;; Voting period (10 days)
```

#### Voting on Proposals
```clarity
(contract-call? .governance-voting vote-on-proposal 
    u1     ;; Proposal ID
    true)  ;; Vote (true = yes, false = no)
```

## Contract Functions

### Tournament Manager Contract

#### Public Functions
- `create-tournament(name, game, entry-fee, max-players, registration-period)`: Create new tournament
- `register-player(tournament-id, gamer-tag, team-info)`: Register for tournament
- `submit-result(tournament-id, winner, proof-hash)`: Submit match results
- `claim-prize(tournament-id)`: Claim tournament winnings
- `cancel-tournament(tournament-id)`: Cancel tournament (organizer only)

#### Read-Only Functions
- `get-tournament(tournament-id)`: Get tournament details
- `get-player-registration(tournament-id, player)`: Get player registration info
- `get-tournament-count()`: Total number of tournaments
- `get-active-tournaments()`: List active tournaments
- `get-prize-pool(tournament-id)`: Get current prize pool amount

### Governance Voting Contract

#### Public Functions
- `create-proposal(title, description, proposal-type, voting-period)`: Create governance proposal
- `vote-on-proposal(proposal-id, vote)`: Vote on active proposal
- `execute-proposal(proposal-id)`: Execute passed proposal
- `stake-tokens(amount)`: Stake tokens for governance participation
- `unstake-tokens()`: Unstake tokens after lock period

#### Read-Only Functions
- `get-proposal(proposal-id)`: Get proposal details
- `get-user-vote(proposal-id, voter)`: Get user's vote on proposal
- `get-voting-power(user)`: Get user's voting power
- `get-governance-stats()`: Get DAO statistics
- `is-proposal-passed(proposal-id)`: Check if proposal passed

## Data Structures

### Tournament
```clarity
{
    id: uint,
    organizer: principal,
    name: (string-utf8 100),
    game: (string-ascii 50),
    entry-fee: uint,
    max-players: uint,
    current-players: uint,
    prize-pool: uint,
    status: (string-ascii 20),
    registration-deadline: uint,
    tournament-start: uint,
    winner: (optional principal),
    created-at: uint
}
```

### Player Registration
```clarity
{
    player: principal,
    gamer-tag: (string-utf8 50),
    team-info: (string-utf8 100),
    registered-at: uint,
    verified: bool,
    eliminated: bool
}
```

### Governance Proposal
```clarity
{
    id: uint,
    proposer: principal,
    title: (string-utf8 100),
    description: (string-utf8 500),
    proposal-type: (string-ascii 30),
    votes-for: uint,
    votes-against: uint,
    total-votes: uint,
    voting-deadline: uint,
    executed: bool,
    passed: bool
}
```

## Supported Games

Currently supported eSports games:
- Counter-Strike 2
- Valorant  
- League of Legends
- Dota 2
- Rocket League
- Fortnite
- Call of Duty
- Apex Legends

## Tournament Types

- **Single Elimination**: Traditional bracket-style tournaments
- **Double Elimination**: Players get a second chance in lower bracket
- **Round Robin**: Every player/team plays against every other
- **Swiss System**: Players paired based on performance
- **Battle Royale**: Last player/team standing wins

## Governance System

### Token Economics
- **Total Supply**: 100,000,000 ESPORT tokens
- **Tournament Rewards**: 40% of supply
- **Community Treasury**: 30% of supply
- **Team Allocation**: 20% of supply
- **Governance Incentives**: 10% of supply

### Voting Power
- 1 ESPORT token = 1 vote
- Staked tokens receive 2x voting power
- Minimum 7-day stake lock period
- Active participation bonuses

### Proposal Types
- **Tournament Approval**: New tournament proposals
- **Game Addition**: Adding new supported games
- **Rule Changes**: Modifying tournament rules
- **Treasury Allocation**: Spending community funds
- **Parameter Updates**: Adjusting system parameters

## Security Features

- **Prize Pool Escrow**: Funds locked in smart contract until tournament completion
- **Multi-sig Verification**: Important actions require multiple signatures
- **Time-locked Proposals**: Governance changes have mandatory delay
- **Dispute Resolution**: Community-driven conflict resolution
- **Anti-cheat Integration**: Reputation-based fraud prevention

## Fee Structure

- **Tournament Creation**: 10 ESPORT tokens
- **Player Registration**: Variable based on tournament entry fee
- **Prize Distribution**: 5% platform fee
- **Governance Participation**: Free for token holders

## Roadmap

- [ ] Integration with popular gaming platforms
- [ ] Real-time match tracking and streaming
- [ ] NFT rewards for tournament winners
- [ ] Cross-chain tournament support
- [ ] AI-powered anti-cheat detection
- [ ] Mobile app for tournament management
- [ ] Sponsorship and advertising platform
- [ ] Advanced analytics and statistics

## Community

- **Discord**: Community discussions and support
- **Twitter**: Latest updates and announcements  
- **Telegram**: Real-time notifications
- **GitHub**: Open-source development

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests: `clarinet test`
5. Submit a pull request

## Testing

Run the test suite:
```bash
clarinet test
```

Test individual contracts:
```bash
clarinet check contracts/tournament-manager.clar
clarinet check contracts/governance-voting.clar
```

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For questions and support:
- Open an issue on GitHub
- Join our Discord community
- Contact the development team

---

Built with ⚡ for the gaming community on Stacks blockchain using Clarity smart contracts.

## Disclaimer

This is experimental software. Use at your own risk. Always verify tournament details and only participate with funds you can afford to lose.