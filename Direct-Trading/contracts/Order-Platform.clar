;; Decentralized Marketplace Smart Contract
;; Enables peer-to-peer commerce with escrow protection, automated payments,
;; dispute resolution, product reviews, and transparent fee management.
;; Buyers and sellers transact directly without intermediaries while maintaining security.

;; The deployer address becomes the marketplace administrator
(define-constant contract-administrator tx-sender)

;; Platform operational limits
(define-constant maximum-products-per-seller u100)
(define-constant maximum-orders-per-buyer u500)
(define-constant maximum-fee-basis-points u1000)
(define-constant refund-eligibility-window u100)
(define-constant minimum-product-rating u1)
(define-constant maximum-product-rating u5)
(define-constant fee-calculation-divisor u10000)

;; Error codes for various failure scenarios
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INVALID-PRICE (err u101))
(define-constant ERR-INVALID-QUANTITY (err u102))
(define-constant ERR-PRODUCT-NOT-FOUND (err u103))
(define-constant ERR-ORDER-NOT-FOUND (err u104))
(define-constant ERR-INSUFFICIENT-FUNDS (err u105))
(define-constant ERR-INSUFFICIENT-STOCK (err u106))
(define-constant ERR-ORDER-ALREADY-FULFILLED (err u107))
(define-constant ERR-ORDER-ALREADY-CANCELLED (err u108))
(define-constant ERR-FORBIDDEN-ACTION (err u109))
(define-constant ERR-INVALID-ORDER-STATE (err u110))
(define-constant ERR-PRODUCT-ALREADY-EXISTS (err u111))
(define-constant ERR-INVALID-ADDRESS (err u112))
(define-constant ERR-REFUND-FAILED (err u113))
(define-constant ERR-INVALID-RATING (err u114))
(define-constant ERR-PLATFORM-SUSPENDED (err u115))
(define-constant ERR-INVALID-FEE (err u116))
(define-constant ERR-COLLECTION-OVERFLOW (err u117))
(define-constant ERR-NO-FEES-AVAILABLE (err u118))
(define-constant ERR-INVALID-INPUT (err u119))
(define-constant ERR-PRODUCT-INACTIVE (err u120))
(define-constant ERR-REFUND-EXPIRED (err u121))

;; Global counters and configuration state
(define-data-var current-product-id-counter uint u1)
(define-data-var current-order-id-counter uint u1)
(define-data-var marketplace-commission-rate uint u250)
(define-data-var total-collected-fees uint u0)
(define-data-var is-marketplace-operational bool true)

;; Storage for product listings with complete metadata
(define-map product-catalog
    uint
    {
        product-name: (string-ascii 50),
        product-description: (string-ascii 200),
        unit-price: uint,
        available-quantity: uint,
        seller-address: principal,
        is-active: bool,
        units-sold: uint,
        listing-timestamp: uint
    }
)

;; Storage for order transactions with escrow details
(define-map order-ledger
    uint
    {
        product-identifier: uint,
        buyer-address: principal,
        order-quantity: uint,
        payment-total: uint,
        order-status: (string-ascii 20),
        order-timestamp: uint,
        fulfillment-timestamp: (optional uint),
        delivery-address: (string-ascii 100),
        platform-fee: uint
    }
)

;; Track all orders associated with each buyer
(define-map buyer-order-index principal (list 500 uint))

;; Track all products associated with each seller
(define-map seller-product-index principal (list 100 uint))

;; Storage for customer feedback on products
(define-map product-review-data
    {product-identifier: uint, reviewer-address: principal}
    {
        review-rating: uint,
        review-text: (string-ascii 200),
        review-timestamp: uint
    }
)

;; Retrieve product information by ID
(define-read-only (get-product-details (product-identifier uint))
    (map-get? product-catalog product-identifier)
)

;; Retrieve order information by ID
(define-read-only (get-order-details (order-identifier uint))
    (map-get? order-ledger order-identifier)
)

;; Get complete order history for a buyer
(define-read-only (get-buyer-orders (buyer-address principal))
    (default-to (list) (map-get? buyer-order-index buyer-address))
)

;; Get complete product inventory for a seller
(define-read-only (get-seller-products (seller-address principal))
    (default-to (list) (map-get? seller-product-index seller-address))
)

;; Get current marketplace commission rate
(define-read-only (get-current-commission-rate)
    (var-get marketplace-commission-rate)
)

;; Get accumulated platform fees
(define-read-only (get-accumulated-platform-fees)
    (var-get total-collected-fees)
)

;; Check if marketplace is currently operational
(define-read-only (check-marketplace-status)
    (var-get is-marketplace-operational)
)

