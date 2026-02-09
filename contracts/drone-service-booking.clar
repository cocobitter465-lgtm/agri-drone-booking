;; Agri Drone Service Booking System
;; A transparent platform for booking agricultural drone services

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-status (err u105))
(define-constant err-insufficient-balance (err u106))
(define-constant err-service-inactive (err u107))
(define-constant err-invalid-service-type (err u108))
(define-constant err-booking-expired (err u109))
(define-constant err-already-completed (err u110))

;; Service type constants
(define-constant service-type-spraying u1)
(define-constant service-type-imaging u2)
(define-constant service-type-thermal u3)
(define-constant service-type-surveillance u4)

;; Booking status constants
(define-constant status-pending u1)
(define-constant status-confirmed u2)
(define-constant status-completed u3)
(define-constant status-cancelled u4)
(define-constant status-disputed u5)

;; Data Variables
(define-data-var next-service-id uint u1)
(define-data-var next-booking-id uint u1)
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee
(define-data-var total-platform-fees uint u0)

;; Data Maps

;; Drone service operator registry
(define-map drone-services
  { service-id: uint }
  {
    operator: principal,
    service-type: uint,
    hourly-rate: uint,
    coverage-capacity: uint, ;; in hectares per hour
    is-active: bool,
    total-bookings: uint,
    completed-bookings: uint,
    total-earnings: uint,
    registration-block: uint,
    drone-model: (string-ascii 50),
    operator-name: (string-ascii 100)
  }
)

;; Operator principal to service ID mapping
(define-map operator-to-service
  { operator: principal }
  { service-id: uint }
)

;; Booking records
(define-map bookings
  { booking-id: uint }
  {
    farmer: principal,
    service-id: uint,
    operator: principal,
    service-type: uint,
    hours-booked: uint,
    area-coverage: uint, ;; in hectares
    total-cost: uint,
    deposit-amount: uint,
    status: uint,
    booking-block: uint,
    service-date: uint, ;; block height for scheduled service
    completion-block: uint,
    farm-location: (string-ascii 200),
    special-instructions: (string-ascii 300)
  }
)

;; Farmer booking history
(define-map farmer-bookings
  { farmer: principal, index: uint }
  { booking-id: uint }
)

(define-map farmer-booking-count
  { farmer: principal }
  { count: uint }
)

;; Operator earnings available for withdrawal
(define-map operator-balances
  { operator: principal }
  { available-balance: uint, total-withdrawn: uint }
)

;; Escrow holdings for active bookings
(define-map booking-escrow
  { booking-id: uint }
  { amount: uint, deposited: bool }
)

;; Service ratings and reviews
(define-map service-ratings
  { booking-id: uint }
  {
    rating: uint, ;; 1-5 stars
    review: (string-ascii 500),
    rated-by: principal,
    rating-block: uint
  }
)

;; Dispute records
(define-map disputes
  { booking-id: uint }
  {
    raised-by: principal,
    reason: (string-ascii 500),
    dispute-block: uint,
    resolved: bool,
    resolution: (string-ascii 500)
  }
)

;; Read-only functions

(define-read-only (get-service-details (service-id uint))
  (map-get? drone-services { service-id: service-id })
)

(define-read-only (get-operator-service (operator principal))
  (map-get? operator-to-service { operator: operator })
)

(define-read-only (get-booking-info (booking-id uint))
  (map-get? bookings { booking-id: booking-id })
)

(define-read-only (get-booking-escrow (booking-id uint))
  (map-get? booking-escrow { booking-id: booking-id })
)

(define-read-only (get-operator-balance (operator principal))
  (default-to 
    { available-balance: u0, total-withdrawn: u0 }
    (map-get? operator-balances { operator: operator })
  )
)

(define-read-only (get-farmer-booking-count (farmer principal))
  (default-to 
    { count: u0 }
    (map-get? farmer-booking-count { farmer: farmer })
  )
)

(define-read-only (get-farmer-booking-at-index (farmer principal) (index uint))
  (map-get? farmer-bookings { farmer: farmer, index: index })
)

(define-read-only (get-service-rating (booking-id uint))
  (map-get? service-ratings { booking-id: booking-id })
)

(define-read-only (get-dispute-info (booking-id uint))
  (map-get? disputes { booking-id: booking-id })
)

(define-read-only (get-platform-fee-percentage)
  (var-get platform-fee-percentage)
)

(define-read-only (get-total-platform-fees)
  (var-get total-platform-fees)
)

