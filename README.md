# CoverPool

An automated market maker (AMM) pool providing liquidity for synthetic Bitcoin transaction insurance derivatives, protecting against smart contract risk on the Stacks blockchain.

## Overview

CoverPool is a decentralized insurance protocol that enables users to purchase coverage against smart contract risks for Bitcoin transactions. Liquidity providers can earn fees by supplying capital to the pool, while coverage buyers can protect their assets against potential smart contract vulnerabilities.

## Features

- **Liquidity Pool Management**: Add and remove liquidity to earn trading fees
- **Coverage Purchase**: Buy insurance coverage for specified amounts and durations
- **Automated Premium Calculation**: Risk-adjusted premiums based on coverage amount and period
- **Claims Processing**: File claims within the coverage period to receive payouts
- **Coverage Cancellation**: Cancel active coverage with pro-rated refunds
- **LP Token System**: Proportional representation of liquidity provider shares
- **Emergency Controls**: Admin pause functionality and emergency withdrawal mechanism
- **On-Chain Policy Tracking**: Full transparency of all coverage policies

## Technical Specifications

### Smart Contract Details

- **Blockchain**: Stacks
- **Language**: Clarity
- **Version**: 1.0.0
- **Contract Name**: CoverPool

### Pool Parameters

- **Trading Fee**: 0.3% (30 basis points)
- **Minimum Liquidity**: 1,000 units
- **Maximum Coverage Period**: 52,560 blocks (~1 year, assuming 10-minute blocks)
- **Risk Multiplier**: 1.5x base premium
- **Maximum Policies per User**: 100

### Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | ERR_UNAUTHORIZED | Caller lacks required permissions |
| u101 | ERR_INSUFFICIENT_BALANCE | Insufficient LP tokens or STX balance |
| u102 | ERR_INVALID_AMOUNT | Amount must be greater than zero |
| u103 | ERR_POOL_EMPTY | Pool has no liquidity available |
| u104 | ERR_SLIPPAGE_TOO_HIGH | Transaction exceeds slippage tolerance |
| u105 | ERR_COVERAGE_NOT_FOUND | Coverage policy does not exist |
| u106 | ERR_COVERAGE_EXPIRED | Coverage period has ended |
| u107 | ERR_CLAIM_ALREADY_PROCESSED | Claim has already been filed |
| u108 | ERR_INVALID_COVERAGE_PERIOD | Coverage period exceeds maximum allowed |
| u109 | ERR_INSUFFICIENT_LIQUIDITY | Pool lacks sufficient funds for operation |

## Installation

### Prerequisites

