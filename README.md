# MuniGov

Decentralized voting protocol enabling permissionless city council elections and municipal ordinance ratification with on-chain ballot aggregation and tamper-proof records.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

MuniGov is a Clarity smart contract built on the Stacks blockchain that provides a transparent, immutable, and permissionless governance framework for municipal-level decision making. The protocol enables communities to conduct city council elections and ratify ordinances without centralized intermediaries, ensuring every vote is recorded on-chain with full auditability.

## Features

### Voter Registration System
- Self-service voter registration with district assignment
- Active/inactive voter status management
- Prevention of duplicate registrations
- Total voter count tracking

### Permissionless Elections
- Any registered voter can create elections
- Candidates self-register with name and platform information
- Block-based voting periods with configurable duration
- Single vote per voter enforcement
- Real-time vote tallying
- Permissionless election finalization after end block

### Municipal Ordinance Voting
- Registered voters can propose ordinances
- Three-option voting: Yes, No, or Abstain
- Configurable voting duration in blocks
- Simple majority determination for pass/fail
- Complete vote breakdown retrieval

### On-Chain Ballot Aggregation
- All votes recorded immutably on the Stacks blockchain
- Prevents double voting through mapping-based tracking
- Real-time vote counts accessible via read-only functions
- Tamper-proof election and ordinance records

## Technical Specifications

| Specification | Value |
|---------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Contract Name | MuniGov |

### Data Structures

**Voter Record:**
- `registered-at`: Block height of registration
- `district`: ASCII string (max 50 characters)
- `is-active`: Boolean status

**Election Record:**
- `title`: ASCII string (max 100 characters)
- `description`: ASCII string (max 500 characters)
- `district`: ASCII string (max 50 characters)
- `start-block` / `end-block`: Voting period boundaries
- `is-active`: Boolean status
- `total-votes`: Running vote count
- `candidate-count`: Number of registered candidates
- `created-by`: Principal of election creator

