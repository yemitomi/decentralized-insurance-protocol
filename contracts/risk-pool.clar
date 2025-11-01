;; risk-pool
;; Manages insurance pools for different risk categories, handles premium collections
;; from policyholders, calculates risk-adjusted pricing based on actuarial models,
;; and maintains reserve funds for claim payouts.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-pool-inactive (err u106))
(define-constant err-invalid-parameters (err u107))
(define-constant err-claim-exists (err u108))
(define-constant err-claim-not-pending (err u109))

;; Data Variables
(define-data-var pool-nonce uint u0)
(define-data-var policy-nonce uint u0)
(define-data-var claim-nonce uint u0)

;; Data Maps
(define-map pools
  { pool-id: uint }
  {
    name: (string-ascii 128),
    risk-category: (string-ascii 64),
    manager: principal,
    total-premiums: uint,
    total-claims-paid: uint,
    reserve-balance: uint,
    active-policies: uint,
    base-premium-rate: uint,
    risk-multiplier: uint,
    min-coverage: uint,
    max-coverage: uint,
    is-active: bool,
    created-at: uint
  }
)

(define-map policies
  { policy-id: uint }
  {
    pool-id: uint,
    policyholder: principal,
    coverage-amount: uint,
    premium-paid: uint,
    start-date: uint,
    end-date: uint,
    is-active: bool,
    claims-count: uint
  }
)

(define-map policyholder-policies
  { policyholder: principal, pool-id: uint }
  { policy-id: uint }
)

(define-map claims
  { claim-id: uint }
  {
    policy-id: uint,
    claimant: principal,
    claim-amount: uint,
    claim-date: uint,
    status: (string-ascii 32),
    resolution-date: uint,
    payout-amount: uint,
    claim-description: (string-ascii 256)
  }
)

(define-map pool-statistics
  { pool-id: uint }
  {
    total-policies-issued: uint,
    total-claims-filed: uint,
    total-claims-approved: uint,
    total-claims-rejected: uint,
    claims-ratio: uint,
    pool-utilization: uint
  }
)

;; Read-Only Functions
(define-read-only (get-pool (pool-id uint))
  (map-get? pools { pool-id: pool-id })
)

(define-read-only (get-policy (policy-id uint))
  (map-get? policies { policy-id: policy-id })
)

(define-read-only (get-policyholder-policy (policyholder principal) (pool-id uint))
  (map-get? policyholder-policies { policyholder: policyholder, pool-id: pool-id })
)

(define-read-only (get-claim (claim-id uint))
  (map-get? claims { claim-id: claim-id })
)

(define-read-only (get-pool-statistics (pool-id uint))
  (map-get? pool-statistics { pool-id: pool-id })
)

(define-read-only (get-pool-nonce)
  (var-get pool-nonce)
)

(define-read-only (get-policy-nonce)
  (var-get policy-nonce)
)

(define-read-only (get-claim-nonce)
  (var-get claim-nonce)
)

(define-read-only (calculate-premium (pool-id uint) (coverage-amount uint))
  (match (get-pool pool-id)
    pool
      (let
        (
          (base-rate (get base-premium-rate pool))
          (multiplier (get risk-multiplier pool))
          (base-premium (* coverage-amount base-rate))
        )
        (ok (/ (* base-premium multiplier) u10000))
      )
    err-not-found
  )
)

(define-read-only (get-pool-health (pool-id uint))
  (match (get-pool pool-id)
    pool
      (let
        (
          (reserves (get reserve-balance pool))
          (premiums (get total-premiums pool))
          (claims-paid (get total-claims-paid pool))
        )
        (ok {
          reserve-ratio: (if (> premiums u0) (/ (* reserves u100) premiums) u0),
          loss-ratio: (if (> premiums u0) (/ (* claims-paid u100) premiums) u0)
        })
      )
    err-not-found
  )
)

