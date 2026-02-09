
A blockchain-based platform that connects farmers with drone operators for agricultural services including crop spraying and aerial imaging. The system provides transparent pricing, secure bookings, and tamper-proof service records.

## Overview

This smart contract enables farmers to discover available drone services, make bookings with token deposits, and track service completion. Drone operators can register their services, manage availability, and receive payments upon successful service delivery.

## Core Features

### Service Registration
- Drone operators register their services with pricing and capabilities
- Service types include spraying, multispectral imaging, thermal scanning, and surveillance
- Operators set hourly rates and define coverage capacity

### Booking Management
- Farmers browse available services and create booking requests
- Token deposits are held in escrow until service completion
- Booking status tracking from pending through completed or cancelled

### Payment Processing
- Automatic payment release upon service confirmation
- Refund mechanisms for cancelled or disputed bookings
- Operator earnings tracking and withdrawal system

### Service Validation
- Farmers confirm service completion to release payments
- Dispute resolution for quality issues
- Service history and rating system

## Smart Contract Architecture

The contract maintains several key data structures:

- **Service Registry**: Operator profiles with service offerings
- **Booking Ledger**: Active and historical booking records
- **Escrow Accounts**: Secured payment deposits
- **Service Statistics**: Performance metrics and history

## Usage Scenarios

### For Drone Operators
1. Register drone service with specifications
2. Set pricing and availability parameters
3. Accept booking requests from farmers
4. Mark services as completed
5. Withdraw earnings after confirmation

### For Farmers
1. Search available drone services by type
2. Create booking request with deposit
3. Track service execution status
4. Confirm completion to release payment
5. Raise disputes if service quality is inadequate

## Technical Details

- Built with Clarity smart contract language
- Designed for Stacks blockchain deployment
- Uses SIP-010 fungible token standard for payments
- Implements role-based access control

## Security Features

- Deposit escrow prevents payment fraud
- Time-locked bookings prevent indefinite holds
- Owner-only administrative functions
- Service validation before payment release

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity language
- Stacks wallet for testing

### Installation
```bash
clarinet check
clarinet test
```

### Deployment
Deploy to Stacks blockchain using Clarinet or Hiro platform deployment tools.

## Contract Functions

### Administrative
- `register-operator`: Register as drone service provider
- `update-service-availability`: Toggle service active status
- `update-pricing`: Modify service rates

### Booking Operations
- `create-booking`: Request drone service with deposit
- `cancel-booking`: Cancel pending booking and refund
- `complete-service`: Operator marks service as done
- `confirm-service`: Farmer validates completion

### Financial
- `withdraw-earnings`: Operator withdraws accumulated payments
- `process-refund`: Handle disputed booking refunds

### Queries
- `get-service-details`: Retrieve operator service information
- `get-booking-info`: Fetch booking status and details
- `get-operator-stats`: View operator performance metrics
- `calculate-booking-cost`: Estimate service pricing

## License

MIT License - Open source for agricultural technology advancement
