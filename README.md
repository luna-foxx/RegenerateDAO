# RegenerateDAO

A regenerative governance protocol enabling community voting on ecological programs and earth-friendly policies with tokenized incentives and impact verification oracles.

## Overview

RegenerateDAO is a decentralized governance platform built on the Stacks blockchain that allows communities to propose, vote on, and verify the impact of ecological and environmental initiatives. The protocol features a native REGEN governance token, weighted voting mechanisms, and an oracle-based impact verification system that rewards participants for supporting verified ecological programs.

## Features

- **Governance Token (REGEN)**: Native fungible token for voting and rewards
- **Proposal System**: Create and manage ecological program proposals with detailed descriptions and categories
- **Weighted Voting**: Token-weighted voting mechanism where vote power scales with token holdings
- **Impact Verification**: Oracle-based system for verifying the real-world impact of approved proposals
- **Reward Distribution**: Automatic reward distribution to voters who supported verified ecological initiatives
- **Anti-Spam Protection**: Minimum token balance requirement for proposal creation
- **Time-Bound Voting**: Configurable voting periods with automatic proposal finalization
- **User Statistics**: Track proposals created, votes cast, and rewards earned per user
- **Transparency**: Event logging for all major contract actions

## Technical Specifications

### Blockchain Platform
- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity 3.0
- **Token Standard**: SIP-010 compatible fungible token

### Contract Details
- **Token Symbol**: REGEN
- **Token Decimals**: 6
- **Initial Supply**: 1,000,000 REGEN tokens
- **Default Voting Period**: 1,440 blocks (~10 days, assuming 10-minute blocks)
- **Minimum Proposal Balance**: 1 REGEN (1,000,000 micro-tokens)

### Proposal Status States
- `status-active (1)`: Proposal is open for voting
- `status-passed (2)`: Proposal passed after voting period
- `status-rejected (3)`: Proposal rejected after voting period
- `status-executed (4)`: Proposal has been executed

