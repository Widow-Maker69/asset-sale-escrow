# Asset Sale Escrow Smart Contract

A secure, decentralized escrow service for high-value asset sales built on the Stacks blockchain using Clarity smart contracts. This contract facilitates trustless exchanges between buyers and sellers with arbiter dispute resolution.

## Overview

This escrow contract is designed for transactions involving high-value assets such as commercial vehicles, real estate, or equipment. It ensures that:

- **Buyers** are protected by holding funds until they confirm receipt of the asset
- **Sellers** are guaranteed payment once the buyer confirms satisfaction
- **Arbiters** can resolve disputes fairly when parties disagree

## Features

- ✅ **Trustless Transactions**: No need to trust the counterparty
- 🔒 **Secure Fund Holding**: Funds locked in smart contract until conditions are met
- ⚖️ **Dispute Resolution**: Neutral arbiter can resolve conflicts
- 📝 **Asset Tracking**: Unique identifiers (VIN, serial numbers) for each transaction
- 🔍 **Transparent History**: All actions logged on-chain
- ❌ **Cancellation Support**: Cancel agreements before funding

## Contract States

The escrow agreement progresses through the following states:

| State | Value | Description |
|-------|-------|-------------|
| `STATE-INITIATED` | 0 | Escrow created, awaiting buyer deposit |
| `STATE-FUNDED` | 1 | Buyer has deposited funds |
| `STATE-GOODS-CONFIRMED` | 2 | Buyer confirmed receipt of asset |
| `STATE-RELEASED` | 3 | Funds released (to seller or buyer) |
| `STATE-CANCELED` | 4 | Agreement canceled before funding |
| `STATE-DISPUTED` | 5 | Dispute raised, awaiting arbiter resolution |

## Workflow

```
┌─────────────┐
│  INITIATED  │ ──────> Seller creates escrow
└──────┬──────┘
       │
       │ deposit-funds()
       ▼
┌─────────────┐
│   FUNDED    │ ──────> Buyer deposits sale price
└──────┬──────┘
       │
       │ confirm-receipt()
       ▼
┌─────────────┐
│   GOODS     │ ──────> Buyer confirms asset received
│ CONFIRMED   │
└──────┬──────┘
       │
       │ release-funds()
       ▼
┌─────────────┐
│  RELEASED   │ ──────> Seller receives payment
└─────────────┘

Alternative paths:
- cancel-escrow() from INITIATED → CANCELED
- raise-dispute() from FUNDED → DISPUTED
- resolve-dispute() from DISPUTED → RELEASED
```

## Public Functions

### `initiate-escrow`
Creates a new escrow agreement.

**Parameters:**
- `buyer` (principal): The buyer's wallet address
- `arbiter` (principal): Neutral third party for dispute resolution
- `sale-price` (uint): Agreed sale price in microSTX (uSTX)
- `asset-identifier` (string-ascii 128): Unique asset ID (e.g., VIN)

**Returns:** `(response uint uint)` - Escrow ID on success

**Requirements:**
- Sale price must be greater than 0
- Seller cannot be the buyer
- Seller and buyer cannot be the arbiter

**Example:**
```clarity
(contract-call? .asset-sale-escrow initiate-escrow 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG
  u10000000
  "VIN123456789ABCDEF")
```

---

### `deposit-funds`
Buyer deposits the sale price into escrow.

**Parameters:**
- `escrow-id` (uint): The ID of the escrow agreement

**Returns:** `(response bool uint)`

**Requirements:**
- Must be called by the buyer
- Escrow must be in INITIATED state
- Buyer must have sufficient balance

---

### `confirm-receipt`
Buyer confirms they received the asset in acceptable condition.

**Parameters:**
- `escrow-id` (uint): The ID of the escrow agreement

**Returns:** `(response bool uint)`

**Requirements:**
- Must be called by the buyer
- Escrow must be in FUNDED state

---

### `release-funds`
Releases funds to the seller after buyer confirmation.

**Parameters:**
- `escrow-id` (uint): The ID of the escrow agreement

**Returns:** `(response bool uint)`

**Requirements:**
- Must be called by buyer or seller
- Escrow must be in GOODS-CONFIRMED state

---

### `cancel-escrow`
Cancels an unfunded escrow agreement.

**Parameters:**
- `escrow-id` (uint): The ID of the escrow agreement

**Returns:** `(response bool uint)`

**Requirements:**
- Must be called by buyer or seller
- Escrow must be in INITIATED state (not yet funded)

---

### `raise-dispute`
Raises a dispute when there's disagreement about the transaction.

**Parameters:**
- `escrow-id` (uint): The ID of the escrow agreement

**Returns:** `(response bool uint)`

**Requirements:**
- Must be called by buyer or seller
- Escrow must be in FUNDED state

---

### `resolve-dispute`
Arbiter resolves a dispute by releasing funds to either party.

**Parameters:**
- `escrow-id` (uint): The ID of the escrow agreement
- `release-to-seller` (bool): `true` to release to seller, `false` to refund buyer

**Returns:** `(response bool uint)`

**Requirements:**
- Must be called by the designated arbiter
- Escrow must be in DISPUTED state

---

## Read-Only Functions

### `get-escrow-details`
Retrieves all details of an escrow agreement.

