# Procrastination-Refactoring-Backlog

A blockchain-based task management system that migrates tasks from 'Do It Now' to 'Legacy TODOs' with zero-downtime procrastination.

## Overview

This smart contract project implements a humorous yet functional approach to task management on the Stacks blockchain. It leverages Clarity smart contracts to create an immutable record of procrastinated tasks, deadline adjustments, and motivation tracking.

## Core Concepts

The system consists of two primary smart contracts that work together to manage the lifecycle of procrastinated tasks:

### 1. Deadline Reality Diff Engine
Computes the delta between planned timelines and emotionally convenient estimates. This contract tracks:
- Original deadlines vs. adjusted deadlines
- Reality coefficient calculations
- Timeline drift metrics
- Excuse validation scoring

### 2. Motivation Garbage Collector
Periodically frees abandoned ambitions from memory after repeated context switching. This contract manages:
- Task abandonment tracking
- Context-switch event logging
- Motivation decay calculations
- Automated cleanup of stale ambitions

## Features

- **Immutable Task History**: All procrastination events are recorded on-chain
- **Deadline Flexibility**: Automatic recalculation of "realistic" timelines
- **Motivation Metrics**: Track and quantify the decay of initial enthusiasm
- **Context-Switch Tracking**: Log every distraction that derailed your focus
- **Garbage Collection**: Automated cleanup of abandoned tasks after threshold breaches

## Technical Stack

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Development Tool**: Clarinet
- **Testing Framework**: Vitest

## Project Structure

```
Procrastination-Refactoring-Backlog/
├── contracts/
│   ├── deadline-reality-diff-engine.clar
│   └── motivation-garbage-collector.clar
├── tests/
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js (for testing framework)

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd Procrastination-Refactoring-Backlog

# Install dependencies
npm install
```

### Development

```bash
# Check contract syntax
clarinet check

# Run tests
clarinet test

# Start local console
clarinet console
```

## Contract Interactions

### Deadline Reality Diff Engine

```clarity
;; Create a new deadline adjustment
(contract-call? .deadline-reality-diff-engine adjust-deadline task-id original-deadline new-deadline excuse)

;; Calculate reality coefficient
(contract-call? .deadline-reality-diff-engine calculate-drift task-id)

;; Get deadline history
(contract-call? .deadline-reality-diff-engine get-deadline-history task-id)
```

### Motivation Garbage Collector

```clarity
;; Register a task for tracking
(contract-call? .motivation-garbage-collector register-task task-id initial-motivation)

;; Log a context switch event
(contract-call? .motivation-garbage-collector log-context-switch task-id distraction-type)

;; Trigger garbage collection
(contract-call? .motivation-garbage-collector collect-garbage task-id)

;; Check if task is abandoned
(contract-call? .motivation-garbage-collector is-abandoned task-id)
```

## Use Cases

1. **Personal Task Management**: Track your procrastination patterns on-chain
2. **Team Deadline Analysis**: Analyze collective timeline drift across projects
3. **Behavioral Research**: Study procrastination patterns with immutable data
4. **Gamification**: Turn task completion into a blockchain-based achievement system

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

MIT License - feel free to use this project for any purpose.

## Disclaimer

This project is created with humor in mind but implements functional smart contracts. Use responsibly and remember: the blockchain never forgets your procrastination history!

---

*"Why do today what you can permanently record on the blockchain as 'deferred to tomorrow'?"*
