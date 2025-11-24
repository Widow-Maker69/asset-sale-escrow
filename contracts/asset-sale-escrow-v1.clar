;; asset-sale-escrow.clar
;;
;; This contract provides a secure, decentralized escrow service for high-value asset sales,
;; such as commercial vehicles. It holds the buyer's funds until the seller has proven
;; transfer of ownership and the buyer has confirmed receipt, ensuring a trustless exchange.

;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Constants and Errors ;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u500))
(define-constant ERR-ESCROW-NOT-FOUND (err u501))
(define-constant ERR-INVALID-STATE (err u502))
(define-constant ERR-FUNDS-ALREADY-DEPOSITED (err u503))
(define-constant ERR-INCORRECT-DEPOSIT-AMOUNT (err u504))
(define-constant ERR-FUNDS-NOT-DEPOSITED (err u505))
(define-constant ERR-ESCROW-NOT-IN-DISPUTE (err u506))
(define-constant ERR-INVALID-SALE-PRICE (err u507))
(define-constant ERR-CANNOT-CANCEL (err u508))
(define-constant ERR-BUYER-IS-SELLER (err u509))
(define-constant ERR-INSUFFICIENT-BALANCE (err u510))
(define-constant ERR-INVALID-ARBITER (err u511))

;;;;;;;;;;;;;;;;;;
;; Data Structures ;;
;;;;;;;;;;;;;;;;;;

;; Represents the state of the escrow agreement
(define-constant STATE-INITIATED u0)
(define-constant STATE-FUNDED u1)
(define-constant STATE-GOODS-CONFIRMED u2)
(define-constant STATE-RELEASED u3)
(define-constant STATE-CANCELED u4)
(define-constant STATE-DISPUTED u5)

;; Map for storing escrow agreement details
(define-map escrows uint {
  seller: principal,
  buyer: principal,
  arbiter: principal,
  sale-price: uint,
  asset-identifier: (string-ascii 128), ;; e.g., VIN or serial number
  state: uint,
  creation-block: uint
})

;;;;;;;;;;;;;;;;;;
;; State Variables ;;
;;;;;;;;;;;;;;;;;;

(define-data-var last-escrow-id uint u0)

;;;;;;;;;;;;;;;;;;;;
;; Public Functions ;;
;;;;;;;;;;;;;;;;;;;;

;; @desc Initiates a new escrow agreement
;; @param buyer: The principal of the buyer
;; @param arbiter: A neutral third party to resolve disputes
;; @param sale-price: The agreed sale price in uSTX
;; @param asset-identifier: A unique identifier for the asset being sold
;; @returns (response uint uint)
(define-public (initiate-escrow (buyer principal) (arbiter principal) (sale-price uint) (asset-identifier (string-ascii 128)))
  (let ((new-id (+ (var-get last-escrow-id) u1)))
    (asserts! (> sale-price u0) ERR-INVALID-SALE-PRICE)
    (asserts! (not (is-eq tx-sender buyer)) ERR-BUYER-IS-SELLER)
    (asserts! (not (is-eq tx-sender arbiter)) ERR-INVALID-ARBITER)
    (asserts! (not (is-eq buyer arbiter)) ERR-INVALID-ARBITER)

    (map-set escrows new-id {
      seller: tx-sender,
      buyer: buyer,
      arbiter: arbiter,
      sale-price: sale-price,
      asset-identifier: asset-identifier,
      state: STATE-INITIATED,
      creation-block: block-height
    })
    (var-set last-escrow-id new-id)
    (print { action: "initiate-escrow", id: new-id, seller: tx-sender, buyer: buyer })
    (ok new-id)
  )
)

;; @desc The buyer deposits the sale price into the escrow contract
;; @param escrow-id: The ID of the escrow agreement
;; @returns (response bool uint)
(define-public (deposit-funds (escrow-id uint))
  (let ((escrow (unwrap! (map-get? escrows escrow-id) ERR-ESCROW-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get buyer escrow)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get state escrow) STATE-INITIATED) ERR-INVALID-STATE)
    (asserts! (>= (stx-get-balance tx-sender) (get sale-price escrow)) ERR-INSUFFICIENT-BALANCE)

    (try! (stx-transfer? (get sale-price escrow) tx-sender (as-contract tx-sender)))

    (map-set escrows escrow-id (merge escrow { state: STATE-FUNDED }))
    (print { action: "deposit-funds", escrow-id: escrow-id, amount: (get sale-price escrow) })
    (ok true)
  )
)

