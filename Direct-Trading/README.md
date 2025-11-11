# Decentralized Marketplace Smart Contract

## Overview

This smart contract implements a fully decentralized peer-to-peer marketplace on the Stacks blockchain. It enables direct transactions between buyers and sellers with built-in escrow protection, automated payment distribution, dispute resolution mechanisms, product reviews, and transparent fee management.

## Features

- **Product Listing Management**: Sellers can create, update, and manage product listings
- **Escrow-Protected Transactions**: Automatic fund holding and release upon order fulfillment
- **Order Management**: Complete order lifecycle from creation to fulfillment or cancellation
- **Review System**: Buyers can rate and review products
- **Commission System**: Configurable platform fees with automated collection
- **Administrative Controls**: Emergency functions and marketplace suspension capabilities
- **Refund Mechanism**: Time-limited refund requests for fulfilled orders

## Constants

### Platform Limits
- `maximum-products-per-seller`: 100 products per seller
- `maximum-orders-per-buyer`: 500 orders per buyer
- `maximum-fee-basis-points`: 1000 (10% maximum commission)
- `refund-eligibility-window`: 100 blocks
- `minimum-product-rating`: 1
- `maximum-product-rating`: 5

### Initial Configuration
- Default commission rate: 250 basis points (2.5%)
- Contract administrator: Deployer address
- Marketplace status: Operational

## Data Structures

### Product Catalog
Each product contains:
- Product name (up to 50 characters)
- Description (up to 200 characters)
- Unit price
- Available quantity
- Seller address
- Active status
- Units sold
- Listing timestamp

### Order Ledger
Each order contains:
- Product identifier
- Buyer address
- Order quantity
- Payment total
- Order status (pending, fulfilled, cancelled, refunded)
- Order timestamp
- Fulfillment timestamp (optional)
- Delivery address
- Platform fee

### Review Data
Each review contains:
- Review rating (1-5)
- Review text (up to 200 characters)
- Review timestamp

## Public Functions

### Seller Functions

#### list-new-product
```clarity
(list-new-product (product-name (string-ascii 50)) 
                  (product-description (string-ascii 200))
                  (unit-price uint)
                  (initial-quantity uint))
```
Creates a new product listing in the marketplace.

**Requirements**:
- Price must be greater than zero
- Quantity must be greater than zero
- Valid product name and description
- Marketplace must be operational

**Returns**: Product ID

#### modify-product-stock
```clarity
(modify-product-stock (product-identifier uint) (updated-quantity uint))
```
Updates the available inventory for a product.

**Requirements**:
- Caller must be the product owner
- Marketplace must be operational

#### modify-product-price
```clarity
(modify-product-price (product-identifier uint) (updated-price uint))
```
Updates the price for an existing product.

**Requirements**:
- Caller must be the product owner
- New price must be greater than zero
- Marketplace must be operational

#### disable-product-listing
```clarity
(disable-product-listing (product-identifier uint))
```
Removes a product from active marketplace listings.

**Requirements**:
- Caller must be the product owner

#### enable-product-listing
```clarity
(enable-product-listing (product-identifier uint))
```
Restores a product to active marketplace listings.

**Requirements**:
- Caller must be the product owner

#### complete-order-fulfillment
```clarity
(complete-order-fulfillment (order-identifier uint))
```
Marks an order as fulfilled and releases payment to the seller.

**Requirements**:
- Caller must be the product seller
- Order must be in pending status

### Buyer Functions

#### create-purchase-order
```clarity
(create-purchase-order (product-identifier uint)
                       (purchase-quantity uint)
                       (delivery-address (string-ascii 100)))
```
Creates a new purchase order with escrow payment.

**Requirements**:
- Product must be active
- Sufficient stock available
- Sufficient buyer balance
- Valid delivery address
- Marketplace must be operational

**Returns**: Order ID

#### cancel-pending-order
```clarity
(cancel-pending-order (order-identifier uint))
```
Cancels a pending order and refunds the buyer.

**Requirements**:
- Caller must be the order owner
- Order must be in pending status

#### request-order-refund
```clarity
(request-order-refund (order-identifier uint))
```
Requests a refund for a fulfilled order within the eligibility window.

**Requirements**:
- Caller must be the order owner
- Order must be in fulfilled status
- Within refund eligibility window (100 blocks)

#### submit-product-review
```clarity
(submit-product-review (product-identifier uint)
                       (rating-value uint)
                       (review-text (string-ascii 200)))
```
Submits a review for a product.