;; Public Functions
(define-public (create-pool
  (name (string-ascii 128))
  (risk-category (string-ascii 64))
  (base-premium-rate uint)
  (risk-multiplier uint)
  (min-coverage uint)
  (max-coverage uint)
)
  (let
    (
      (pool-id (+ (var-get pool-nonce) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> base-premium-rate u0) err-invalid-parameters)
    (asserts! (> risk-multiplier u0) err-invalid-parameters)
    (asserts! (< min-coverage max-coverage) err-invalid-parameters)
    
    (map-set pools
      { pool-id: pool-id }
      {
        name: name,
        risk-category: risk-category,
        manager: tx-sender,
        total-premiums: u0,
        total-claims-paid: u0,
        reserve-balance: u0,
        active-policies: u0,
        base-premium-rate: base-premium-rate,
        risk-multiplier: risk-multiplier,
        min-coverage: min-coverage,
        max-coverage: max-coverage,
        is-active: true,
        created-at: stacks-block-height
      }
    )
    
    (map-set pool-statistics
      { pool-id: pool-id }
      {
        total-policies-issued: u0,
        total-claims-filed: u0,
        total-claims-approved: u0,
        total-claims-rejected: u0,
        claims-ratio: u0,
        pool-utilization: u0
      }
    )
    
    (var-set pool-nonce pool-id)
    (ok pool-id)
  )
)

(define-public (purchase-policy
  (pool-id uint)
  (coverage-amount uint)
  (duration-blocks uint)
)
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-not-found))
      (policy-id (+ (var-get policy-nonce) u1))
      (premium (unwrap! (calculate-premium pool-id coverage-amount) err-invalid-parameters))
      (stats (unwrap! (get-pool-statistics pool-id) err-not-found))
    )
    (asserts! (get is-active pool) err-pool-inactive)
    (asserts! (>= coverage-amount (get min-coverage pool)) err-invalid-amount)
    (asserts! (<= coverage-amount (get max-coverage pool)) err-invalid-amount)
    (asserts! (> duration-blocks u0) err-invalid-parameters)
    
    ;; Update pool
    (map-set pools
      { pool-id: pool-id }
      (merge pool {
        total-premiums: (+ (get total-premiums pool) premium),
        reserve-balance: (+ (get reserve-balance pool) premium),
        active-policies: (+ (get active-policies pool) u1)
      })
    )
    
    ;; Create policy
    (map-set policies
      { policy-id: policy-id }
      {
        pool-id: pool-id,
        policyholder: tx-sender,
        coverage-amount: coverage-amount,
        premium-paid: premium,
        start-date: stacks-block-height,
        end-date: (+ stacks-block-height duration-blocks),
        is-active: true,
        claims-count: u0
      }
    )
    
    ;; Link policyholder to policy
    (map-set policyholder-policies
      { policyholder: tx-sender, pool-id: pool-id }
      { policy-id: policy-id }
    )
    
    ;; Update statistics
    (map-set pool-statistics
      { pool-id: pool-id }
      (merge stats {
        total-policies-issued: (+ (get total-policies-issued stats) u1)
      })
    )
    
    (var-set policy-nonce policy-id)
    (ok policy-id)
  )
)

(define-public (file-claim
  (policy-id uint)
  (claim-amount uint)
  (claim-description (string-ascii 256))
)
  (let
    (
      (policy (unwrap! (get-policy policy-id) err-not-found))
      (pool (unwrap! (get-pool (get pool-id policy)) err-not-found))
      (claim-id (+ (var-get claim-nonce) u1))
      (stats (unwrap! (get-pool-statistics (get pool-id policy)) err-not-found))
    )
    (asserts! (is-eq tx-sender (get policyholder policy)) err-unauthorized)
    (asserts! (get is-active policy) err-pool-inactive)
    (asserts! (<= stacks-block-height (get end-date policy)) err-invalid-parameters)
    (asserts! (<= claim-amount (get coverage-amount policy)) err-invalid-amount)
    (asserts! (> claim-amount u0) err-invalid-amount)
    
    ;; Create claim
    (map-set claims
      { claim-id: claim-id }
      {
        policy-id: policy-id,
        claimant: tx-sender,
        claim-amount: claim-amount,
        claim-date: stacks-block-height,
        status: "pending",
        resolution-date: u0,
        payout-amount: u0,
        claim-description: claim-description
      }
    )
    
    ;; Update policy claims count
    (map-set policies
      { policy-id: policy-id }
      (merge policy {
        claims-count: (+ (get claims-count policy) u1)
      })
    )
    
    ;; Update statistics
    (map-set pool-statistics
      { pool-id: (get pool-id policy) }
      (merge stats {
        total-claims-filed: (+ (get total-claims-filed stats) u1)
      })
    )
    
    (var-set claim-nonce claim-id)
    (ok claim-id)
  )
)

