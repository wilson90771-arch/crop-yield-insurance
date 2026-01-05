
A decentralized insurance platform that provides automated compensation to farmers based on environmental conditions affecting crop yields. The system uses weather and satellite data feeds to trigger insurance payouts without requiring manual claims processing.

## Overview

This smart contract enables farmers to purchase insurance policies that protect against crop loss due to adverse weather conditions. Oracle data providers submit verified environmental metrics, and when conditions fall below specified thresholds during critical growing periods, farmers automatically receive compensation.

## Core Features

### Policy Management
- Farmers can register insurance policies by specifying coverage amount, premium, crop type, and location coordinates
- Each policy has defined activation and expiration periods aligned with growing seasons
- Policies track thresholds for critical metrics like rainfall, temperature, and soil moisture

### Oracle Data Integration
- Authorized data providers submit weather and satellite observations
- Multiple oracles ensure data reliability through consensus mechanisms
- Data entries include temperature readings, precipitation levels, and vegetation health indices

### Automated Claims Processing
- System continuously monitors environmental conditions against policy thresholds
- When adverse conditions exceed duration thresholds, claims activate automatically
- Payouts calculate proportionally based on severity and duration of adverse conditions

### Premium Pool Management
- Contract maintains a reserve pool funded by premiums
- Administrative functions handle pool deposits and emergency withdrawals
- Pool balance ensures sufficient liquidity for claim settlements

## Technical Architecture

### Data Structures
- **Policies**: Store farmer details, coverage parameters, and status
- **Data Submissions**: Record timestamped environmental observations
- **Claims**: Track active claims with payout calculations
- **Oracle Registry**: Maintain list of authorized data providers

### Security Features
- Role-based access control for administrators and oracles
- Policy immutability once activated to prevent manipulation
- Minimum premium requirements to ensure pool sustainability
- Claim validation to prevent duplicate payouts

## Usage

### For Farmers
1. Register a policy with desired coverage amount and location
2. Pay required premium to activate coverage
3. Receive automatic payouts when conditions trigger claims

### For Data Providers
1. Register as authorized oracle with administrator approval
2. Submit verified environmental data at regular intervals
3. Maintain data accuracy to support fair claim processing

### For Administrators
1. Manage oracle authorizations
2. Monitor pool reserves and adjust parameters
3. Handle emergency situations requiring manual intervention

## Contract Functions

### Public Functions
- `register-policy`: Create new insurance policy
- `submit-environmental-data`: Oracle data submission
- `check-and-process-claim`: Evaluate conditions and trigger payouts
- `get-policy-details`: Query policy information
- `get-pool-balance`: View current reserve balance

### Administrative Functions
- `add-oracle`: Authorize new data provider
- `remove-oracle`: Revoke oracle permissions
- `deposit-to-pool`: Add funds to reserve
- `emergency-withdrawal`: Extract funds in critical situations

## Development

### Prerequisites
- Clarinet CLI installed
- Node.js and npm

### Setup
```bash
clarinet check
npm install
npm test
```

### Testing
Run comprehensive tests covering policy registration, data submission, claim processing, and edge cases.

## Configuration

See `Clarinet.toml` for network configurations and contract deployment settings.

## License

MIT
