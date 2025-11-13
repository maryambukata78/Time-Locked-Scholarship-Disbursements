# 🎓 Time-Locked Scholarship Disbursements

A Clarity smart contract that enables conditional releases of scholarship funds as students hit milestones, ensuring proper fund utilization through auditable on-chain conditions.

## 🌟 Features

- **📋 Milestone-Based Disbursements**: Funds are released only when students complete verified milestones
- **⏰ Time-Lock Protection**: Additional time delays prevent hasty disbursements
- **🔐 Multi-Party Authorization**: Requires both student submission and provider verification
- **📊 Full Transparency**: All conditions and transactions are auditable on-chain
- **💰 Fund Security**: Prevents misuse through strict validation and escrow mechanics

## 🏗️ Contract Architecture

### Data Structures

- **Scholarships**: Track student, provider, amounts, and status
- **Milestones**: Define requirements, time locks, and completion status
- **Fund Management**: Secure escrow of scholarship funds

### Key Functions

#### Administrative Functions
- `create-scholarship`: Initialize new scholarship with milestones
- `verify-milestone`: Provider approves completed milestones

#### Student Functions  
- `submit-milestone-completion`: Submit milestone for verification
- `disburse-funds`: Claim verified and time-unlocked funds

#### Read-Only Functions
- `get-scholarship`: Retrieve scholarship details
- `get-milestone`: View milestone information
- `check-disbursement-eligibility`: Check if funds can be disbursed

## 🚀 Quick Start

### Deploy Contract

```bash
clarinet deployments generate --devnet
clarinet deployments apply -d deployments/devnet.yaml
```

### Create a Scholarship

```clarity
(contract-call? .Time-Locked-Scholarship-Disbursements create-scholarship
  'ST1STUDENT123...                    ;; student principal
  u1000000                             ;; 10 STX total
  (list "Complete Course 1" "Submit Project" "Final Exam")
  (list u300000 u400000 u300000)       ;; amounts per milestone
  (list u144 u288 u432)                ;; time locks in blocks (~1, 2, 3 days)
)
```

### Submit Milestone Completion

```clarity
(contract-call? .Time-Locked-Scholarship-Disbursements submit-milestone-completion
  u1     ;; scholarship-id
  u1     ;; milestone-id
)
```

### Verify Milestone (Provider Only)

```clarity
(contract-call? .Time-Locked-Scholarship-Disbursements verify-milestone
  u1     ;; scholarship-id  
  u1     ;; milestone-id
)
```

### Disburse Funds

```clarity
(contract-call? .Time-Locked-Scholarship-Disbursements disburse-funds
  u1     ;; scholarship-id
  u1     ;; milestone-id  
)
```

## 📋 Usage Workflow

### 1. 🎯 Scholarship Creation
- Scholarship provider calls `create-scholarship` with student details
- Defines milestones, amounts, and time locks
- Funds are escrowed in the contract

### 2. 📝 Milestone Submission  
- Student completes real-world milestone
- Calls `submit-milestone-completion` to mark completion
- Milestone enters verification queue

### 3. ✅ Verification Process
- Scholarship provider reviews submitted milestone
- Calls `verify-milestone` to approve completion
- Milestone becomes eligible for disbursement

### 4. 💸 Fund Release
- After time-lock period expires
- Student (or anyone) calls `disburse-funds`
- Funds are transferred to student's wallet

## 🔒 Security Features

### Access Control
- ✅ Only contract owner can create scholarships
- ✅ Only designated students can submit milestones  
- ✅ Only scholarship providers can verify milestones
- ✅ Anyone can trigger disbursement (once eligible)

### Fund Protection
- 💰 Funds held in secure contract escrow
- ⏰ Time-lock prevents immediate disbursement
- 🔍 Multi-step verification process
- 📊 Transparent audit trail

## 🧪 Testing

```bash
clarinet test
```

## 📄 Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-SCHOLARSHIP-EXISTS | Scholarship already exists |
| u102 | ERR-SCHOLARSHIP-NOT-FOUND | Scholarship doesn't exist |
| u103 | ERR-MILESTONE-NOT-FOUND | Milestone doesn't exist |
| u104 | ERR-MILESTONE-ALREADY-COMPLETED | Milestone already processed |
| u105 | ERR-INSUFFICIENT-FUNDS | Not enough funds available |
| u106 | ERR-INVALID-MILESTONE | Invalid milestone configuration |
| u107 | ERR-TIME-LOCKED | Time lock period not yet expired |
| u108 | ERR-NOT-STUDENT | Caller is not the scholarship student |

## 🎯 Impact

- **🛡️ Reduces Fund Misuse**: Strict milestone verification prevents improper spending
- **📈 Improves Accountability**: On-chain tracking creates transparent audit trails  
- **⚡ Automates Processes**: Smart contracts eliminate manual payment processing
- **🔐 Enhances Security**: Time locks and multi-party approval reduce risks

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📝 License

This project is licensed under the MIT License - see the LICENSE file for details.

---

Built with ❤️ using [Clarity](https://clarity-lang.org/) and [Clarinet](https://github.com/hirosystems/clarinet)
