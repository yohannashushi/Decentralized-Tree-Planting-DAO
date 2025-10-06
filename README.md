# 🌳 Decentralized Tree Planting DAO

A blockchain-based decentralized autonomous organization for funding and verifying tree planting initiatives using NFTs and geodata verification.

## 🌟 Features

- 💰 **Treasury Management**: Community-funded treasury for tree planting projects
- 🗳️ **Proposal Voting**: Democratic voting system for funding decisions  
- 🌍 **Geodata Integration**: Location-based tree planting with coordinate verification
- ✅ **Verification System**: Authorized verifiers confirm actual tree planting
- 🎨 **Tree NFTs**: Mint NFTs for verified planted trees as proof of impact
- 👥 **Voting Power**: Contribution-based voting power system

## 🚀 Getting Started

### Prerequisites

- Clarinet CLI installed
- Stacks wallet for testing

### Installation

```bash
clarinet new tree-planting-dao
cd tree-planting-dao
```

Copy the contract code into `contracts/tree-planting-dao.clar`

### Testing

```bash
clarinet console
```

## 📖 Usage Guide

### 1. Initialize the Contract

```clarity
(contract-call? .tree-planting-dao initialize)
```

### 2. Contribute to Treasury

```clarity
(contract-call? .tree-planting-dao contribute-to-treasury u5000000)
```

### 3. Create Tree Planting Proposal

```clarity
(contract-call? .tree-planting-dao create-proposal 
  "Oak Trees in Central Park" 
  "Plant 50 oak trees to restore the ecosystem" 
  u2000000 
  40758895 
  -73985131)
```

### 4. Vote on Proposals

```clarity
(contract-call? .tree-planting-dao vote-on-proposal u1 true)
```

### 5. Finalize Approved Proposals

```clarity
(contract-call? .tree-planting-dao finalize-proposal u1)
```

### 6. Plant Trees

```clarity
(contract-call? .tree-planting-dao plant-tree 
  u1 
  "Oak" 
  40758895 
  -73985131)
```

### 7. Verify Tree Planting

```clarity
(contract-call? .tree-planting-dao verify-tree u1)
```

### 8. Mint Tree NFT

```clarity
(contract-call? .tree-planting-dao mint-tree-nft 
  u1 
  "https://metadata.trees.com/tree/1")
```

## 🔍 Read-Only Functions

- `get-proposal`: Get proposal details
- `get-tree`: Get tree information  
- `get-tree-nft`: Get NFT metadata
- `get-voting-power`: Check member's voting power
- `get-treasury-balance`: View current treasury funds
- `is-verifier`: Check if address is authorized verifier

## 🏗️ Contract Architecture

### Data Structures

- **Proposals**: Funding requests with geodata and voting results
- **Trees**: Planted tree records with verification status
- **Tree NFTs**: Transferable tokens representing verified trees
- **Members**: Voting power based on treasury contributions
- **Verifiers**: Authorized addresses for tree verification

### Workflow

1. 💵 Members contribute STX to treasury and gain voting power
2. 📝 Anyone can create tree planting proposals with location data
3. 🗳️ Members vote on proposals using their voting power
4. ✅ Approved proposals receive funding from treasury
5. 🌱 Proposers plant trees and record geodata
6. 🔍 Verifiers confirm actual tree planting
7. 🎨 Verified trees can be minted as transferable NFTs

## 🛡️ Security Features

- Owner-only verifier management
- Coordinate validation for realistic locations
- Voting period enforcement
- Double-voting prevention
- Authorization checks for all actions

## 🌱 Environmental Impact

Each verified tree represents real environmental impact:
- Carbon sequestration
- Biodiversity restoration  
- Ecosystem health improvement
- Community engagement

## 📊 Governance

- Voting power proportional to treasury contributions
- 144 block voting periods (~24 hours)
- Simple majority approval threshold
- Transparent proposal and voting history

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Add tests for new functionality
4. Submit pull request

## 📄 License

MIT License - Build the future of environmental restoration! 🌍
```

**Git Commit Message:**
```
feat: implement decentralized tree planting DAO with NFT verification system
```

**GitHub Pull Request Title:**
```
🌳 Add Decentralized Tree Planting DAO MVP