**Ordinance Record:**
- `title`: ASCII string (max 100 characters)
- `description`: ASCII string (max 500 characters)
- `proposed-by`: Principal of proposer
- `start-block` / `end-block`: Voting period boundaries
- `yes-votes` / `no-votes` / `abstain-votes`: Vote breakdowns
- `total-votes`: Running vote count

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u1001 | ERR-NOT-AUTHORIZED | Caller lacks authorization |
| u1002 | ERR-ALREADY-REGISTERED | Voter already registered |
| u1003 | ERR-NOT-REGISTERED | Voter not registered |
| u1004 | ERR-ELECTION-NOT-FOUND | Election ID does not exist |
| u1005 | ERR-ELECTION-NOT-ACTIVE | Election is not active |
| u1006 | ERR-ELECTION-ENDED | Voting period has ended |
| u1007 | ERR-ALREADY-VOTED | Voter has already cast a vote |
| u1008 | ERR-INVALID-CANDIDATE | Candidate index is invalid |
| u1009 | ERR-ORDINANCE-NOT-FOUND | Ordinance ID does not exist |
| u1010 | ERR-ORDINANCE-NOT-ACTIVE | Ordinance is not active |
| u1011 | ERR-INVALID-VOTE | Vote option is invalid |
| u1012 | ERR-ELECTION-NOT-ENDED | Election has not ended yet |
| u1013 | ERR-ALREADY-CANDIDATE | Already registered as candidate |
| u1014 | ERR-REGISTRATION-CLOSED | Candidate registration closed |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Stacks Wallet](https://www.hiro.so/wallet) for deployment

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/MuniGov.git
cd MuniGov
```

2. Navigate to the contract directory:
```bash
cd MuniGov_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the Clarinet configuration:
```bash
clarinet check
```

5. Run tests:
```bash
npm test
```

Or using Clarinet directly:
```bash
clarinet test
```

## Usage Examples

### Voter Registration

Register as a voter in a specific district:

```clarity
;; Register as a voter in "District-1"
(contract-call? .MuniGov register-voter "District-1")
```

### Creating an Election

Create a new city council election with a 1000-block voting period:

```clarity
;; Create election (must be registered voter)
(contract-call? .MuniGov create-election
    "City Council Seat 5"
    "Election for City Council representative for District 5. Term: 4 years."
    "District-5"
    u1000)
```

### Registering as a Candidate

Register as a candidate for an existing election:

```clarity
;; Register as candidate for election ID 0
(contract-call? .MuniGov register-candidate
    u0
    "Jane Smith"
    "Committed to improving public transportation and green spaces.")
```

### Casting a Vote in an Election

Vote for a candidate by their index:

```clarity
;; Vote for candidate at index 0 in election 0
(contract-call? .MuniGov vote-election u0 u0)
```

### Proposing an Ordinance

Propose a new municipal ordinance:

```clarity
;; Propose an ordinance with 500-block voting period
(contract-call? .MuniGov propose-ordinance
    "Plastic Bag Ban Ordinance"
    "Prohibit single-use plastic bags in retail establishments within city limits."
    u500)
```

### Voting on an Ordinance

Cast a vote on an ordinance (1 = Yes, 2 = No, 3 = Abstain):

```clarity
;; Vote YES on ordinance ID 0
(contract-call? .MuniGov vote-ordinance u0 u1)

;; Vote NO on ordinance ID 0
(contract-call? .MuniGov vote-ordinance u0 u2)

;; Abstain on ordinance ID 0
(contract-call? .MuniGov vote-ordinance u0 u3)
```

### Querying Results

Check election and ordinance status:

```clarity
;; Get election details
(contract-call? .MuniGov get-election u0)

;; Get ordinance result after voting ends
(contract-call? .MuniGov get-ordinance-result u0)

;; Check if a voter has voted
(contract-call? .MuniGov has-voted-election u0 'ST1VOTER...)
```

## Contract Functions

### Public Functions

#### Voter Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-voter` | `(district (string-ascii 50))` | Register caller as voter in specified district |
| `deactivate-voter` | None | Deactivate caller's voter status |

#### Election Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-election` | `(title, description, district, duration-blocks)` | Create a new election |
| `register-candidate` | `(election-id, name, platform)` | Register as candidate for an election |
| `vote-election` | `(election-id, candidate-index)` | Cast vote for a candidate |
| `finalize-election` | `(election-id)` | Finalize election after end block |

#### Ordinance Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `propose-ordinance` | `(title, description, duration-blocks)` | Propose a new ordinance |
| `vote-ordinance` | `(ordinance-id, vote)` | Vote on ordinance (1=Yes, 2=No, 3=Abstain) |
| `finalize-ordinance` | `(ordinance-id)` | Finalize ordinance after end block |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-voter` | `(voter principal)` | Voter registration data |
| `is-voter-registered` | `(voter principal)` | Boolean registration status |
| `get-total-voters` | None | Total registered voter count |
| `get-election` | `(election-id uint)` | Election details |
| `get-election-count` | None | Total elections created |
| `get-candidate` | `(election-id, candidate-index)` | Candidate information |
| `has-voted-election` | `(election-id, voter)` | Whether voter has voted |
| `get-election-vote` | `(election-id, voter)` | Voter's election ballot |
| `get-ordinance` | `(ordinance-id uint)` | Ordinance details |
| `get-ordinance-count` | None | Total ordinances proposed |
| `has-voted-ordinance` | `(ordinance-id, voter)` | Whether voter has voted |
| `get-ordinance-vote` | `(ordinance-id, voter)` | Voter's ordinance ballot |
| `is-election-active` | `(election-id uint)` | Whether election accepts votes |
| `is-ordinance-active` | `(ordinance-id uint)` | Whether ordinance accepts votes |
| `get-ordinance-result` | `(ordinance-id uint)` | Final vote breakdown and pass/fail |
| `get-election-winner` | `(election-id uint)` | Election summary and finalization status |

## Deployment Guide

### Testnet Deployment

1. Configure your Stacks testnet account in `settings/Devnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

3. Verify deployment on the [Stacks Explorer](https://explorer.stacks.co/?chain=testnet)

### Mainnet Deployment

1. Ensure thorough testing on testnet

2. Configure mainnet settings in `settings/Mainnet.toml`

3. Generate and apply mainnet deployment:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

4. Verify the contract on [Stacks Explorer](https://explorer.stacks.co/)

### Post-Deployment Verification

After deployment, verify functionality by:

1. Registering a test voter
2. Creating a test election
3. Confirming read-only functions return expected data

## Security Notes

### Design Considerations

- **Permissionless Architecture**: While the protocol is permissionless, all voters must register before participating, creating an accountability layer.

- **Double-Vote Prevention**: The contract uses mapping-based tracking to ensure each voter can only vote once per election or ordinance.

- **Immutable Records**: All votes are recorded on-chain and cannot be modified after submission.

- **Block-Based Timing**: Voting periods are determined by block height, providing predictable and tamper-resistant deadlines.

### Recommendations

1. **Voter Verification**: The current implementation does not include identity verification. Production deployments should consider integrating with identity solutions or implementing additional voter verification mechanisms.

2. **Vote Privacy**: Votes are publicly visible on-chain. For elections requiring ballot secrecy, consider implementing zero-knowledge proof solutions.

3. **Sybil Resistance**: The protocol does not inherently prevent Sybil attacks. Implementing staking requirements or integration with reputation systems is recommended for high-stakes elections.

4. **Candidate Registration Window**: Currently, candidates can register until the election ends. Consider implementing a separate registration period that closes before voting begins.

5. **Quorum Requirements**: The current implementation has no minimum voter turnout requirements. Production deployments may want to add quorum thresholds.

6. **Upgrade Path**: The contract has no upgrade mechanism. Consider deploying behind a proxy pattern if upgradability is required.

### Audit Status

This contract has not been formally audited. A professional security audit is recommended before mainnet deployment with real governance implications.

## License

This project is open source. See the LICENSE file for details.

---

For questions, issues, or contributions, please open an issue on the project repository.