**Requirements**:
- Rating must be between 1 and 5
- Valid review text
- Product must exist

### Administrative Functions

#### adjust-commission-rate
```clarity
(adjust-commission-rate (new-rate uint))
```
Updates the marketplace commission rate.

**Requirements**:
- Caller must be administrator
- Rate must not exceed maximum (1000 basis points)

#### suspend-marketplace-operations
```clarity
(suspend-marketplace-operations)
```
Suspends all marketplace operations.

**Requirements**:
- Caller must be administrator

#### resume-marketplace-operations
```clarity
(resume-marketplace-operations)
```
Resumes marketplace operations.

**Requirements**:
- Caller must be administrator

#### withdraw-platform-fees
```clarity
(withdraw-platform-fees)
```
Withdraws accumulated platform fees to the administrator.

**Requirements**:
- Caller must be administrator
- Fees must be available

**Returns**: Amount withdrawn

#### administrator-cancel-order
```clarity
(administrator-cancel-order (order-identifier uint))
```
Emergency order cancellation by administrator.

**Requirements**:
- Caller must be administrator
- Order must be in pending status

## Read-Only Functions

- `get-product-details`: Retrieve product information
- `get-order-details`: Retrieve order information
- `get-buyer-orders`: Get all orders for a buyer
- `get-seller-products`: Get all products for a seller
- `get-current-commission-rate`: Get current commission rate
- `get-accumulated-platform-fees`: Get total collected fees
- `check-marketplace-status`: Check if marketplace is operational
- `get-review-details`: Retrieve a specific review
- `get-available-product-id`: Get next product ID
- `get-available-order-id`: Get next order ID

## Error Codes

- `ERR-UNAUTHORIZED-ACCESS (u100)`: Unauthorized access attempt
- `ERR-INVALID-PRICE (u101)`: Invalid price value
- `ERR-INVALID-QUANTITY (u102)`: Invalid quantity value
- `ERR-PRODUCT-NOT-FOUND (u103)`: Product does not exist
- `ERR-ORDER-NOT-FOUND (u104)`: Order does not exist
- `ERR-INSUFFICIENT-FUNDS (u105)`: Insufficient buyer balance
- `ERR-INSUFFICIENT-STOCK (u106)`: Not enough product inventory
- `ERR-ORDER-ALREADY-FULFILLED (u107)`: Order already fulfilled
- `ERR-ORDER-ALREADY-CANCELLED (u108)`: Order already cancelled
- `ERR-FORBIDDEN-ACTION (u109)`: Action not permitted
- `ERR-INVALID-ORDER-STATE (u110)`: Invalid order status for operation
- `ERR-PRODUCT-ALREADY-EXISTS (u111)`: Product already exists
- `ERR-INVALID-ADDRESS (u112)`: Invalid address provided
- `ERR-REFUND-FAILED (u113)`: Refund operation failed
- `ERR-INVALID-RATING (u114)`: Rating outside valid range
- `ERR-PLATFORM-SUSPENDED (u115)`: Marketplace is suspended
- `ERR-INVALID-FEE (u116)`: Invalid fee configuration
- `ERR-COLLECTION-OVERFLOW (u117)`: Collection size limit exceeded
- `ERR-NO-FEES-AVAILABLE (u118)`: No fees available to withdraw
- `ERR-INVALID-INPUT (u119)`: Invalid input parameter
- `ERR-PRODUCT-INACTIVE (u120)`: Product is not active
- `ERR-REFUND-EXPIRED (u121)`: Refund window has expired

## Security Features

- **Escrow Protection**: Funds are held in contract until order fulfillment
- **Ownership Verification**: Functions verify caller permissions
- **Input Validation**: All inputs are validated before processing
- **Emergency Controls**: Administrator can suspend operations and cancel orders
- **Refund Time Window**: Limited refund window prevents abuse
- **Commission Limits**: Maximum commission rate prevents excessive fees

## Usage Example

### Selling a Product
1. Call `list-new-product` with product details
2. Receive product ID
3. Monitor orders through `get-seller-products`
4. Fulfill orders using `complete-order-fulfillment`

### Buying a Product
1. Browse products using `get-product-details`
2. Call `create-purchase-order` with desired product
3. Wait for seller fulfillment
4. Optionally submit review using `submit-product-review`
5. Request refund if needed using `request-order-refund`

## Fee Structure

The platform uses a basis point system where:
- 100 basis points = 1%
- Default rate: 250 basis points (2.5%)
- Fees are deducted from seller payments
- Fees accumulate in the contract for administrator withdrawal