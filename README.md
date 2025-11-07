# Distraction-Firewall

A blockchain-based system that blocks impulse detours with just-in-time friction, built on the Stacks blockchain using Clarity smart contracts.

## Overview

Distraction-Firewall is a decentralized application designed to help users maintain focus by adding intentional friction to potentially distracting activities. By leveraging smart contracts, the system creates transparent, tamper-proof rules that enforce deliberate decision-making before accessing distracting content.

## Problem Statement

In today's digital landscape, impulsive browsing and app-switching derails productivity. Traditional browser extensions and app blockers can be easily disabled. Distraction-Firewall uses blockchain technology to create accountability through immutable rules and transparent tracking.

## Core Features

### 1. Impulse Delay Contract
- Adds configurable 10-30 second delays to predefined distracting URLs/apps
- Users register domains/apps they want to limit
- Enforces mandatory waiting periods before access
- Transparent delay logging on-chain
- Customizable delay durations per user

### 2. Intent Form Contract
- Requires users to submit a written intent before accessing restricted content
- Stores intent declarations on-chain for accountability
- Validates minimum intent length requirements
- Tracks intent history per user
- Provides reflection mechanism before impulsive decisions

## Smart Contracts

### `impulse-delay.clar`
Manages delay configurations and enforcement for distracting content.

**Key Functions:**
- `register-distraction`: Add a URL/app to your distraction list
- `set-delay-duration`: Configure delay time (10-30 seconds)
- `request-access`: Initiate access request with timestamp
- `verify-delay`: Confirm delay period has elapsed
- `get-user-distractions`: Retrieve user's distraction list

### `intent-form.clar`
Handles intent submission and validation before content access.

**Key Functions:**
- `submit-intent`: Submit intent statement for access
- `validate-intent`: Check if intent meets requirements
- `get-user-intents`: Retrieve intent history
- `require-intent-for-domain`: Link domain to intent requirement
- `check-access-permission`: Verify if user can proceed

## Architecture

```
┌─────────────────────────────────────────┐
│         User Interface Layer            │
│   (Web App / Browser Extension)         │
└──────────────┬──────────────────────────┘
               │
               ▼
┌─────────────────────────────────────────┐
│      Stacks Blockchain Layer            │
│                                          │
│  ┌────────────────┐  ┌────────────────┐ │
│  │ impulse-delay  │  │  intent-form   │ │
│  │    Contract    │  │    Contract    │ │
│  └────────────────┘  └────────────────┘ │
└─────────────────────────────────────────┘
```

## Technical Stack

- **Blockchain**: Stacks (Bitcoin-anchored layer)
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Clarinet Testing Framework

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm
- Git

### Installation

```bash
# Clone the repository
git clone https://github.com/gimbatepper-ship-it/Distraction-Firewall.git

# Navigate to project directory
cd Distraction-Firewall

# Install dependencies
npm install

# Check contract syntax
clarinet check
```

### Running Tests

```bash
# Run all tests
npm test

# Run specific test file
clarinet test tests/impulse-delay_test.ts
```

### Deployment

```bash
# Deploy to Devnet
clarinet integrate

# Deploy to Testnet (configure settings/Testnet.toml first)
clarinet deploy --testnet
```

## Usage Example

### Registering a Distraction with Delay

```clarity
;; Register YouTube with 20-second delay
(contract-call? .impulse-delay register-distraction "youtube.com" u20)

;; Request access (starts timer)
(contract-call? .impulse-delay request-access "youtube.com")

;; After 20 seconds, verify delay has passed
(contract-call? .impulse-delay verify-delay "youtube.com")
```

### Submitting an Intent

```clarity
;; Link Twitter to intent requirement
(contract-call? .intent-form require-intent-for-domain "twitter.com")

;; Submit intent before accessing
(contract-call? .intent-form submit-intent 
  "twitter.com" 
  "I need to check notifications for work-related updates")

;; Check if access is granted
(contract-call? .intent-form check-access-permission "twitter.com")
```

## Project Structure

```
Distraction-Firewall/
├── contracts/
│   ├── impulse-delay.clar
│   └── intent-form.clar
├── tests/
│   ├── impulse-delay_test.ts
│   └── intent-form_test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
├── tsconfig.json
├── vitest.config.js
└── README.md
```

## Benefits of Blockchain Implementation

1. **Immutability**: Rules cannot be easily disabled in moments of weakness
2. **Transparency**: All delays and intents are recorded on-chain
3. **Accountability**: Historical data shows patterns of distraction
4. **Decentralization**: No central authority controls your focus rules
5. **Interoperability**: Can integrate with other blockchain-based productivity tools

## Roadmap

- [ ] Web-based dashboard for contract interaction
- [ ] Browser extension integration
- [ ] Mobile app support
- [ ] Social accountability features (optional sharing)
- [ ] Advanced analytics and productivity insights
- [ ] Token rewards for maintaining focus streaks

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

MIT License - see LICENSE file for details

## Support

For issues, questions, or suggestions, please open an issue on GitHub.

## Acknowledgments

Built with Clarinet and the Stacks blockchain ecosystem.