;; Retrieve review for specific product and reviewer
(define-read-only (get-review-details (product-identifier uint) (reviewer-address principal))
    (map-get? product-review-data {product-identifier: product-identifier, reviewer-address: reviewer-address})
)

;; Get the next available product ID
(define-read-only (get-available-product-id)
    (var-get current-product-id-counter)
)

;; Get the next available order ID
(define-read-only (get-available-order-id)
    (var-get current-order-id-counter)
)

;; Verify if caller is the contract administrator
(define-private (verify-administrator-access)
    (is-eq tx-sender contract-administrator)
)

;; Verify if caller owns the specified product
(define-private (verify-product-ownership (product-identifier uint))
    (match (get-product-details product-identifier)
        product-data (is-eq tx-sender (get seller-address product-data))
        false
    )
)

;; Verify if caller owns the specified order
(define-private (verify-order-ownership (order-identifier uint))
    (match (get-order-details order-identifier)
        order-data (is-eq tx-sender (get buyer-address order-data))
        false
    )
)

;; Calculate platform fee from transaction amount
(define-private (calculate-platform-commission (transaction-amount uint))
    (/ (* transaction-amount (var-get marketplace-commission-rate)) fee-calculation-divisor)
)

;; Calculate net amount for seller after fee deduction
(define-private (calculate-seller-payment (transaction-amount uint))
    (- transaction-amount (calculate-platform-commission transaction-amount))
)

;; Add order to buyer's order history
(define-private (append-buyer-order (buyer-address principal) (order-identifier uint))
    (let ((existing-orders (get-buyer-orders buyer-address)))
        (map-set buyer-order-index buyer-address
            (unwrap! (as-max-len? (append existing-orders order-identifier) u500)
                     ERR-COLLECTION-OVERFLOW)
        )
        (ok true)
    )
)

;; Add product to seller's inventory list
(define-private (append-seller-product (seller-address principal) (product-identifier uint))
    (let ((existing-products (get-seller-products seller-address)))
        (map-set seller-product-index seller-address
            (unwrap! (as-max-len? (append existing-products product-identifier) u100)
                     ERR-COLLECTION-OVERFLOW)
        )
        (ok true)
    )
)

;; Validate product name is not empty
(define-private (validate-product-name (product-name (string-ascii 50)))
    (> (len product-name) u0)
)

;; Validate product description is not empty
(define-private (validate-product-description (description (string-ascii 200)))
    (> (len description) u0)
)

;; Validate shipping address is not empty
(define-private (validate-delivery-address (address (string-ascii 100)))
    (> (len address) u0)
)

;; Validate review comment is not empty
(define-private (validate-review-content (review-text (string-ascii 200)))
    (> (len review-text) u0)
)

;; Check if product ID exists in catalog
(define-private (check-product-exists (product-identifier uint))
    (and (>= product-identifier u1) (< product-identifier (var-get current-product-id-counter)))
)

;; Validate rating falls within acceptable range
(define-private (validate-rating-value (rating-value uint))
    (and (>= rating-value minimum-product-rating) (<= rating-value maximum-product-rating))
)

;; Ensure marketplace operations are not paused
(define-private (enforce-marketplace-operational)
    (begin
        (asserts! (var-get is-marketplace-operational) ERR-PLATFORM-SUSPENDED)
        (ok true)
    )
)

;; List a new product in the marketplace
(define-public (list-new-product
    (product-name (string-ascii 50))
    (product-description (string-ascii 200))
    (unit-price uint)
    (initial-quantity uint))
    (let
        (
            (new-product-id (var-get current-product-id-counter))
        )
        (try! (enforce-marketplace-operational))
        (asserts! (> unit-price u0) ERR-INVALID-PRICE)
        (asserts! (> initial-quantity u0) ERR-INVALID-QUANTITY)
        (asserts! (validate-product-name product-name) ERR-INVALID-INPUT)
        (asserts! (validate-product-description product-description) ERR-INVALID-INPUT)

        (map-set product-catalog new-product-id {
            product-name: product-name,
            product-description: product-description,
            unit-price: unit-price,
            available-quantity: initial-quantity,
            seller-address: tx-sender,
            is-active: true,
            units-sold: u0,
            listing-timestamp: block-height
        })

        (try! (append-seller-product tx-sender new-product-id))
        (var-set current-product-id-counter (+ new-product-id u1))
        (ok new-product-id)
    )
)