(define-read-only (calculate-booking-cost (service-id uint) (hours uint))
  (match (map-get? drone-services { service-id: service-id })
    service-data
      (let
        (
          (base-cost (* (get hourly-rate service-data) hours))
          (platform-fee (/ (* base-cost (var-get platform-fee-percentage)) u100))
          (total (+ base-cost platform-fee))
        )
        (ok { base-cost: base-cost, platform-fee: platform-fee, total-cost: total })
      )
    err-not-found
  )
)

(define-read-only (is-service-available (service-id uint))
  (match (map-get? drone-services { service-id: service-id })
    service-data (ok (get is-active service-data))
    err-not-found
  )
)

(define-read-only (get-next-service-id)
  (var-get next-service-id)
)

(define-read-only (get-next-booking-id)
  (var-get next-booking-id)
)

;; Public functions

;; Register as a drone service operator
(define-public (register-operator 
    (service-type uint)
    (hourly-rate uint)
    (coverage-capacity uint)
    (drone-model (string-ascii 50))
    (operator-name (string-ascii 100))
  )
  (let
    (
      (service-id (var-get next-service-id))
      (caller tx-sender)
    )
    ;; Validations
    (asserts! (is-none (map-get? operator-to-service { operator: caller })) err-already-exists)
    (asserts! (> hourly-rate u0) err-invalid-amount)
    (asserts! (> coverage-capacity u0) err-invalid-amount)
    (asserts! (or (is-eq service-type service-type-spraying)
                  (is-eq service-type service-type-imaging)
                  (is-eq service-type service-type-thermal)
                  (is-eq service-type service-type-surveillance))
              err-invalid-service-type)
    
    ;; Create service record
    (map-set drone-services
      { service-id: service-id }
      {
        operator: caller,
        service-type: service-type,
        hourly-rate: hourly-rate,
        coverage-capacity: coverage-capacity,
        is-active: true,
        total-bookings: u0,
        completed-bookings: u0,
        total-earnings: u0,
        registration-block: stacks-block-height,
        drone-model: drone-model,
        operator-name: operator-name
      }
    )
    
    ;; Map operator to service
    (map-set operator-to-service
      { operator: caller }
      { service-id: service-id }
    )
    
    ;; Initialize operator balance
    (map-set operator-balances
      { operator: caller }
      { available-balance: u0, total-withdrawn: u0 }
    )
    
    ;; Increment service ID
    (var-set next-service-id (+ service-id u1))
    
    (ok service-id)
  )
)

;; Update service availability status
(define-public (update-service-availability (is-active bool))
  (let
    (
      (operator-service (unwrap! (map-get? operator-to-service { operator: tx-sender }) err-not-found))
      (service-id (get service-id operator-service))
      (service-data (unwrap! (map-get? drone-services { service-id: service-id }) err-not-found))
    )
    (asserts! (is-eq (get operator service-data) tx-sender) err-unauthorized)
    
    (map-set drone-services
      { service-id: service-id }
      (merge service-data { is-active: is-active })
    )
    
    (ok true)
  )
)

;; Update service pricing
(define-public (update-pricing (new-hourly-rate uint))
  (let
    (
      (operator-service (unwrap! (map-get? operator-to-service { operator: tx-sender }) err-not-found))
      (service-id (get service-id operator-service))
      (service-data (unwrap! (map-get? drone-services { service-id: service-id }) err-not-found))
    )
    (asserts! (is-eq (get operator service-data) tx-sender) err-unauthorized)
    (asserts! (> new-hourly-rate u0) err-invalid-amount)
    
    (map-set drone-services
      { service-id: service-id }
      (merge service-data { hourly-rate: new-hourly-rate })
    )
    
    (ok true)
  )
)

;; Create a booking request
(define-public (create-booking
    (service-id uint)
    (hours-booked uint)
    (area-coverage uint)
    (service-date uint)
    (farm-location (string-ascii 200))
    (special-instructions (string-ascii 300))
  )
  (let
    (
      (booking-id (var-get next-booking-id))
      (farmer tx-sender)
      (service-data (unwrap! (map-get? drone-services { service-id: service-id }) err-not-found))
      (cost-calculation (unwrap! (calculate-booking-cost service-id hours-booked) err-invalid-amount))
      (total-cost (get total-cost cost-calculation))
      (farmer-booking-index (get count (get-farmer-booking-count farmer)))
    )
    ;; Validations
    (asserts! (get is-active service-data) err-service-inactive)
    (asserts! (> hours-booked u0) err-invalid-amount)
    (asserts! (> area-coverage u0) err-invalid-amount)
    (asserts! (>= service-date stacks-block-height) err-booking-expired)
    
    ;; Transfer deposit to contract (full amount as escrow)
    (try! (stx-transfer? total-cost farmer (as-contract tx-sender)))
    
    ;; Create booking record
    (map-set bookings
      { booking-id: booking-id }
      {
        farmer: farmer,
        service-id: service-id,
        operator: (get operator service-data),
        service-type: (get service-type service-data),
        hours-booked: hours-booked,
        area-coverage: area-coverage,
        total-cost: total-cost,
        deposit-amount: total-cost,
        status: status-pending,
        booking-block: stacks-block-height,
        service-date: service-date,
        completion-block: u0,
        farm-location: farm-location,
        special-instructions: special-instructions
      }
    )
    
    ;; Record escrow
    (map-set booking-escrow
      { booking-id: booking-id }
      { amount: total-cost, deposited: true }
    )
    
    ;; Update farmer booking history
    (map-set farmer-bookings
      { farmer: farmer, index: farmer-booking-index }
      { booking-id: booking-id }
    )
    
    (map-set farmer-booking-count
      { farmer: farmer }
      { count: (+ farmer-booking-index u1) }
    )
    
    ;; Update service statistics
    (map-set drone-services
      { service-id: service-id }
      (merge service-data { total-bookings: (+ (get total-bookings service-data) u1) })
    )
    
    ;; Increment booking ID
    (var-set next-booking-id (+ booking-id u1))
    
    (ok booking-id)
  )
)