(define-public (approve-claim (claim-id uint) (payout-amount uint))
  (let
    (
      (claim (unwrap! (get-claim claim-id) err-not-found))
      (policy (unwrap! (get-policy (get policy-id claim)) err-not-found))
      (pool (unwrap! (get-pool (get pool-id policy)) err-not-found))
      (stats (unwrap! (get-pool-statistics (get pool-id policy)) err-not-found))
    )
    (asserts! (is-eq tx-sender (get manager pool)) err-unauthorized)
    (asserts! (is-eq (get status claim) "pending") err-claim-not-pending)
    (asserts! (<= payout-amount (get claim-amount claim)) err-invalid-amount)
    (asserts! (<= payout-amount (get reserve-balance pool)) err-insufficient-funds)
    
    ;; Update claim
    (map-set claims
      { claim-id: claim-id }
      (merge claim {
        status: "approved",
        resolution-date: stacks-block-height,
        payout-amount: payout-amount
      })
    )
    
    ;; Update pool
    (map-set pools
      { pool-id: (get pool-id policy) }
      (merge pool {
        total-claims-paid: (+ (get total-claims-paid pool) payout-amount),
        reserve-balance: (- (get reserve-balance pool) payout-amount)
      })
    )
    
    ;; Update statistics
    (map-set pool-statistics
      { pool-id: (get pool-id policy) }
      (merge stats {
        total-claims-approved: (+ (get total-claims-approved stats) u1)
      })
    )
    
    (ok true)
  )
)

(define-public (reject-claim (claim-id uint))
  (let
    (
      (claim (unwrap! (get-claim claim-id) err-not-found))
      (policy (unwrap! (get-policy (get policy-id claim)) err-not-found))
      (pool (unwrap! (get-pool (get pool-id policy)) err-not-found))
      (stats (unwrap! (get-pool-statistics (get pool-id policy)) err-not-found))
    )
    (asserts! (is-eq tx-sender (get manager pool)) err-unauthorized)
    (asserts! (is-eq (get status claim) "pending") err-claim-not-pending)
    
    ;; Update claim
    (map-set claims
      { claim-id: claim-id }
      (merge claim {
        status: "rejected",
        resolution-date: stacks-block-height
      })
    )
    
    ;; Update statistics
    (map-set pool-statistics
      { pool-id: (get pool-id policy) }
      (merge stats {
        total-claims-rejected: (+ (get total-claims-rejected stats) u1)
      })
    )
    
    (ok true)
  )
)

(define-public (update-pool-status (pool-id uint) (active bool))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get manager pool)) err-unauthorized)
    
    (map-set pools
      { pool-id: pool-id }
      (merge pool { is-active: active })
    )
    (ok true)
  )
)

(define-public (update-premium-rates
  (pool-id uint)
  (base-premium-rate uint)
  (risk-multiplier uint)
)
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get manager pool)) err-unauthorized)
    (asserts! (> base-premium-rate u0) err-invalid-parameters)
    (asserts! (> risk-multiplier u0) err-invalid-parameters)
    
    (map-set pools
      { pool-id: pool-id }
      (merge pool {
        base-premium-rate: base-premium-rate,
        risk-multiplier: risk-multiplier
      })
    )
    (ok true)
  )
)

(define-public (cancel-policy (policy-id uint))
  (let
    (
      (policy (unwrap! (get-policy policy-id) err-not-found))
      (pool (unwrap! (get-pool (get pool-id policy)) err-not-found))
    )
    (asserts! (is-eq tx-sender (get policyholder policy)) err-unauthorized)
    (asserts! (get is-active policy) err-pool-inactive)
    
    ;; Deactivate policy
    (map-set policies
      { policy-id: policy-id }
      (merge policy { is-active: false })
    )
    
    ;; Update pool
    (map-set pools
      { pool-id: (get pool-id policy) }
      (merge pool {
        active-policies: (- (get active-policies pool) u1)
      })
    )
    
    (ok true)
  )
)

;; title: risk-pool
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

