## Overview

This PR introduces the risk-pool smart contract for decentralized peer-to-peer insurance. The contract enables the creation and management of insurance pools, automated premium calculations, policy issuance, and claim processing with transparent reserve management.

## Features Implemented

### Pool Management
- **Pool Creation**: Create insurance pools for different risk categories with customizable parameters
- **Risk Categorization**: Organize pools by risk type (weather, flight, health, equipment, etc.)
- **Premium Rate Configuration**: Set base premium rates and risk multipliers for actuarial pricing
- **Coverage Limits**: Define minimum and maximum coverage amounts per pool
- **Pool Status Control**: Activate/deactivate pools as needed

### Policy Management
- **Policy Purchase**: Policyholders can purchase coverage with automated premium calculation
- **Dynamic Pricing**: Risk-adjusted premiums based on coverage amount and pool parameters
- **Time-Bound Coverage**: Policies with configurable duration in blocks
- **Policy Tracking**: Complete policyholder history and active policy management
- **Policy Cancellation**: Allow policyholders to cancel active policies

### Claims Processing
- **Claim Filing**: Policyholders can file claims against active policies
- **Claim Validation**: Automatic validation of claim amounts against coverage limits
- **Claim Approval**: Pool managers can approve claims with specified payout amounts
- **Claim Rejection**: Ability to reject invalid or fraudulent claims
- **Claim Status Tracking**: Full claim lifecycle from filing to resolution

### Financial Management
- **Premium Collection**: Automatic premium aggregation into pool reserves
- **Reserve Fund Management**: Maintain adequate reserves for claim payouts
- **Payout Processing**: Distribute approved claim amounts from reserves
- **Financial Tracking**: Complete audit trail of premiums collected and claims paid

### Analytics & Reporting
- **Pool Statistics**: Track policies issued, claims filed, approved, and rejected
- **Pool Health Metrics**: Calculate reserve ratios and loss ratios
- **Performance Monitoring**: Real-time pool utilization and performance data
- **Claims Ratios**: Analyze claims patterns and pool sustainability

## Technical Implementation

### Data Structures
- **pools map**: Core pool configuration and financial state
- **policies map**: Individual policy records with coverage details
- **policyholder-policies map**: Quick lookup for policyholder policies
- **claims map**: Complete claim information and status
- **pool-statistics map**: Aggregated pool performance metrics

### Key Functions

#### Pool Operations
- `create-pool`: Initialize new insurance pool with parameters
- `update-pool-status`: Activate or deactivate pools
- `update-premium-rates`: Adjust pricing based on pool performance

#### Policy Operations
- `purchase-policy`: Issue new policy with premium calculation
- `cancel-policy`: Deactivate active policies

#### Claims Operations
- `file-claim`: Submit claim for policy coverage
- `approve-claim`: Approve and process claim payout
- `reject-claim`: Reject invalid claims

#### Analytics
- `calculate-premium`: Compute risk-adjusted premiums
- `get-pool-health`: Calculate financial health metrics

## Risk Management

- **Premium Validation**: Ensures adequate premiums relative to coverage
- **Reserve Requirements**: Maintains sufficient reserves for payouts
- **Coverage Limits**: Enforces min/max coverage per pool
- **Authorization Checks**: Manager-only functions for sensitive operations
- **Claim Validation**: Verifies claim amounts don't exceed coverage

## Actuarial Model

The contract uses a simple but effective actuarial model:
```
Premium = (Coverage × Base Rate × Risk Multiplier) / 10000
```

This allows for:
- Base rate adjustments based on historical data
- Risk multipliers for different risk categories
- Transparent pricing visible to all participants

## Contract Stats

- **Lines of Code**: 465
- **Public Functions**: 9
- **Read-Only Functions**: 9
- **Data Maps**: 5
- **Error Codes**: 10

## Security Considerations

- Manager authorization for claim approvals and pool configuration
- Policyholder authorization for filing claims
- Reserve balance checks before payouts
- Input validation on all parameters
- Status checks to prevent operations on inactive pools/policies

## Testing

The contract passes `clarinet check` with no errors. All functions have proper type checking and validation.

## Future Enhancements

- Oracle integration for parametric triggers
- Multi-signature approvals for large claims
- Reinsurance pool support
- Automated claim processing based on parametric data
- Governance token for decentralized pool management
- Premium refunds for unused coverage
- Staking mechanisms for pool operators