;; Operator confirms service completion
(define-public (complete-service (booking-id uint))
  (let
    (
      (booking-data (unwrap! (map-get? bookings { booking-id: booking-id }) err-not-found))
    )
    ;; Validations
    (asserts! (is-eq (get operator booking-data) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status booking-data) status-pending) err-invalid-status)
    
    ;; Update booking status
    (map-set bookings
      { booking-id: booking-id }
      (merge booking-data { 
        status: status-confirmed,
        completion-block: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Farmer confirms service and releases payment
(define-public (confirm-service (booking-id uint))
  (let
    (
      (booking-data (unwrap! (map-get? bookings { booking-id: booking-id }) err-not-found))
      (escrow-data (unwrap! (map-get? booking-escrow { booking-id: booking-id }) err-not-found))
      (escrow-amount (get amount escrow-data))
      (platform-fee (/ (* escrow-amount (var-get platform-fee-percentage)) u100))
      (operator-payment (- escrow-amount platform-fee))
      (operator (get operator booking-data))
      (operator-balance (get-operator-balance operator))
    )
    ;; Validations
    (asserts! (is-eq (get farmer booking-data) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status booking-data) status-confirmed) err-invalid-status)
    (asserts! (get deposited escrow-data) err-not-found)
    
    ;; Update booking status
    (map-set bookings
      { booking-id: booking-id }
      (merge booking-data { status: status-completed })
    )
    
    ;; Clear escrow
    (map-set booking-escrow
      { booking-id: booking-id }
      { amount: u0, deposited: false }
    )
    
    ;; Add to operator balance
    (map-set operator-balances
      { operator: operator }
      { 
        available-balance: (+ (get available-balance operator-balance) operator-payment),
        total-withdrawn: (get total-withdrawn operator-balance)
      }
    )
    
    ;; Track platform fees
    (var-set total-platform-fees (+ (var-get total-platform-fees) platform-fee))
    
    ;; Update service statistics
    (let
      (
        (service-data (unwrap! (map-get? drone-services { service-id: (get service-id booking-data) }) err-not-found))
      )
      (map-set drone-services
        { service-id: (get service-id booking-data) }
        (merge service-data { 
          completed-bookings: (+ (get completed-bookings service-data) u1),
          total-earnings: (+ (get total-earnings service-data) operator-payment)
        })
      )
    )
    
    (ok true)
  )
)

;; Cancel booking and refund
(define-public (cancel-booking (booking-id uint))
  (let
    (
      (booking-data (unwrap! (map-get? bookings { booking-id: booking-id }) err-not-found))
      (escrow-data (unwrap! (map-get? booking-escrow { booking-id: booking-id }) err-not-found))
      (farmer (get farmer booking-data))
    )
    ;; Only farmer can cancel
    (asserts! (is-eq farmer tx-sender) err-unauthorized)
    ;; Can only cancel pending bookings
    (asserts! (is-eq (get status booking-data) status-pending) err-invalid-status)
    (asserts! (get deposited escrow-data) err-not-found)
    
    ;; Refund to farmer
    (try! (as-contract (stx-transfer? (get amount escrow-data) tx-sender farmer)))
    
    ;; Update booking status
    (map-set bookings
      { booking-id: booking-id }
      (merge booking-data { status: status-cancelled })
    )
    
    ;; Clear escrow
    (map-set booking-escrow
      { booking-id: booking-id }
      { amount: u0, deposited: false }
    )
    
    (ok true)
  )
)

;; Operator withdraws earnings
(define-public (withdraw-earnings (amount uint))
  (let
    (
      (operator tx-sender)
      (balance-data (get-operator-balance operator))
      (available (get available-balance balance-data))
    )
    (asserts! (>= available amount) err-insufficient-balance)
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Transfer to operator
    (try! (as-contract (stx-transfer? amount tx-sender operator)))
    
    ;; Update balance
    (map-set operator-balances
      { operator: operator }
      { 
        available-balance: (- available amount),
        total-withdrawn: (+ (get total-withdrawn balance-data) amount)
      }
    )
    
    (ok true)
  )
)

;; Submit service rating
(define-public (rate-service
    (booking-id uint)
    (rating uint)
    (review (string-ascii 500))
  )
  (let
    (
      (booking-data (unwrap! (map-get? bookings { booking-id: booking-id }) err-not-found))
    )
    ;; Validations
    (asserts! (is-eq (get farmer booking-data) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status booking-data) status-completed) err-invalid-status)
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-amount)
    
    ;; Record rating
    (map-set service-ratings
      { booking-id: booking-id }
      {
        rating: rating,
        review: review,
        rated-by: tx-sender,
        rating-block: stacks-block-height
      }
    )
    
    (ok true)
  )
)

;; Raise a dispute
(define-public (raise-dispute
    (booking-id uint)
    (reason (string-ascii 500))
  )
  (let
    (
      (booking-data (unwrap! (map-get? bookings { booking-id: booking-id }) err-not-found))
    )
    ;; Only farmer can raise disputes
    (asserts! (is-eq (get farmer booking-data) tx-sender) err-unauthorized)
    ;; Can only dispute confirmed services
    (asserts! (is-eq (get status booking-data) status-confirmed) err-invalid-status)
    
    ;; Record dispute
    (map-set disputes
      { booking-id: booking-id }
      {
        raised-by: tx-sender,
        reason: reason,
        dispute-block: stacks-block-height,
        resolved: false,
        resolution: ""
      }
    )
    
    ;; Update booking status
    (map-set bookings
      { booking-id: booking-id }
      (merge booking-data { status: status-disputed })
    )
    
    (ok true)
  )
)

;; Admin function to resolve disputes
(define-public (resolve-dispute
    (booking-id uint)
    (refund-to-farmer bool)
    (resolution (string-ascii 500))
  )
  (let
    (
      (booking-data (unwrap! (map-get? bookings { booking-id: booking-id }) err-not-found))
      (dispute-data (unwrap! (map-get? disputes { booking-id: booking-id }) err-not-found))
      (escrow-data (unwrap! (map-get? booking-escrow { booking-id: booking-id }) err-not-found))
    )
    ;; Only contract owner can resolve
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status booking-data) status-disputed) err-invalid-status)
    (asserts! (not (get resolved dispute-data)) err-already-completed)
    
    (if refund-to-farmer
      ;; Refund to farmer
      (begin
        (try! (as-contract (stx-transfer? (get amount escrow-data) tx-sender (get farmer booking-data))))
        (map-set booking-escrow
          { booking-id: booking-id }
          { amount: u0, deposited: false }
        )
      )
      ;; Pay operator
      (begin
        (let
          (
            (escrow-amount (get amount escrow-data))
            (platform-fee (/ (* escrow-amount (var-get platform-fee-percentage)) u100))
            (operator-payment (- escrow-amount platform-fee))
            (operator (get operator booking-data))
            (operator-balance (get-operator-balance operator))
          )
          (map-set operator-balances
            { operator: operator }
            { 
              available-balance: (+ (get available-balance operator-balance) operator-payment),
              total-withdrawn: (get total-withdrawn operator-balance)
            }
          )
          (var-set total-platform-fees (+ (var-get total-platform-fees) platform-fee))
          (map-set booking-escrow
            { booking-id: booking-id }
            { amount: u0, deposited: false }
          )
        )
      )
    )
    
    ;; Mark dispute as resolved
    (map-set disputes
      { booking-id: booking-id }
      (merge dispute-data { resolved: true, resolution: resolution })
    )
    
    ;; Update booking status
    (map-set bookings
      { booking-id: booking-id }
      (merge booking-data { status: status-completed })
    )
    
    (ok true)
  )
)

;; Admin function to update platform fee
(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u20) err-invalid-amount) ;; Max 20% fee
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)

;; Admin function to withdraw platform fees
(define-public (withdraw-platform-fees (amount uint))
  (let
    (
      (total-fees (var-get total-platform-fees))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount total-fees) err-insufficient-balance)
    (asserts! (> amount u0) err-invalid-amount)
    
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (var-set total-platform-fees (- total-fees amount))
    
    (ok true)
  )
)

;; title: drone-service-booking
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