;; Update available inventory for a product
(define-public (modify-product-stock (product-identifier uint) (updated-quantity uint))
    (let
        (
            (product-data (unwrap! (get-product-details product-identifier) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (verify-product-ownership product-identifier) ERR-FORBIDDEN-ACTION)
        (try! (enforce-marketplace-operational))

        (map-set product-catalog product-identifier
            (merge product-data {available-quantity: updated-quantity})
        )
        (ok true)
    )
)

;; Update price for an existing product
(define-public (modify-product-price (product-identifier uint) (updated-price uint))
    (let
        (
            (product-data (unwrap! (get-product-details product-identifier) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (verify-product-ownership product-identifier) ERR-FORBIDDEN-ACTION)
        (asserts! (> updated-price u0) ERR-INVALID-PRICE)
        (try! (enforce-marketplace-operational))

        (map-set product-catalog product-identifier
            (merge product-data {unit-price: updated-price})
        )
        (ok true)
    )
)

;; Remove product from active marketplace listings
(define-public (disable-product-listing (product-identifier uint))
    (let
        (
            (product-data (unwrap! (get-product-details product-identifier) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (verify-product-ownership product-identifier) ERR-FORBIDDEN-ACTION)

        (map-set product-catalog product-identifier
            (merge product-data {is-active: false})
        )
        (ok true)
    )
)

;; Restore product to active marketplace listings
(define-public (enable-product-listing (product-identifier uint))
    (let
        (
            (product-data (unwrap! (get-product-details product-identifier) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (verify-product-ownership product-identifier) ERR-FORBIDDEN-ACTION)

        (map-set product-catalog product-identifier
            (merge product-data {is-active: true})
        )
        (ok true)
    )
)

;; Create a purchase order with escrow payment
(define-public (create-purchase-order
    (product-identifier uint)
    (purchase-quantity uint)
    (delivery-address (string-ascii 100)))
    (let
        (
            (product-data (unwrap! (get-product-details product-identifier) ERR-PRODUCT-NOT-FOUND))
            (order-total (* (get unit-price product-data) purchase-quantity))
            (commission-amount (calculate-platform-commission order-total))
            (seller-payout (calculate-seller-payment order-total))
            (new-order-id (var-get current-order-id-counter))
        )
        (try! (enforce-marketplace-operational))
        (asserts! (get is-active product-data) ERR-PRODUCT-INACTIVE)
        (asserts! (> purchase-quantity u0) ERR-INVALID-QUANTITY)
        (asserts! (<= purchase-quantity (get available-quantity product-data)) ERR-INSUFFICIENT-STOCK)
        (asserts! (>= (stx-get-balance tx-sender) order-total) ERR-INSUFFICIENT-FUNDS)
        (asserts! (check-product-exists product-identifier) ERR-INVALID-INPUT)
        (asserts! (validate-delivery-address delivery-address) ERR-INVALID-INPUT)

        (try! (stx-transfer? order-total tx-sender (as-contract tx-sender)))

        (map-set order-ledger new-order-id {
            product-identifier: product-identifier,
            buyer-address: tx-sender,
            order-quantity: purchase-quantity,
            payment-total: order-total,
            order-status: "pending",
            order-timestamp: block-height,
            fulfillment-timestamp: none,
            delivery-address: delivery-address,
            platform-fee: commission-amount
        })

        (map-set product-catalog product-identifier
            (merge product-data {
                available-quantity: (- (get available-quantity product-data) purchase-quantity),
                units-sold: (+ (get units-sold product-data) purchase-quantity)
            })
        )

        (try! (append-buyer-order tx-sender new-order-id))
        (var-set current-order-id-counter (+ new-order-id u1))
        (var-set total-collected-fees (+ (var-get total-collected-fees) commission-amount))
        (ok new-order-id)
    )
)

;; Complete order and release payment to seller
(define-public (complete-order-fulfillment (order-identifier uint))
    (let
        (
            (order-data (unwrap! (get-order-details order-identifier) ERR-ORDER-NOT-FOUND))
            (product-data (unwrap! (get-product-details (get product-identifier order-data)) ERR-PRODUCT-NOT-FOUND))
            (seller-payment (calculate-seller-payment (get payment-total order-data)))
        )
        (asserts! (is-eq tx-sender (get seller-address product-data)) ERR-FORBIDDEN-ACTION)
        (asserts! (is-eq (get order-status order-data) "pending") ERR-INVALID-ORDER-STATE)

        (try! (as-contract (stx-transfer? seller-payment tx-sender (get seller-address product-data))))

        (map-set order-ledger order-identifier
            (merge order-data {
                order-status: "fulfilled",
                fulfillment-timestamp: (some block-height)
            })
        )
        (ok true)
    )
)

;; Cancel pending order and refund buyer
(define-public (cancel-pending-order (order-identifier uint))
    (let
        (
            (order-data (unwrap! (get-order-details order-identifier) ERR-ORDER-NOT-FOUND))
            (product-data (unwrap! (get-product-details (get product-identifier order-data)) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (verify-order-ownership order-identifier) ERR-FORBIDDEN-ACTION)
        (asserts! (is-eq (get order-status order-data) "pending") ERR-INVALID-ORDER-STATE)

        (try! (as-contract (stx-transfer? (get payment-total order-data) tx-sender (get buyer-address order-data))))

        (map-set product-catalog (get product-identifier order-data)
            (merge product-data {
                available-quantity: (+ (get available-quantity product-data) (get order-quantity order-data)),
                units-sold: (- (get units-sold product-data) (get order-quantity order-data))
            })
        )

        (map-set order-ledger order-identifier
            (merge order-data {order-status: "cancelled"})
        )

        (var-set total-collected-fees (- (var-get total-collected-fees) (get platform-fee order-data)))
        (ok true)
    )
)

;; Request refund for fulfilled order within time window
(define-public (request-order-refund (order-identifier uint))
    (let
        (
            (order-data (unwrap! (get-order-details order-identifier) ERR-ORDER-NOT-FOUND))
            (product-data (unwrap! (get-product-details (get product-identifier order-data)) ERR-PRODUCT-NOT-FOUND))
            (fulfillment-block (unwrap! (get fulfillment-timestamp order-data) ERR-INVALID-ORDER-STATE))
        )
        (asserts! (verify-order-ownership order-identifier) ERR-FORBIDDEN-ACTION)
        (asserts! (is-eq (get order-status order-data) "fulfilled") ERR-INVALID-ORDER-STATE)
        (asserts! (< (- block-height fulfillment-block) refund-eligibility-window) ERR-REFUND-EXPIRED)

        (try! (as-contract (stx-transfer? (get payment-total order-data) tx-sender (get buyer-address order-data))))

        (map-set order-ledger order-identifier
            (merge order-data {order-status: "refunded"})
        )
        (ok true)
    )
)

;; Submit customer review for a product
(define-public (submit-product-review
    (product-identifier uint)
    (rating-value uint)
    (review-text (string-ascii 200)))
    (let
        (
            (product-data (unwrap! (get-product-details product-identifier) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (validate-rating-value rating-value) ERR-INVALID-RATING)
        (asserts! (check-product-exists product-identifier) ERR-INVALID-INPUT)
        (asserts! (validate-review-content review-text) ERR-INVALID-INPUT)

        (map-set product-review-data
            {product-identifier: product-identifier, reviewer-address: tx-sender}
            {
                review-rating: rating-value,
                review-text: review-text,
                review-timestamp: block-height
            }
        )
        (ok true)
    )
)

;; Update marketplace commission rate
(define-public (adjust-commission-rate (new-rate uint))
    (begin
        (asserts! (verify-administrator-access) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (<= new-rate maximum-fee-basis-points) ERR-INVALID-FEE)
        (var-set marketplace-commission-rate new-rate)
        (ok true)
    )
)

;; Suspend all marketplace operations
(define-public (suspend-marketplace-operations)
    (begin
        (asserts! (verify-administrator-access) ERR-UNAUTHORIZED-ACCESS)
        (var-set is-marketplace-operational false)
        (ok true)
    )
)

;; Resume marketplace operations
(define-public (resume-marketplace-operations)
    (begin
        (asserts! (verify-administrator-access) ERR-UNAUTHORIZED-ACCESS)
        (var-set is-marketplace-operational true)
        (ok true)
    )
)

;; Withdraw accumulated platform fees to administrator
(define-public (withdraw-platform-fees)
    (let
        (
            (available-fees (var-get total-collected-fees))
        )
        (asserts! (verify-administrator-access) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (> available-fees u0) ERR-NO-FEES-AVAILABLE)

        (try! (as-contract (stx-transfer? available-fees tx-sender contract-administrator)))
        (var-set total-collected-fees u0)
        (ok available-fees)
    )
)

;; Administrator emergency order cancellation
(define-public (administrator-cancel-order (order-identifier uint))
    (let
        (
            (order-data (unwrap! (get-order-details order-identifier) ERR-ORDER-NOT-FOUND))
            (product-data (unwrap! (get-product-details (get product-identifier order-data)) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (verify-administrator-access) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-eq (get order-status order-data) "pending") ERR-INVALID-ORDER-STATE)

        (try! (as-contract (stx-transfer? (get payment-total order-data) tx-sender (get buyer-address order-data))))

        (map-set product-catalog (get product-identifier order-data)
            (merge product-data {
                available-quantity: (+ (get available-quantity product-data) (get order-quantity order-data)),
                units-sold: (- (get units-sold product-data) (get order-quantity order-data))
            })
        )

        (map-set order-ledger order-identifier
            (merge order-data {order-status: "cancelled"})
        )

        (var-set total-collected-fees (- (var-get total-collected-fees) (get platform-fee order-data)))
        (ok true)
    )
)