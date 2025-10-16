
**Smart Fire Safety Contracts - Community Fire Relief Pool System**

FireAid is a decentralized fire relief system built on the Stacks blockchain using Clarity smart contracts. It enables communities to create emergency relief pools for fire-related disasters, allowing residents to contribute funds and claim assistance when they experience fire damage.

## 🎯 Purpose

Fire emergencies can devastate communities and individuals. FireAid provides a transparent, decentralized way for communities to:

- Pool resources for fire emergency relief
- Provide immediate financial assistance to fire victims
- Create a transparent and trustworthy relief distribution system
- Enable community-driven disaster preparedness

## 🏗️ System Architecture

The FireAid system consists of two main smart contracts:

### 1. Fire Relief Pool Contract (`fire-relief-pool.clar`)
- **Pool Management**: Creates and manages community relief pools
- **Contributions**: Allows community members to contribute STX to relief pools
- **Pool Statistics**: Tracks total contributions, contributor counts, and pool status
- **Admin Functions**: Pool creation, activation, and emergency controls

### 2. Emergency Claims Contract (`emergency-claims.clar`)
- **Claim Processing**: Handles fire damage claims from community members
- **Verification System**: Multi-step claim verification process
- **Fund Disbursement**: Automated relief fund distribution to verified claimants
- **Claim History**: Maintains transparent records of all claims and payouts

## 🔧 Core Features

### Pool Management
- Community-based relief pools with unique identifiers
- Contribution tracking with contributor rewards
- Pool activation/deactivation controls
- Emergency fund withdrawal mechanisms

### Claim System
- Fire damage claim submission with evidence requirements
- Multi-stage verification process (pending → verified → paid)
- Maximum claim limits to ensure fair distribution
- Cooling-off periods to prevent abuse

### Transparency & Security
- All transactions recorded on-chain for full transparency
- Community-driven governance through pool administrators
- Built-in safeguards against fraud and abuse
- Emergency controls for critical situations

## 💰 How It Works

### For Contributors
1. **Join a Pool**: Connect to an existing community pool or create a new one
2. **Contribute Funds**: Send STX to the relief pool to build emergency reserves
3. **Earn Recognition**: Track your contributions and community impact
4. **Community Benefits**: Access to relief funds if you experience fire damage

### For Claimants
1. **Submit Claim**: File a fire damage claim with required documentation
2. **Verification Process**: Claims are verified through community processes
3. **Receive Relief**: Approved claims receive immediate STX disbursement
4. **Transparent History**: All claims and payments are publicly verifiable

## 🚀 Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Basic understanding of Clarity smart contracts
- STX testnet tokens for testing

### Installation
```bash
# Clone the project
git clone <repository-url>
cd fire-aid

# Check contract syntax
clarinet check

# Run tests
clarinet test

# Deploy to testnet
clarinet deploy --testnet
```

### Contract Deployment
1. Deploy the `fire-relief-pool` contract first
2. Deploy the `emergency-claims` contract
3. Initialize pools through contract calls
4. Set up community governance parameters

## 📋 Contract Functions

### Fire Relief Pool Contract
- `create-pool`: Initialize a new community relief pool
- `contribute-to-pool`: Add STX to an existing pool
- `get-pool-info`: Retrieve pool statistics and status
- `activate-pool`: Enable claims for a pool
- `emergency-withdraw`: Admin function for emergency situations

### Emergency Claims Contract
- `submit-claim`: File a fire damage claim
- `verify-claim`: Community verification of claims
- `process-payout`: Distribute approved claim funds
- `get-claim-status`: Check the status of a claim
- `get-claim-history`: View historical claims data

## 🔒 Security Features

- **Access Controls**: Role-based permissions for pool management
- **Rate Limiting**: Cooling-off periods between claims
- **Verification Gates**: Multi-step claim verification process
- **Emergency Stops**: Circuit breakers for critical situations
- **Transparent Auditing**: All operations recorded on-chain

## 🌍 Community Impact

FireAid empowers communities to:
- Build resilient disaster response systems
- Provide immediate relief to fire victims
- Create transparent, trustworthy mutual aid networks
- Develop proactive fire safety and preparedness programs

## 📈 Future Enhancements

- Integration with fire department verification systems
- IoT sensor integration for automatic fire detection
- Insurance company partnerships
- Multi-token support beyond STX
- Mobile app for easier access and management

## 🤝 Contributing

We welcome contributions to improve FireAid! Please see our contributing guidelines and submit pull requests for:
- Code improvements and bug fixes
- Documentation updates
- Test coverage enhancements
- Feature suggestions and implementations

## 📜 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🆘 Support

For questions, issues, or support:
- Create an issue in this repository
- Join our community Discord
- Email: support@fireaid.community

---

**FireAid - Building resilient communities through decentralized fire relief** 🔥❤️