;; @desc The buyer confirms they have received and accepted the asset
;; @param escrow-id: The ID of the escrow agreement
;; @returns (response bool uint)
(define-public (confirm-receipt (escrow-id uint))
  (let ((escrow (unwrap! (map-get? escrows escrow-id) ERR-ESCROW-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get buyer escrow)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get state escrow) STATE-FUNDED) ERR-INVALID-STATE)

    (map-set escrows escrow-id (merge escrow { state: STATE-GOODS-CONFIRMED }))
    (print { action: "confirm-receipt", escrow-id: escrow-id })
    (ok true)
  )
)

;; @desc Releases the funds from escrow to the seller after buyer confirmation
;; @param escrow-id: The ID of the escrow agreement
;; @returns (response bool uint)
(define-public (release-funds (escrow-id uint))
  (let ((escrow (unwrap! (map-get? escrows escrow-id) ERR-ESCROW-NOT-FOUND)))
    (asserts! (or (is-eq tx-sender (get seller escrow)) (is-eq tx-sender (get buyer escrow))) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get state escrow) STATE-GOODS-CONFIRMED) ERR-INVALID-STATE)

    (try! (as-contract (stx-transfer? (get sale-price escrow) tx-sender (get seller escrow))))

    (map-set escrows escrow-id (merge escrow { state: STATE-RELEASED }))
    (print { action: "release-funds", escrow-id: escrow-id, to: (get seller escrow) })
    (ok true)
  )
)

;; @desc Cancels an agreement before it is funded
;; @param escrow-id: The ID of the escrow agreement
;; @returns (response bool uint)
(define-public (cancel-escrow (escrow-id uint))
  (let ((escrow (unwrap! (map-get? escrows escrow-id) ERR-ESCROW-NOT-FOUND)))
    (asserts! (or (is-eq tx-sender (get seller escrow)) (is-eq tx-sender (get buyer escrow))) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get state escrow) STATE-INITIATED) ERR-CANNOT-CANCEL)

    (map-set escrows escrow-id (merge escrow { state: STATE-CANCELED }))
    (print { action: "cancel-escrow", escrow-id: escrow-id })
    (ok true)
  )
)

;; @desc Raises a dispute, locking funds until an arbiter intervenes
;; @param escrow-id: The ID of the escrow agreement
;; @returns (response bool uint)
(define-public (raise-dispute (escrow-id uint))
  (let ((escrow (unwrap! (map-get? escrows escrow-id) ERR-ESCROW-NOT-FOUND)))
    (asserts! (or (is-eq tx-sender (get seller escrow)) (is-eq tx-sender (get buyer escrow))) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get state escrow) STATE-FUNDED) ERR-INVALID-STATE)

    (map-set escrows escrow-id (merge escrow { state: STATE-DISPUTED }))
    (print { warning: "dispute-raised", escrow-id: escrow-id, by: tx-sender })
    (ok true)
  )
)

;; @desc The arbiter resolves a dispute, sending funds to either buyer or seller
;; @param escrow-id: The ID of the escrow agreement
;; @param release-to-seller: If true, funds go to seller; if false, funds are returned to buyer
;; @returns (response bool uint)
(define-public (resolve-dispute (escrow-id uint) (release-to-seller bool))
  (let (
    (escrow (unwrap! (map-get? escrows escrow-id) ERR-ESCROW-NOT-FOUND))
    (recipient (if release-to-seller (get seller escrow) (get buyer escrow)))
  )
    (asserts! (is-eq tx-sender (get arbiter escrow)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get state escrow) STATE-DISPUTED) ERR-ESCROW-NOT-IN-DISPUTE)

    (try! (as-contract (stx-transfer? (get sale-price escrow) tx-sender recipient)))

    (map-set escrows escrow-id (merge escrow { state: STATE-RELEASED }))
    (print { action: "resolve-dispute", escrow-id: escrow-id, arbiter: tx-sender, recipient: recipient })
    (ok true)
  )
)

;;;;;;;;;;;;;;;;;;;
;; Read-Only Functions ;;
;;;;;;;;;;;;;;;;;;;

;; @desc Retrieves the details of a specific escrow agreement
;; @param escrow-id: The ID of the escrow agreement
;; @returns (optional { seller: principal, buyer: principal, arbiter: principal, sale-price: uint, asset-identifier: (string-ascii 128), state: uint, creation-block: uint })
(define-read-only (get-escrow-details (escrow-id uint))
  (map-get? escrows escrow-id)
)

;; @desc Gets the current escrow count
;; @returns uint
(define-read-only (get-escrow-count)
  (var-get last-escrow-id)
)