- Node.js (v18 or higher)
- Clarinet CLI
- Stacks Wallet

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd CoverPool
```

2. Install dependencies:
```bash
cd CoverPool_contract
npm install
```

3. Verify installation:
```bash
clarinet check
```

## Usage Examples

### For Liquidity Providers

#### Add Liquidity

Provide STX to the pool and receive LP tokens representing your share:

```clarity
(contract-call? .CoverPool add-liquidity u1000000)
```

Returns the number of LP tokens minted.

#### Remove Liquidity

Burn LP tokens to withdraw your proportional share of the pool:

```clarity
(contract-call? .CoverPool remove-liquidity u500000)
```

Returns the amount of STX withdrawn.

#### Check LP Balance

View your liquidity provider position:

```clarity
(contract-call? .CoverPool get-lp-balance tx-sender)
```

### For Coverage Buyers

#### Calculate Premium

Estimate the cost of coverage before purchasing:

```clarity
(contract-call? .CoverPool calculate-premium u5000000 u5256)
```

Parameters:
- `coverage-amount`: Amount of coverage in microSTX
- `coverage-period`: Duration in blocks (~1 month = 4,380 blocks)

#### Buy Coverage

Purchase insurance coverage for your assets:

```clarity
(contract-call? .CoverPool buy-coverage u5000000 u5256)
```

Returns a unique coverage ID for your policy.

#### View Coverage Policy

Check the details of a specific coverage policy:

```clarity
(contract-call? .CoverPool get-coverage-policy u1)
```

#### Get User Coverage IDs

List all coverage policies for a user:

```clarity
(contract-call? .CoverPool get-user-coverage-ids tx-sender)
```

#### File a Claim

Submit a claim for an active coverage policy:

```clarity
(contract-call? .CoverPool file-claim u1)
```

Returns the coverage payout amount.

#### Cancel Coverage

Cancel an active policy and receive a pro-rated refund:

```clarity
(contract-call? .CoverPool cancel-coverage u1)
```

### Pool Information

#### Get Pool Balance

View the current state of the liquidity pool:

```clarity
(contract-call? .CoverPool get-pool-balance)
```

Returns:
- `stx-balance`: Total STX in the pool
- `coverage-tokens`: Coverage tokens outstanding
- `total-lp-tokens`: Total LP tokens issued

#### Check Pause Status

Verify if the contract is currently paused:

```clarity
(contract-call? .CoverPool is-paused)
```

## Contract Functions Documentation

### Read-Only Functions

#### `get-pool-balance`
Returns the current pool state including STX balance, coverage tokens, and total LP tokens.

**Returns**: `{stx-balance: uint, coverage-tokens: uint, total-lp-tokens: uint}`

#### `get-lp-balance (provider principal)`
Retrieves the LP token balance and last deposit block for a liquidity provider.

**Parameters**:
- `provider`: Principal address of the liquidity provider

**Returns**: `{lp-tokens: uint, last-deposit-block: uint}`

#### `get-coverage-policy (coverage-id uint)`
Fetches details of a specific coverage policy.

**Parameters**:
- `coverage-id`: Unique identifier for the coverage policy

**Returns**: `(optional {holder: principal, coverage-amount: uint, premium-paid: uint, start-block: uint, end-block: uint, active: bool, claimed: bool})`

#### `get-user-coverage-ids (user principal)`
Lists all coverage policy IDs associated with a user.

**Parameters**:
- `user`: Principal address of the coverage holder

**Returns**: `(list 100 uint)`

#### `calculate-premium (coverage-amount uint) (coverage-period uint)`
Calculates the premium cost for coverage based on amount and duration.

**Parameters**:
- `coverage-amount`: Amount of coverage requested
- `coverage-period`: Duration in blocks

**Returns**: `uint` (premium amount)

**Formula**: `(coverage-amount * coverage-period / 52560) * 1.5`

#### `calculate-lp-tokens (stx-amount uint)`
Calculates the number of LP tokens to mint for a given STX deposit.

**Parameters**:
- `stx-amount`: Amount of STX being deposited

**Returns**: `uint` (LP tokens to mint)

#### `is-paused`
Returns the current pause state of the contract.

**Returns**: `bool`

### Public Functions

#### `add-liquidity (stx-amount uint)`
Deposits STX into the pool and mints proportional LP tokens.

**Parameters**:
- `stx-amount`: Amount of STX to deposit

**Returns**: `(ok uint)` - Number of LP tokens minted

**Errors**:
- ERR_UNAUTHORIZED: Contract is paused
- ERR_INVALID_AMOUNT: Amount is zero or invalid

#### `remove-liquidity (lp-tokens uint)`
Burns LP tokens and withdraws proportional STX from the pool.

**Parameters**:
- `lp-tokens`: Number of LP tokens to burn

**Returns**: `(ok uint)` - Amount of STX withdrawn

**Errors**:
- ERR_INSUFFICIENT_BALANCE: Insufficient LP tokens
- ERR_INVALID_AMOUNT: Amount is zero or invalid
- ERR_POOL_EMPTY: No liquidity in pool
- ERR_INSUFFICIENT_LIQUIDITY: Pool cannot fulfill withdrawal

#### `buy-coverage (coverage-amount uint) (coverage-period uint)`
Purchases insurance coverage by paying a calculated premium.

**Parameters**:
- `coverage-amount`: Amount of coverage to purchase
- `coverage-period`: Duration in blocks (max 52,560)

**Returns**: `(ok uint)` - Coverage policy ID

**Errors**:
- ERR_UNAUTHORIZED: Contract is paused
- ERR_INVALID_AMOUNT: Invalid coverage amount
- ERR_INVALID_COVERAGE_PERIOD: Period exceeds maximum or is zero
- ERR_INSUFFICIENT_LIQUIDITY: Pool cannot provide requested coverage

#### `file-claim (coverage-id uint)`
Files a claim on an active coverage policy and receives payout.

**Parameters**:
- `coverage-id`: ID of the coverage policy to claim

**Returns**: `(ok uint)` - Payout amount

**Errors**:
- ERR_COVERAGE_NOT_FOUND: Policy does not exist or is inactive
- ERR_UNAUTHORIZED: Caller is not the policy holder
- ERR_CLAIM_ALREADY_PROCESSED: Claim already filed
- ERR_COVERAGE_EXPIRED: Coverage period has ended
- ERR_INSUFFICIENT_LIQUIDITY: Pool cannot fulfill payout

#### `cancel-coverage (coverage-id uint)`
Cancels an active coverage policy and issues a pro-rated refund.

**Parameters**:
- `coverage-id`: ID of the coverage policy to cancel

**Returns**: `(ok uint)` - Refund amount

**Errors**:
- ERR_COVERAGE_NOT_FOUND: Policy does not exist or is inactive
- ERR_UNAUTHORIZED: Caller is not the policy holder
- ERR_COVERAGE_EXPIRED: Coverage period has ended

**Refund Calculation**: `(premium-paid * blocks-remaining) / total-blocks`

### Admin Functions

#### `toggle-pause`
Toggles the pause state of the contract. Only callable by contract owner.

**Returns**: `(ok bool)` - New pause state

**Errors**:
- ERR_UNAUTHORIZED: Caller is not contract owner

#### `emergency-withdraw`
Withdraws all STX from the pool. Only callable by contract owner when contract is paused.

**Returns**: `(ok uint)` - Amount withdrawn

**Errors**:
- ERR_UNAUTHORIZED: Caller is not contract owner or contract not paused
- ERR_POOL_EMPTY: No funds to withdraw

## Deployment Guide

### Local Development

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```bash
(contract-call? .CoverPool ...)
```

### Testnet Deployment

1. Configure your deployment settings in `Clarinet.toml`

2. Deploy to testnet:
```bash
clarinet deployments apply -d testnet
```

3. Verify deployment:
```bash
clarinet deployments check -d testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet

2. Configure mainnet deployment:
```bash
clarinet deployments generate --mainnet
```

3. Deploy to mainnet:
```bash
clarinet deployments apply -d mainnet
```

4. Verify the contract on a Stacks explorer

## Testing

Run the test suite:

```bash
npm test
```

Run tests with coverage report:

```bash
npm run test:report
```

Run tests in watch mode:

```bash
npm run test:watch
```

## Security Notes

### Audit Status

This contract has not been formally audited. Use at your own risk.

### Known Considerations

1. **Oracle Dependency**: The contract does not include an oracle mechanism to verify actual smart contract failures. Claims must be processed manually based on off-chain verification.

2. **Coverage Limits**: Maximum of 100 policies per user due to list length constraints in Clarity.

3. **No Slippage Protection**: The contract calculates premiums deterministically but does not include dynamic slippage protection for rapidly changing pool conditions.

4. **Emergency Controls**: The contract owner has emergency withdrawal capabilities when the contract is paused. This is a centralized risk factor.

5. **Premium Calculation**: The premium formula is simplified and uses a fixed risk multiplier. Real-world implementations should consider dynamic risk assessment.

6. **Block Time Assumptions**: Coverage periods are calculated based on 10-minute block times. Actual block times may vary.

### Best Practices for Users

#### Liquidity Providers
- Understand that providing liquidity exposes you to potential claims
- Monitor pool utilization and coverage outstanding
- Consider the lock-up period and withdrawal restrictions

#### Coverage Buyers
- Carefully review coverage terms and expiration blocks
- Ensure sufficient STX balance for premium payment
- Understand that claims require proof of smart contract failure
- Note that premiums are non-refundable except via cancellation

#### General Security
- Always verify contract addresses before interacting
- Start with small amounts when testing
- Keep track of your coverage policy IDs
- Monitor your LP positions regularly
- Understand the risk of smart contract vulnerabilities

### Emergency Procedures

In case of critical vulnerabilities:
1. Contract owner can pause the contract using `toggle-pause`
2. When paused, no new coverage can be purchased and no liquidity can be added
3. Emergency withdrawal can be performed by contract owner if necessary
4. Existing coverage policies remain valid until expiration

## Architecture

### State Management

The contract maintains three primary state components:

1. **Pool State**: Tracks STX balance, coverage tokens, and total LP tokens
2. **Liquidity Provider State**: Maps providers to their LP token balances
3. **Coverage Policy State**: Maps policy IDs to coverage details

### AMM Model

CoverPool uses a simplified constant product formula for LP token calculation:

```
LP_tokens = (STX_amount * total_LP_tokens) / pool_STX_balance
```

For the first deposit, LP tokens equal the STX amount deposited.

### Premium Calculation

Premiums are calculated using a time-weighted formula with a risk adjustment:

```
base_premium = (coverage_amount * coverage_period) / 52560
risk_adjusted_premium = base_premium * 1.5
```

This provides linear pricing based on coverage duration, with a 50% risk premium.

## License

ISC

## Contributing

Contributions are welcome. Please submit pull requests or open issues for bugs and feature requests.

## Support

For questions and support, please open an issue in the repository.

## Disclaimer

This software is provided as-is without any warranties. Users interact with this contract at their own risk. Always conduct thorough testing and consider professional audits before using in production with real assets.