**Parameters:**
- `escrow-id` (uint): The ID of the escrow agreement

**Returns:** Optional tuple with escrow details

**Example:**
```clarity
(contract-call? .asset-sale-escrow get-escrow-details u1)
```

---

### `get-escrow-count`
Returns the total number of escrows created.

**Returns:** `uint` - Total escrow count

---

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 500 | `ERR-UNAUTHORIZED` | Caller not authorized for this action |
| 501 | `ERR-ESCROW-NOT-FOUND` | Escrow ID does not exist |
| 502 | `ERR-INVALID-STATE` | Action not allowed in current state |
| 503 | `ERR-FUNDS-ALREADY-DEPOSITED` | Funds already deposited |
| 504 | `ERR-INCORRECT-DEPOSIT-AMOUNT` | Deposit amount incorrect |
| 505 | `ERR-FUNDS-NOT-DEPOSITED` | Funds not yet deposited |
| 506 | `ERR-ESCROW-NOT-IN-DISPUTE` | Escrow is not in dispute state |
| 507 | `ERR-INVALID-SALE-PRICE` | Sale price must be greater than 0 |
| 508 | `ERR-CANNOT-CANCEL` | Cannot cancel funded escrow |
| 509 | `ERR-BUYER-IS-SELLER` | Buyer and seller cannot be same |
| 510 | `ERR-INSUFFICIENT-BALANCE` | Insufficient balance for deposit |
| 511 | `ERR-INVALID-ARBITER` | Arbiter cannot be buyer or seller |

---

## Development Setup

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v0.31.1 or higher
- [Stacks CLI](https://docs.stacks.co/build-apps/references/stacks-cli)

### Installation

1. Clone the repository:
```bash
git clone <repository-url>
cd asset-sale-escrow
```

2. Verify the contract:
```bash
clarinet check
```

3. Run tests:
```bash
clarinet test
```

### Testing

Run the contract checks:
```bash
clarinet check
```

Run unit tests:
```bash
clarinet test
```

Start a local development environment:
```bash
clarinet integrate
```

---

## Usage Example

### Complete Transaction Flow

```clarity
;; 1. Seller initiates escrow for a vehicle sale
(contract-call? .asset-sale-escrow initiate-escrow 
  'ST1BUYER...
  'ST1ARBITER...
  u50000000  ;; 50 STX in microSTX
  "VIN1HGBH41JXMN109186")
;; Returns: (ok u1)

;; 2. Buyer deposits funds
(contract-call? .asset-sale-escrow deposit-funds u1)
;; Returns: (ok true)

;; 3. Seller transfers vehicle ownership to buyer
;; (off-chain action)

;; 4. Buyer confirms receipt
(contract-call? .asset-sale-escrow confirm-receipt u1)
;; Returns: (ok true)

;; 5. Release funds to seller
(contract-call? .asset-sale-escrow release-funds u1)
;; Returns: (ok true)
```

### Dispute Resolution Example

```clarity
;; After deposit, buyer raises dispute
(contract-call? .asset-sale-escrow raise-dispute u1)

;; Arbiter investigates and resolves
;; Release to seller if asset was delivered properly
(contract-call? .asset-sale-escrow resolve-dispute u1 true)

;; Or refund buyer if asset was not as described
(contract-call? .asset-sale-escrow resolve-dispute u1 false)
```

---

## Security Considerations

- **Arbiter Selection**: Choose a trusted, neutral third party as arbiter
- **Asset Verification**: Conduct thorough due diligence before confirming receipt
- **Price Agreement**: Ensure both parties agree on sale price before initiating escrow
- **Smart Contract Auditing**: This contract should be professionally audited before production use
- **Immutability**: Once deployed, contract logic cannot be changed

---

## Best Practices

1. **Document Everything**: Keep off-chain records of asset condition, agreements, and communications
2. **Verify Asset**: Inspect the asset thoroughly before calling `confirm-receipt`
3. **Clear Terms**: Establish clear terms with the arbiter before initiating escrow
4. **Test Transactions**: Use testnet for practice before mainnet deployment
5. **Timeout Considerations**: Consider implementing timeout mechanisms for stuck transactions

---

## Limitations

- No automatic timeout mechanism (consider implementing in future versions)
- Single arbiter per escrow (no multi-sig arbitration)
- No partial payment support
- Asset identifier is stored but not verified on-chain
- No built-in reputation system for participants

---

## Future Enhancements

- [ ] Implement timeout/expiry mechanism
- [ ] Add multi-signature arbiter support
- [ ] Support partial payments and milestones
- [ ] Integration with asset verification oracles
- [ ] Reputation tracking for buyers, sellers, and arbiters
- [ ] Support for multiple currencies (fungible tokens)
- [ ] Escrow fee mechanism for arbiters

---

## License

[Specify your license here - e.g., MIT, Apache 2.0]

---

## Contributing

Contributions are welcome! Please:

1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

---

## Support

For issues, questions, or contributions:
- Open an issue on GitHub
- Contact: [your-email@example.com]

---

## Disclaimer

This smart contract is provided as-is. Users should conduct their own security audits and due diligence before using this contract with real funds. The authors are not responsible for any losses incurred through the use of this contract.