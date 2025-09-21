# JurySelect

JurySelect is a decentralized voting system smart contract designed for jury selection and verdict systems on the Stacks blockchain. The contract enables transparent, immutable jury selection processes and voting mechanisms for legal proceedings.

## Features

- **Case Management**: Create and manage legal cases with configurable jury sizes and voting deadlines
- **Jury Pool Registration**: Allow potential jurors to register for specific cases
- **Transparent Jury Selection**: Judges can select jurors from the registered pool
- **Secure Voting System**: Selected jurors can cast votes with optional reasoning
- **Automated Verdict Calculation**: Automatic verdict finalization based on majority rule
- **Phase-Based Workflow**: Structured process from registration to final verdict
- **Immutable Records**: All votes and decisions are permanently recorded on the blockchain

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Clarity Version**: 2
- **Epoch**: 2.5
- **Maximum Jury Size**: 12 jurors per case
- **Voting Mechanism**: Simple majority (more than 50%)

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v14 or higher)
- [Stacks CLI](https://docs.stacks.co/stacks-cli/installation)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd JurySelect
```

2. Navigate to the contract directory:
```bash
cd JurySelect_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
npm test
```

## Usage Examples

### Creating a New Case

```clarity
;; Create a case with title, description, jury size, and voting duration
(contract-call? .JurySelect create-case
    "Criminal Case #123"
    "Theft charges against defendant"
    u6
    u1000) ;; 1000 blocks voting duration
```

### Registering for Jury Duty

```clarity
;; Register as a potential juror for case ID 1
(contract-call? .JurySelect register-for-jury u1)
```

### Selecting Jurors (Judge Only)

```clarity
;; Judge selects 6 jurors from the pool
(contract-call? .JurySelect select-jurors
    u1
    (list 'SP1ABC123... 'SP2DEF456... 'SP3GHI789... 'SP4JKL012... 'SP5MNO345... 'SP6PQR678...))
```

### Casting a Vote (Selected Jurors Only)

```clarity
;; Cast a guilty vote with reasoning
(contract-call? .JurySelect cast-vote
    u1
    true
    (some "Evidence clearly shows defendant's guilt"))

;; Cast a not guilty vote
(contract-call? .JurySelect cast-vote
    u1
    false
    (some "Reasonable doubt exists"))
```

## Contract Functions

### Public Functions

#### `create-case`
Creates a new legal case for jury selection and voting.

**Parameters:**
- `title` (string-ascii 100): Case title
- `description` (string-ascii 500): Case description
- `jury-size` (uint): Number of jurors needed (1-12)
- `voting-duration` (uint): Duration in blocks for voting period

**Returns:** `(response uint uint)` - Case ID on success

#### `register-for-jury`
Allows users to register as potential jurors for a specific case.

**Parameters:**
- `case-id` (uint): ID of the case to register for

**Returns:** `(response bool uint)` - Success confirmation

#### `select-jurors`
Enables judges to select jurors from the registered pool.

**Parameters:**
- `case-id` (uint): Case ID
- `selected-jurors` (list 12 principal): List of selected juror addresses

**Returns:** `(response bool uint)` - Success confirmation

#### `cast-vote`
Allows selected jurors to cast their votes on the case.

**Parameters:**
- `case-id` (uint): Case ID
- `vote` (bool): true for guilty, false for not guilty
- `reasoning` (optional string-ascii 300): Optional vote reasoning

**Returns:** `(response bool uint)` - Success confirmation

#### `close-voting`
Allows judges to manually close voting and finalize the verdict.

**Parameters:**
- `case-id` (uint): Case ID to close

**Returns:** `(response bool uint)` - Success confirmation

### Read-Only Functions

#### `get-case`
Retrieves case information by ID.

#### `get-jury-pool-member`
Gets information about a specific jury pool member.

#### `get-vote`
Retrieves vote information for a specific juror and case.

#### `get-verdict`
Gets verdict information including vote counts and final decision.

#### `get-case-counter`
Returns the total number of cases created.

#### `is-selected-juror`
Checks if a user is a selected juror for a specific case.

## Case Workflow Phases

1. **Registration Phase (0)**: Potential jurors can register for the case
2. **Selection Phase (1)**: Judge selects jurors from the pool
3. **Deliberation Phase (2)**: Selected jurors can cast votes
4. **Closed Phase (3)**: Voting is complete and verdict is finalized

## Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
::deploy_contract JurySelect
```

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`
2. Deploy using Clarinet:
```bash
clarinet deploy --testnet
```

### Mainnet Deployment

1. Configure your mainnet settings in `settings/Mainnet.toml`
2. Deploy using Clarinet:
```bash
clarinet deploy --mainnet
```

## Security Notes

### Important Considerations

- **Judge Authority**: Only the case creator (judge) can select jurors and manually close voting
- **Voting Integrity**: Each juror can only vote once per case
- **Time Constraints**: Votes must be cast before the voting deadline
- **Immutable Records**: All votes and verdicts are permanently stored on the blockchain
- **Access Control**: Only selected jurors can vote on cases

### Error Codes

- `u100`: Owner only operation
- `u101`: Case not found
- `u102`: Unauthorized access
- `u103`: Already exists (duplicate registration)
- `u104`: Invalid phase for operation
- `u105`: Already voted
- `u106`: Not a selected juror
- `u107`: Case not active
- `u108`: Voting period closed
- `u109`: Jury size exceeds maximum (12)
- `u110`: Jury size must be at least 1
- `u111`: Selected jurors count doesn't match required jury size

### Best Practices

1. **Jury Selection**: Ensure fair and random selection of jurors from the pool
2. **Voting Deadlines**: Set appropriate voting durations to allow adequate deliberation time
3. **Privacy**: Consider vote privacy implications as all data is public on the blockchain
4. **Testing**: Thoroughly test all contract functions before mainnet deployment
5. **Governance**: Implement proper governance mechanisms for contract upgrades if needed

## Testing

Run the test suite to verify contract functionality:

```bash
# Run all tests
npm test

# Run tests with coverage report
npm run test:report

# Watch mode for development
npm run test:watch
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## License

This project is licensed under the ISC License.