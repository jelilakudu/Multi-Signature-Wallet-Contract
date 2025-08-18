# 🔐 Multi-Signature Wallet Contract

A secure **Multi-Signature Wallet** smart contract built on the **Stacks blockchain** using Clarity. This contract enables multiple parties to jointly control funds, requiring a predefined number of confirmations before any transaction can be executed.

## ✨ Features

- 🏗️ **Initialize Wallet**: Set up a multi-sig wallet with custom owners and confirmation threshold
- 💰 **Deposit Funds**: Add STX tokens to the wallet
- 📝 **Submit Transactions**: Propose new transactions for execution
- ✅ **Confirm Transactions**: Approve pending transactions
- ❌ **Revoke Confirmations**: Remove your approval from pending transactions
- ⚡ **Execute Transactions**: Execute approved transactions automatically
- 👀 **Read Functions**: Query wallet state, owners, and transaction details

## 🚀 Quick Start

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Basic understanding of Clarity and Stacks blockchain

### Installation

1. Clone this repository:
```bash
git clone <your-repo-url>
cd Multi-Signature-Wallet-Contract
```

2. Install dependencies:
```bash
npm install
```

3. Test the contract:
```bash
clarinet test
```

## 📋 Usage Instructions

### 1. Initialize the Wallet 🏗️

First, initialize the wallet with a list of owners and required confirmations:

```clarity
(contract-call? .multi-signature-wallet-contract initialize 
  (list 'SP1234... 'SP5678... 'SP9ABC...) ;; List of owner addresses
  u2) ;; Required confirmations (2 out of 3)
```

### 2. Deposit Funds 💸

Any address can deposit STX to the wallet:

```clarity
(contract-call? .multi-signature-wallet-contract deposit)
```

### 3. Submit a Transaction 📤

Only owners can submit transactions:

```clarity
(contract-call? .multi-signature-wallet-contract submit-transaction
  'SP1A1C2FP05JHCA4FGVRT8J4DGP0RGTPE1YQVH3Z ;; Destination address
  u1000000) ;; Amount in microSTX
```

### 4. Confirm a Transaction ✔️

Owners can confirm pending transactions:

```clarity
(contract-call? .multi-signature-wallet-contract confirm-transaction u0) ;; Transaction ID
```

### 5. Execute a Transaction ⚡

Once enough confirmations are received, any owner can execute:

```clarity
(contract-call? .multi-signature-wallet-contract execute-transaction u0) ;; Transaction ID
```

## 🔍 Read-Only Functions

### Get Wallet Information
```clarity
;; Get all owners
(contract-call? .multi-signature-wallet-contract get-owners)

;; Get owner count
(contract-call? .multi-signature-wallet-contract get-owner-count)

;; Get required confirmations
(contract-call? .multi-signature-wallet-contract get-required-confirmations)

;; Get wallet balance
(contract-call? .multi-signature-wallet-contract get-wallet-balance)
```

### Get Transaction Information
```clarity
;; Get transaction details
(contract-call? .multi-signature-wallet-contract get-transaction u0)

;; Get total transaction count
(contract-call? .multi-signature-wallet-contract get-transaction-count)

;; Check if transaction is confirmed
(contract-call? .multi-signature-wallet-contract is-transaction-confirmed u0)

;; Get confirmation count for a transaction
(contract-call? .multi-signature-wallet-contract get-confirmation-count u0)

;; Check if specific owner confirmed a transaction
(contract-call? .multi-signature-wallet-contract is-confirmed-by u0 'SP1234...)
```

## 🛡️ Security Features

- **Owner Validation**: Only designated owners can submit, confirm, and execute transactions
- **Duplicate Protection**: Prevents duplicate confirmations from the same owner
- **Execution Protection**: Transactions can only be executed once
- **Balance Verification**: Ensures sufficient funds before execution
- **Threshold Enforcement**: Requires minimum confirmations before execution

## 📊 Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | `ERR_NOT_OWNER` | Caller is not a wallet owner |
| u101 | `ERR_ALREADY_CONFIRMED` | Transaction already confirmed by caller |
| u102 | `ERR_TX_NOT_FOUND` | Transaction does not exist |
| u103 | `ERR_TX_ALREADY_EXECUTED` | Transaction already executed |
| u104 | `ERR_INSUFFICIENT_CONFIRMATIONS` | Not enough confirmations to execute |
| u105 | `ERR_INVALID_THRESHOLD` | Invalid confirmation threshold |
| u106 | `ERR_INVALID_OWNER_COUNT` | Invalid number of owners |
| u107 | `ERR_DUPLICATE_OWNER` | Duplicate owner in initialization |
| u108 | `ERR_ZERO_ADDRESS` | Zero address not allowed |
| u109 | `ERR_INSUFFICIENT_BALANCE` | Insufficient wallet balance |

## 🧪 Testing

Run the test suite:

```bash
clarinet test
```

## 🔧 Development

### Project Structure
```
├── contracts/
│   └── multi-signature-wallet-contract.clar
├── tests/
├── Clarinet.toml
├── package.json
└── README.md
```

### Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Submit a pull request

## 📄 License

This project is open source and available under the MIT License.

## 🎯 Use Cases

- **DAO Treasury Management** 💼
- **Corporate Fund Management** 🏢  
- **Family Joint Accounts** 👨‍👩‍👧‍👦
- **Investment Group Funds** 📈
- **Escrow Services** 🤝

---

Built with ❤️ on the Stacks blockchain using Clarity smart contracts.
