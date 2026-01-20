# MetroVault

Metropolitan growth derivative platform issuing synthetic tokens pegged to global city expansion metrics, urban infrastructure deployment, and megacity economic acceleration indicators.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage](#usage)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

MetroVault is a decentralized finance (DeFi) protocol built on the Stacks blockchain using the Clarity smart contract language. The platform enables users to mint synthetic tokens (sMETRO) that represent tokenized derivatives of metropolitan growth indices. Users deposit STX as collateral and can mint synthetic tokens based on the growth metrics of registered global cities.

The protocol tracks three primary urban development indicators:
- **Growth Index**: Overall city expansion rate measured in basis points
- **Infrastructure Score**: Urban infrastructure deployment quality (0-10,000 scale)
- **Economic Acceleration**: Megacity economic growth velocity in basis points

## Features

### Synthetic Token Minting
- Mint sMETRO tokens by depositing STX collateral
- Collateralization ratio of 150% ensures protocol stability
- Support for multiple positions across different cities

### City Registry System
- Register metropolitan areas with comprehensive growth metrics
- Track real-time city development indicators
- Support for global regions and multi-city portfolios

### Vault Position Management
- Open, manage, and close collateralized positions
- Add collateral to existing positions
- Mint additional tokens against available collateral
- Partial and full position closures supported

### Administrative Controls
- Operator authorization system for metric updates
- Oracle integration for price feeds
- Emergency pause functionality
- City activation/deactivation controls

### Token Standard Compliance
- Fungible token implementation (sMETRO)
- Transfer functionality with optional memo support
- Standard token metadata (name, symbol, decimals)

## Technical Specifications

| Parameter | Value |
|-----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Token Name | Synthetic Metro Token |
| Token Symbol | sMETRO |
| Decimals | 6 |
| Minimum Collateral Ratio | 150% (15,000 basis points) |
| Minimum Deposit | 1,000,000 microSTX (1 STX) |
| Basis Points Denominator | 10,000 |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR_UNAUTHORIZED | Caller lacks required permissions |
| u101 | ERR_INVALID_CITY | City is inactive or invalid |
| u102 | ERR_INSUFFICIENT_BALANCE | Insufficient token balance |
| u103 | ERR_INVALID_AMOUNT | Invalid amount specified |
| u104 | ERR_CITY_EXISTS | City already registered |
| u105 | ERR_CITY_NOT_FOUND | City not found in registry |
| u106 | ERR_ORACLE_NOT_SET | Oracle address not configured |
| u107 | ERR_INVALID_METRIC | Metric value out of valid range |
| u108 | ERR_VAULT_PAUSED | Vault operations are paused |
| u109 | ERR_INSUFFICIENT_COLLATERAL | Collateral below required ratio |
| u110 | ERR_POSITION_NOT_FOUND | Vault position does not exist |
| u111 | ERR_BELOW_MIN_COLLATERAL | Position would fall below minimum ratio |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Node.js](https://nodejs.org/) v16 or higher (for testing)
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/MetroVault.git
cd MetroVault
```

2. Install Clarinet (if not already installed):
```bash
brew install clarinet
# or
cargo install clarinet
```

3. Verify installation:
```bash
cd MetroVault_contract
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage

### Opening a Vault Position

To mint sMETRO tokens, first deposit STX collateral for a registered city:

```clarity
;; Open a position for city ID 1 with 10 STX collateral, minting 5 sMETRO
(contract-call? .MetroVault open-position u1 u10000000 u5000000)
```

### Adding Collateral

Increase collateral on an existing position:

```clarity
;; Add 5 STX collateral to position for city ID 1
(contract-call? .MetroVault add-collateral u1 u5000000)
```

### Minting Additional Tokens

Mint more tokens if collateral ratio permits:

```clarity
;; Mint an additional 2 sMETRO for city ID 1
(contract-call? .MetroVault mint-additional u1 u2000000)
```

### Closing a Position

Repay synthetic tokens to retrieve collateral:

```clarity
;; Fully repay position for city ID 1
(contract-call? .MetroVault close-position u1 u5000000)

;; Partial repayment
(contract-call? .MetroVault close-position u1 u2000000)
```

### Transferring Tokens

Transfer sMETRO to another address:

```clarity
;; Transfer 1 sMETRO to recipient
(contract-call? .MetroVault transfer u1000000 tx-sender 'SP2... none)

;; Transfer with memo
(contract-call? .MetroVault transfer u1000000 tx-sender 'SP2... (some 0x68656c6c6f))
```

### Querying Data

```clarity
;; Get city information
(contract-call? .MetroVault get-city u1)

;; Get city by name
(contract-call? .MetroVault get-city-by-name "Tokyo")

;; Get vault position
(contract-call? .MetroVault get-position tx-sender u1)

;; Check position health
(contract-call? .MetroVault get-position-health tx-sender u1)

;; Get global vault statistics
(contract-call? .MetroVault get-vault-stats)

;; Calculate required collateral for minting
(contract-call? .MetroVault calculate-required-collateral u1 u1000000)

;; Calculate maximum mintable amount
(contract-call? .MetroVault calculate-max-mintable u1 u10000000)
```

## Contract Functions

### Public Functions

#### City Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-city` | name, region, initial-growth-index, initial-infrastructure-score, initial-economic-acceleration | Register a new metropolitan area in the system |
| `update-city-metrics` | city-id, new-growth-index, new-infrastructure-score, new-economic-acceleration | Update growth metrics for a registered city |
| `deactivate-city` | city-id | Deactivate a city (admin only) |

#### Vault Operations

| Function | Parameters | Description |
|----------|------------|-------------|
| `open-position` | city-id, collateral-amount, mint-amount | Create new vault position with collateral |
| `add-collateral` | city-id, additional-amount | Add collateral to existing position |
| `mint-additional` | city-id, mint-amount | Mint more tokens against existing collateral |
| `close-position` | city-id, repay-amount | Repay tokens and withdraw collateral |

#### Token Operations

| Function | Parameters | Description |
|----------|------------|-------------|
| `transfer` | amount, sender, recipient, memo | Transfer sMETRO tokens between accounts |

#### Administrative Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `set-operator` | operator, authorized | Grant or revoke operator permissions |
| `set-oracle` | oracle | Set the oracle address for price feeds |
| `set-vault-paused` | paused | Pause or unpause vault operations |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-city` | city-id | City data tuple or none |
| `get-city-by-name` | name | City data tuple or none |
| `get-position` | owner, city-id | Position data tuple or none |
| `get-user-totals` | owner | User aggregate statistics |
| `get-position-health` | owner, city-id | Collateral ratio and health status |
| `get-vault-stats` | - | Global protocol statistics |
| `get-balance` | account | sMETRO token balance |
| `get-name` | - | Token name string |
| `get-symbol` | - | Token symbol string |
| `get-decimals` | - | Token decimal places |
| `get-total-supply` | - | Total sMETRO in circulation |
| `get-min-collateral-ratio` | - | Minimum required collateral ratio |
| `is-operator-authorized` | operator | Authorization status boolean |
| `get-oracle-address` | - | Current oracle principal or none |
| `calculate-required-collateral` | city-id, mint-amount | Required collateral for mint |
| `calculate-max-mintable` | city-id, collateral-amount | Maximum mintable tokens |

## Deployment Guide

### Testnet Deployment

1. Configure your Clarinet.toml with testnet settings:
```toml
[network]
name = "testnet"
deployment_fee_rate = 10
```

2. Deploy the contract:
```bash
cd MetroVault_contract
clarinet deployments apply --testnet
```

3. Verify deployment on the Stacks Explorer.

### Mainnet Deployment

1. Ensure thorough testing on testnet
2. Update Clarinet.toml for mainnet:
```toml
[network]
name = "mainnet"
deployment_fee_rate = 10
```

3. Deploy with caution:
```bash
clarinet deployments apply --mainnet
```

### Post-Deployment Setup

1. Set the oracle address:
```clarity
(contract-call? .MetroVault set-oracle 'SP_ORACLE_ADDRESS)
```

2. Authorize operators for metric updates:
```clarity
(contract-call? .MetroVault set-operator 'SP_OPERATOR_ADDRESS true)
```

3. Register initial cities:
```clarity
(contract-call? .MetroVault register-city
    "Tokyo"
    "Asia-Pacific"
    u12500    ;; 125% growth index
    u8500     ;; 85% infrastructure score
    u11000    ;; 110% economic acceleration
)
```

## Security Notes

### Access Control

- **Contract Owner**: Full administrative control including pausing, operator management, and city deactivation
- **Authorized Operators**: Can register cities and update metrics but cannot pause or modify access controls
- **Users**: Can only manage their own vault positions and transfer their own tokens

### Collateralization Safety

- All positions must maintain a minimum 150% collateralization ratio
- Partial withdrawals are validated to ensure remaining positions stay healthy
- Minimum deposit amount prevents dust attacks

### Pause Mechanism

- The contract includes an emergency pause function
- When paused, all vault operations (open, add, mint, close) are blocked
- Read-only functions remain accessible during pause

### Known Considerations

1. **Oracle Dependency**: City metrics rely on trusted operators/oracles. Ensure oracle addresses are verified before granting update permissions.

2. **Liquidation**: This contract version does not include automatic liquidation. Undercollateralized positions should be monitored off-chain.

3. **Price Feed Staleness**: The `last-updated` field tracks metric freshness. Implement off-chain monitoring to detect stale data.

4. **Integer Math**: Clarity uses integer arithmetic. Large calculations may experience precision loss due to division truncation.

5. **Re-entrancy**: Clarity's design prevents re-entrancy attacks, but follow best practices by updating state before external calls.

### Audit Recommendations

Before mainnet deployment:
- Conduct a professional security audit
- Perform extensive testnet validation
- Implement monitoring and alerting systems
- Establish incident response procedures

## License

This project is licensed under the MIT License. See the LICENSE file for details.

---

For questions, issues, or contributions, please open an issue on the project repository.