### Error Codes
- `u100`: Owner-only function
- `u101`: Proposal or data not found
- `u102`: User has already voted on this proposal
- `u103`: Proposal voting period has closed
- `u104`: Insufficient token balance
- `u105`: Invalid or inactive oracle/verifier
- `u106`: Impact already verified by this oracle
- `u107`: Unauthorized action
- `u108`: Proposal is still active
- `u109`: Invalid amount specified

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity smart contract development tool
- [Node.js](https://nodejs.org/) (v14 or higher)
- [Git](https://git-scm.com/)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/yourusername/RegenerateDAO.git
cd RegenerateDAO
```

2. Navigate to the contract directory:
```bash
cd RegenerateDAO_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
clarinet test
```

5. Start local development environment:
```bash
clarinet integrate
```

## Usage Examples

### Initialize the Contract

```clarity
(contract-call? .RegenerateDAO initialize)
```

### Transfer REGEN Tokens

```clarity
(contract-call? .RegenerateDAO transfer
    u1000000    ;; 1 token (with 6 decimals)
    tx-sender
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
    none)
```

### Create a Proposal

```clarity
(contract-call? .RegenerateDAO create-proposal
    "Reforestation in Amazon Basin"
    u"Plant 10,000 native trees in deforested areas of the Amazon rainforest with local community involvement and long-term monitoring."
    "reforestation"
    u50000000000)  ;; 50,000 REGEN reward pool
```

### Vote on a Proposal

```clarity
(contract-call? .RegenerateDAO vote
    u1          ;; proposal-id
    true        ;; vote-for (true = yes, false = no)
    u5000000)   ;; vote amount (5 tokens)
```

### Finalize a Proposal

After the voting period ends:

```clarity
(contract-call? .RegenerateDAO finalize-proposal u1)
```

### Verify Impact (Oracle Only)

```clarity
(contract-call? .RegenerateDAO verify-impact
    u1     ;; proposal-id
    u85)   ;; impact-score (0-100)
```

### Claim Voting Rewards

After impact verification:

```clarity
(contract-call? .RegenerateDAO claim-voting-rewards u1)
```

## Contract Functions Documentation

### Public Functions

#### Initialization & Token Management

**`initialize()`**
- Initializes the contract and mints initial token supply to contract owner
- Only callable once by contract owner
- Mints 1,000,000 REGEN tokens

**`transfer(amount, sender, recipient, memo)`**
- Transfers REGEN tokens between accounts
- Parameters:
  - `amount`: Number of micro-tokens to transfer
  - `sender`: Principal sending tokens (must be tx-sender)
  - `recipient`: Principal receiving tokens
  - `memo`: Optional memo buffer (max 34 bytes)

**`mint-tokens(amount, recipient)`**
- Mints new REGEN tokens (owner only)
- Used for reward distribution and token supply management
- Updates total supply

#### Proposal Management

**`create-proposal(title, description, category, reward-pool)`**
- Creates a new ecological program proposal
- Parameters:
  - `title`: Proposal title (max 256 ASCII characters)
  - `description`: Detailed description (max 1024 UTF-8 characters)
  - `category`: Program category (max 64 ASCII characters)
  - `reward-pool`: Token rewards for voters if verified
- Requires minimum 1 REGEN token balance
- Returns proposal ID

**`vote(proposal-id, vote-for, vote-amount)`**
- Cast a weighted vote on an active proposal
- Parameters:
  - `proposal-id`: ID of the proposal
  - `vote-for`: true for yes, false for no
  - `vote-amount`: Number of tokens to vote with
- One vote per user per proposal
- Vote amount cannot exceed user balance

**`finalize-proposal(proposal-id)`**
- Finalizes proposal after voting period ends
- Determines if proposal passed or rejected
- Updates proposal status based on vote tally
- Can be called by anyone after voting period

#### Oracle & Impact Verification

**`add-oracle(oracle)`**
- Adds a verified impact oracle/verifier (owner only)
- Oracle can verify proposal impacts

**`remove-oracle(oracle)`**
- Deactivates an oracle (owner only)
- Oracle can no longer verify impacts

**`verify-impact(proposal-id, impact-score)`**
- Verifies the real-world impact of a proposal
- Only callable by active oracles
- Parameters:
  - `proposal-id`: Proposal to verify
  - `impact-score`: Impact rating (typically 0-100)
- Enables reward distribution for voters

**`claim-voting-rewards(proposal-id)`**
- Claims voting rewards for verified proposals
- Reward amount proportional to vote weight
- Only available after impact verification

### Read-Only Functions

**`get-proposal(proposal-id)`**
- Returns full proposal details

**`get-vote(proposal-id, voter)`**
- Returns vote details for a specific voter

**`get-oracle(oracle)`**
- Returns oracle status and verification count

**`get-impact-verification(proposal-id, verifier)`**
- Returns impact verification details

**`get-user-stats(user)`**
- Returns user statistics (proposals created, votes cast, rewards earned)

**`get-balance(account)`**
- Returns REGEN token balance for an account

**`get-total-supply()`**
- Returns total REGEN token supply

**`get-proposal-count()`**
- Returns total number of proposals created

**`get-voting-period()`**
- Returns current voting period in blocks

**`is-proposal-active(proposal-id)`**
- Checks if a proposal is currently accepting votes

## Deployment Guide

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deploy --testnet
```

3. Initialize the contract:
```bash
clarinet console --testnet
```

Then run:
```clarity
(contract-call? 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM.RegenerateDAO initialize)
```

### Mainnet Deployment

1. Review and configure mainnet settings in `settings/Mainnet.toml`

2. Thoroughly test on testnet before mainnet deployment

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

4. Initialize the contract and set up initial oracles

5. Verify contract deployment on [Stacks Explorer](https://explorer.stacks.co/)

## Security Notes

### Access Control
- Critical functions like `initialize`, `mint-tokens`, `add-oracle`, and `remove-oracle` are restricted to contract owner
- Transfer function validates that tx-sender matches the sender parameter
- Oracle verification requires active oracle status

### Anti-Spam Measures
- Minimum token balance (1 REGEN) required to create proposals
- Vote amounts validated against user balances
- One vote per user per proposal

### Voting Integrity
- Votes are immutable once cast
- Voting period enforced by block height
- Proposals cannot be finalized during active voting period
- Finalization can only occur once per proposal

### Impact Verification
- Only authorized oracles can verify impact
- Each oracle can verify a proposal only once
- Multiple oracles can verify the same proposal for consensus

### Reward Distribution
- Rewards only claimable after impact verification
- Proportional distribution based on vote weight
- Prevention of double-claiming through vote tracking

### Known Considerations

1. **Oracle Trust**: The system relies on trusted oracles for impact verification. Implement a robust oracle selection and monitoring process.

2. **Reward Pool Funding**: Ensure reward pools are adequately funded before proposal creation. The contract should hold sufficient tokens for distribution.

3. **Voting Power Concentration**: Large token holders have proportionally more voting power. Consider implementing quadratic voting or vote delegation in future versions.

4. **Proposal Spam**: While minimum balance requirements exist, consider additional rate-limiting mechanisms for high-frequency proposers.

5. **Finality**: Once votes are cast, they cannot be changed. Ensure voters understand this before participating.

## Development

### Project Structure

```
RegenerateDAO/
├── RegenerateDAO_contract/
│   ├── contracts/
│   │   └── RegenerateDAO.clar
│   ├── settings/
│   │   ├── Devnet.toml
│   │   ├── Testnet.toml
│   │   └── Mainnet.toml
│   ├── tests/
│   ├── Clarinet.toml
│   ├── package.json
│   └── tsconfig.json
└── README.md
```

### Running Tests

```bash
cd RegenerateDAO_contract
clarinet test
```

### Code Analysis

Run Clarity checker:
```bash
clarinet check
```

### Local Console

Start an interactive console:
```bash
clarinet console
```

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

### Code Standards
- Follow Clarity best practices
- Add comprehensive tests for new features
- Update documentation for any API changes
- Ensure all tests pass before submitting

## License

This project is licensed under the MIT License. See the LICENSE file for details.

## Support

For questions, issues, or discussions:
- Open an issue on GitHub
- Join our community Discord
- Email: support@regeneratedao.org

## Acknowledgments

- Built on the Stacks blockchain
- Inspired by regenerative economics and ecological governance movements
- Thanks to the Clarity and Stacks developer community

## Roadmap

- [ ] Quadratic voting implementation
- [ ] Multi-oracle consensus mechanism
- [ ] Proposal categories and filtering
- [ ] Token delegation system
- [ ] Treasury management features
- [ ] Frontend dApp interface
- [ ] Mobile wallet integration
- [ ] Governance parameter updates via proposals
- [ ] Integration with environmental data providers
- [ ] NFT badges for active participants
