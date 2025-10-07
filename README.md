# 💧 Blockchain-Based Water Usage Token

A Clarity smart contract for tokenizing water usage rights in arid regions, enabling farmers to trade, lease, and manage water allocations on the Stacks blockchain.

## 🌟 Features

- **🪙 Water Token System**: Fungible tokens representing water usage rights
- **🏞️ Water Rights Management**: Mint and manage location-based water allocations
- **🤝 Lease Agreements**: Create time-bound leases for water rights
- **📊 Usage Tracking**: Record and verify actual water consumption
- **💰 Token Trading**: Buy and sell water tokens with STX
- **🔍 Transparent Records**: All transactions and usage recorded on-chain

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for testing

### Installation

```bash
clarinet new water-usage-project
cd water-usage-project
```

Copy the contract code to `contracts/Blockchain-Based-Water.clar`

## 📋 Contract Functions

### 🔧 Admin Functions

- `mint-water-rights`: Create new water rights for a location
- `verify-usage`: Verify recorded water usage (oracle function)

### 👤 User Functions

- `transfer-tokens`: Transfer water tokens between users
- `create-lease`: Lease water rights to another user
- `end-lease`: Terminate an active lease agreement
- `record-usage`: Record actual water consumption
- `buy-tokens`: Purchase water tokens with STX
- `sell-tokens`: Sell water tokens for STX

### 📖 Read-Only Functions

- `get-balance`: Check user's token balance
- `get-water-rights`: Get water rights information
- `get-lease-info`: Get lease agreement details
- `get-usage-record`: Get usage records for verification
- `get-total-supply`: Get total token supply
- `is-lease-expired`: Check if lease has expired
- `get-available-allocation`: Get remaining allocation for water rights

## 💡 Usage Examples

### Mint Water Rights
```clarity
(contract-call? .Blockchain-Based-Water mint-water-rights 'SP1234... "Farm-A-Sector-1" u1000)
```

### Create Lease Agreement
```clarity
(contract-call? .Blockchain-Based-Water create-lease u1 'SP5678... u100 u144 u10)
```

### Record Water Usage
```clarity
(contract-call? .Blockchain-Based-Water record-usage u50)
```

### Buy Water Tokens
```clarity
(contract-call? .Blockchain-Based-Water buy-tokens u100)
```

## 🏗️ Architecture

The contract uses three main data structures:

1. **Water Rights**: Location-based allocations with usage tracking
2. **Lease Agreements**: Time-bound transfers with automatic expiry
3. **Usage Records**: Consumption tracking with verification status

## 🔒 Security Features

- Owner-only administrative functions
- Balance validation for all transfers
- Lease expiry enforcement
- Self-transfer prevention
- Input validation for all parameters

## 🧪 Testing

```bash
clarinet test
```

## 📈 Token Economics

- **Buy Rate**: 1000 µSTX per water token
- **Sell Rate**: 800 µSTX per water token (20% spread)
- **Lease Pricing**: Flexible per-block pricing set by lessors

## 🌍 Environmental Impact

This system promotes:
- 💧 Efficient water allocation in water-scarce regions
- 🌱 Sustainable farming practices through market mechanisms
- 📊 Transparent water usage monitoring
- 🤝 Collaborative resource sharing among farmers

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Submit a pull request

## 📄 License

MIT License - see LICENSE file for details

---

*Built with ❤️ for sustainable water management*
```

**Git Commit Message:**
```
feat: implement blockchain-based water usage token system with trading and leasing
```

**GitHub Pull Request Title:**
```
🚀 Add Blockchain-Based Water Usage Token Smart Contract
```

**GitHub Pull Request Description:**
```
## 💧 What's Added

This PR introduces a comprehensive water usage token system for managing water rights in arid regions:

### ✨ Key Features
- **Water Rights Tokenization**: Convert water allocations into tradeable fungible tokens
- **Lease Management**: Time-bound water rights leasing with automatic expiry
- **Usage Tracking**: On-chain recording and verification of actual water consumption  
- **Token Trading**: STX-based buying/selling mechanism with market spread
- **Multi-user Support**: Farmers can trade, lease, and manage water rights independently

### 🏗️ Technical Implementation
- **150+ lines** of production-ready Clarity code
- **Fungible token standard** for water rights representation
- **Three core data structures** for rights, leases, and usage tracking
- **Comprehensive error handling** with descriptive error codes
- **Read-only functions** for transparent data access

### 🔒 Security & Validation
- Owner-restricted administrative functions
- Balance validation for all token operations
- Input sanitization and boundary checks
- Prevention of self-transfers and invalid operations

### 📚 Documentation
- Complete README with usage examples
- Function reference and architecture overview
- Testing instructions and contribution guidelines

This system enables sustainable water management through blockchain technology, promoting efficient allocation and transparent usage tracking in water-scarce agricultural regions.
