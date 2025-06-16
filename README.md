# 🌍 Universal Basic Work Platform

A decentralized platform that issues Universal Basic Income (UBI) tokens for verified micro-tasks and community service work on the Stacks blockchain.

## 🚀 Features

- 📝 **Task Creation**: Create micro-tasks with custom rewards
- 💼 **Task Acceptance**: Workers can accept and complete available tasks  
- ✅ **Verification System**: Multi-verifier approval system for task completion
- 🪙 **UBI Token Rewards**: Earn UBI tokens for verified completed work
- 📊 **Reputation System**: Build reputation through successful task completion
- 👥 **Community Governance**: Authorized verifiers ensure work quality

## 🛠 How It Works

1. **Task Creators** post micro-tasks with token rewards
2. **Workers** accept and complete tasks
3. **Verifiers** review and approve completed work
4. **UBI Tokens** are automatically distributed upon verification
5. **Reputation** builds over time through successful completions

## 📋 Contract Functions

### 🏗 Setup Functions
- `initialize-contract()` - Initialize the platform with initial token supply
- `add-verifier(principal)` - Add authorized task verifiers
- `fund-contract(amount)` - Add more UBI tokens to the platform

### 📝 Task Management
- `create-task(title, description, reward, duration)` - Create a new task
- `accept-task(task-id)` - Accept an available task
- `complete-task(task-id)` - Mark task as completed
- `cancel-task(task-id)` - Cancel uncompleted task

### ✅ Verification
- `verify-task(task-id)` - Verify completed task (verifiers only)

### 📊 Read Functions
- `get-task(task-id)` - Get task details
- `get-user-profile(principal)` - Get user statistics
- `get-contract-stats()` - Get platform statistics
- `get-token-balance(principal)` - Check UBI token balance

## 🎯 Usage Example

```bash
# Initialize the contract
clarinet console
(contract-call? .universal-basic-work initialize-contract)

# Create a task
(contract-call? .universal-basic-work create-task 
  "Clean local park" 
  "Remove litter and maintain cleanliness in community park" 
  u100 
  u144) # 144 blocks duration

# Accept task
(contract-call? .universal-basic-work accept-task u1)

# Complete task
(contract-call? .universal-basic-work complete-task u1)

# Verify task (as authorized verifier)
(contract-call? .universal-basic-work verify-task u1)
```

## 🔧 Development

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing

### Setup
```bash
clarinet new universal-basic-work
cd universal-basic-work
# Copy contract files
clarinet check
clarinet test
```

### Testing
```bash
clarinet console
# Run contract interactions
```

## 🌟 Token Economics

- Workers earn UBI tokens for verified completed tasks
- Task creators fund their own task rewards
- Reputation increases with successful task completions
- Multi-verifier system ensures work quality

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Submit pull request with clear description

## 📄 License

MIT License - Build the future of decentralized work! 🚀
```

**Git Commit Message:**
```
feat: implement Universal Basic Work Platform MVP with task creation, verification, and UBI token rewards
```

**GitHub Pull Request Title:**
```
🚀 Add Universal Basic Work Platform - UBI for verified micro-tasks
```

**GitHub Pull Request Description:**
```
## 🌍 Universal Basic Work Platform MVP

This PR introduces a complete decentralized platform for issuing Universal Basic Income through verified micro-tasks and community service.

### ✨ What's Added
- **Smart Contract**: Complete Clarity implementation with task lifecycle management
- **UBI Token System**: Fungible token rewards for verified work completion  
- **Multi-Verifier System**: Ensures work quality through community verification
- **Reputation Tracking**: User statistics and reputation building
- **Task Management**: Full CRUD operations for micro-tasks
- **Documentation**: Comprehensive README with usage examples

### 🎯 Key Features
- Task creation with custom rewards and deadlines
- Worker acceptance and completion workflow
- Multi-signature verification system (configurable threshold)
- Automatic UBI token distribution upon verification
- User reputation and statistics tracking
- Contract funding and verifier management

### 🔧 Technical Implementation
- 150+ lines of clean, production-ready Clarity code
- Comprehensive error handling and validation
- Gas-optimized data structures and functions
- Read-only functions for frontend integration

Ready for deployment and testing on Stacks testnet! 🚀
