# Community Composting Network Smart Contract

A decentralized composting network built on Stacks blockchain that coordinates organic waste processing and rewards contributors with tokens.

## Overview

The Community Composting Network enables communities to:
- Register composting facilities
- Track organic waste contributions
- Process waste in batches
- Reward contributors with COMPOST tokens
- Build reputation scores for participants

## Features

### 🏭 Facility Management
- Register composting facilities with capacity limits
- Set custom reward rates per facility
- Track processing loads and total throughput
- Activate/deactivate facilities

### 👥 User System
- User profiles with contribution tracking
- Reputation scoring system
- User verification by contract owner
- Reward balance tracking

### ♻️ Waste Processing
- Submit organic waste contributions by type and weight
- Batch processing system for efficiency
- Automatic reward calculation and distribution
- Processing status tracking

### 🪙 Token Economics
- COMPOST fungible tokens as rewards
- Configurable reward rates per facility
- Transparent token supply management
- Direct token transfers to contributors

## Smart Contract Functions

### Public Functions

#### Facility Management
- `register-facility(name, location, capacity, reward-rate)` - Register a new composting facility
- `process-batch(facility-id, contribution-ids)` - Process waste contributions in batches
- `complete-batch(batch-id)` - Mark processing batch as completed

#### User Functions
- `register-user()` - Create user profile
- `submit-waste(facility-id, waste-type, weight-kg)` - Submit organic waste contribution
- `verify-user(user)` - Verify user account (owner only)

### Read-Only Functions
- `get-facility(facility-id)` - Get facility details
- `get-user-profile(user)` - Get user profile information
- `get-contribution(contribution-id)` - Get waste contribution details
- `get-batch(batch-id)` - Get processing batch information
- `get-token-balance(user)` - Get user's COMPOST token balance
- `get-total-supply()` - Get total token supply

## Data Structures

### Facility
```clarity
{
  owner: principal,
  name: string-ascii 64,
  location: string-ascii 128,
  capacity: uint,
  current-load: uint,
  reward-rate: uint,
  is-active: bool,
  total-processed: uint
}
```

### User Profile
```clarity
{
  total-contributions: uint,
  total-rewards: uint,
  reputation-score: uint,
  is-verified: bool
}
```

### Waste Contribution
```clarity
{
  contributor: principal,
  facility-id: uint,
  waste-type: string-ascii 32,
  weight-kg: uint,
  timestamp: uint,
  processed: bool,
  reward-amount: uint
}
```

### Processing Batch
```clarity
{
  facility-id: uint,
  total-weight: uint,
  start-time: uint,
  estimated-completion: uint,
  status: string-ascii 20,
  participants: uint
}
```

## Usage Examples

### 1. Register a Composting Facility
```clarity
(contract-call? .community-composting register-facility 
  "Green Valley Compost" 
  "123 Eco Street, Green City" 
  u5000  ;; 5000kg capacity
  u15    ;; 15 tokens per kg
)
```

### 2. Submit Organic Waste
```clarity
(contract-call? .community-composting submit-waste 
  u1            ;; facility-id
  "food-scraps" ;; waste-type
  u25           ;; 25kg
)
```

### 3. Process Waste Batch
```clarity
(contract-call? .community-composting process-batch 
  u1                    ;; facility-id
  (list u1 u2 u3 u4)   ;; contribution-ids
)
```

## Error Codes

- `u100` - Owner only operation
- `u101` - Resource not found
- `u102` - Resource already exists
- `u103` - Insufficient balance
- `u104` - Invalid amount
- `u105` - Facility inactive
- `u106` - Unauthorized operation

## Token Economics

### Base Reward Rate
- Default: 10 COMPOST tokens per kg of organic waste
- Facilities can set custom rates (minimum 1 token/kg)

### Reputation System
- Base reputation: 100 points
- +1 point per waste contribution
- +50 points for verified users
- Higher reputation may unlock future benefits

### Supply Management
- Initial supply: 1,000,000 COMPOST tokens
- New tokens minted when processing batches
- Tokens transferred directly to contributors upon processing

## Deployment

### Prerequisites
- Stacks node access
- Clarity CLI or Clarinet
- STX tokens for deployment fees

### Deploy Steps
1. Compile the contract using Clarinet
2. Deploy to testnet for testing
3. Deploy to mainnet for production

```bash
clarinet console
::deploy_contract community-composting community-composting.clar
```

## Testing

Use Clarinet for comprehensive testing:

```bash
clarinet test
```

Test scenarios include:
- Facility registration and management
- User registration and waste submission
- Batch processing and reward distribution
- Error handling for edge cases
- Token balance verification

## Security Considerations

- Facility owners can only process their own facilities
- Users cannot double-spend contributions
- Capacity limits prevent overflow
- Only contract owner can verify users
- Processing requires valid contribution IDs

## Future Enhancements

- Multi-signature facility management
- Time-locked token rewards for long-term incentives
- Carbon credit integration
- Mobile app integration
- Community governance features
- Advanced composting metrics and quality tracking

## Contributing

1. Fork the repository
2. Create feature branch
3. Write tests for new functionality
4. Submit pull request with detailed description

## License

MIT License - see LICENSE file for details

## Support

For technical support or questions:
- Create an issue in the repository
- Contact the development team
- Check the Stacks documentation for Clarity development