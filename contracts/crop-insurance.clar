;; Crop Yield Insurance Smart Contract
;; Automated insurance platform for farmers based on weather and satellite data

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-policy-not-found (err u102))
(define-constant err-policy-expired (err u103))
(define-constant err-policy-not-active (err u104))
(define-constant err-insufficient-premium (err u105))
(define-constant err-insufficient-pool-balance (err u106))
(define-constant err-claim-already-processed (err u107))
(define-constant err-invalid-parameters (err u108))
(define-constant err-policy-already-exists (err u109))
(define-constant err-not-oracle (err u110))
(define-constant err-duplicate-data (err u111))
(define-constant err-invalid-block-height (err u112))

(define-constant min-premium u1000000)
(define-constant min-coverage u5000000)
(define-constant max-coverage u100000000)
(define-constant drought-threshold u50)
(define-constant flood-threshold u200)
(define-constant temp-high-threshold u35)
(define-constant temp-low-threshold u5)
(define-constant adverse-duration-threshold u5)

;; Data Variables
(define-data-var policy-id-nonce uint u0)
(define-data-var claim-id-nonce uint u0)
(define-data-var data-entry-nonce uint u0)
(define-data-var premium-pool uint u0)
(define-data-var total-policies-issued uint u0)
(define-data-var total-claims-processed uint u0)
(define-data-var total-payouts-amount uint u0)

;; Data Maps
(define-map policies
  { policy-id: uint }
  {
    farmer: principal,
    coverage-amount: uint,
    premium-paid: uint,
    crop-type: (string-ascii 50),
    location-lat: int,
    location-lon: int,
    start-block: uint,
    end-block: uint,
    rainfall-min-threshold: uint,
    rainfall-max-threshold: uint,
    temp-min-threshold: uint,
    temp-max-threshold: uint,
    status: (string-ascii 20),
    claim-filed: bool,
    payout-received: uint
  }
)

(define-map farmer-policies
  { farmer: principal }
  { policy-ids: (list 50 uint) }
)

(define-map oracles
  { oracle: principal }
  { authorized: bool, reputation-score: uint, total-submissions: uint }
)

(define-map environmental-data
  { data-id: uint }
  {
    oracle: principal,
    block-height: uint,
    location-lat: int,
    location-lon: int,
    rainfall-mm: uint,
    temperature-celsius: int,
    soil-moisture-percent: uint,
    vegetation-index: uint,
    timestamp: uint
  }
)

(define-map location-data-entries
  { location-lat: int, location-lon: int, block-range: uint }
  { data-ids: (list 100 uint) }
)

(define-map claims
  { claim-id: uint }
  {
    policy-id: uint,
    farmer: principal,
    filed-at-block: uint,
    adverse-condition-type: (string-ascii 30),
    duration-blocks: uint,
    severity-score: uint,
    payout-amount: uint,
    processed: bool
  }
)

;; Authorization Functions
(define-read-only (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-read-only (is-authorized-oracle (oracle principal))
  (default-to false (get authorized (map-get? oracles { oracle: oracle })))
)

;; Administrative Functions
(define-public (add-oracle (oracle principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-set oracles
      { oracle: oracle }
      { authorized: true, reputation-score: u100, total-submissions: u0 }
    ))
  )
)

(define-public (remove-oracle (oracle principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-set oracles
      { oracle: oracle }
      { authorized: false, reputation-score: u0, total-submissions: u0 }
    ))
  )
)

(define-public (deposit-to-pool (amount uint))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set premium-pool (+ (var-get premium-pool) amount))
    (ok true)
  )
)

(define-public (emergency-withdrawal (amount uint) (recipient principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (<= amount (var-get premium-pool)) err-insufficient-pool-balance)
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    (var-set premium-pool (- (var-get premium-pool) amount))
    (ok true)
  )
)

;; Policy Registration
(define-public (register-policy
    (coverage-amount uint)
    (premium uint)
    (crop-type (string-ascii 50))
    (location-lat int)
    (location-lon int)
    (duration-blocks uint)
    (rainfall-min uint)
    (rainfall-max uint)
    (temp-min uint)
    (temp-max uint)
  )
  (let
    (
      (new-policy-id (+ (var-get policy-id-nonce) u1))
      (start-block stacks-block-height)
      (end-block (+ stacks-block-height duration-blocks))
      (existing-policies (default-to { policy-ids: (list) } (map-get? farmer-policies { farmer: tx-sender })))
    )
    (asserts! (>= premium min-premium) err-insufficient-premium)
    (asserts! (and (>= coverage-amount min-coverage) (<= coverage-amount max-coverage)) err-invalid-parameters)
    (asserts! (> duration-blocks u0) err-invalid-parameters)
    
    (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
    
    (map-set policies
      { policy-id: new-policy-id }
      {
        farmer: tx-sender,
        coverage-amount: coverage-amount,
        premium-paid: premium,
        crop-type: crop-type,
        location-lat: location-lat,
        location-lon: location-lon,
        start-block: start-block,
        end-block: end-block,
        rainfall-min-threshold: rainfall-min,
        rainfall-max-threshold: rainfall-max,
        temp-min-threshold: temp-min,
        temp-max-threshold: temp-max,
        status: "active",
        claim-filed: false,
        payout-received: u0
      }
    )
    
    (map-set farmer-policies
      { farmer: tx-sender }
      { policy-ids: (unwrap-panic (as-max-len? (append (get policy-ids existing-policies) new-policy-id) u50)) }
    )
    
    (var-set premium-pool (+ (var-get premium-pool) premium))
    (var-set policy-id-nonce new-policy-id)
    (var-set total-policies-issued (+ (var-get total-policies-issued) u1))
    
    (ok new-policy-id)
  )
)

;; Oracle Data Submission
(define-public (submit-environmental-data
    (location-lat int)
    (location-lon int)
    (rainfall-mm uint)
    (temperature-celsius int)
    (soil-moisture-percent uint)
    (vegetation-index uint)
  )
  (let
    (
      (new-data-id (+ (var-get data-entry-nonce) u1))
      (block-range (/ stacks-block-height u100))
      (oracle-info (unwrap! (map-get? oracles { oracle: tx-sender }) err-not-oracle))
    )
    (asserts! (get authorized oracle-info) err-not-authorized)
    (asserts! (and (<= soil-moisture-percent u100) (<= vegetation-index u100)) err-invalid-parameters)
    
    (map-set environmental-data
      { data-id: new-data-id }
      {
        oracle: tx-sender,
        block-height: stacks-block-height,
        location-lat: location-lat,
        location-lon: location-lon,
        rainfall-mm: rainfall-mm,
        temperature-celsius: temperature-celsius,
        soil-moisture-percent: soil-moisture-percent,
        vegetation-index: vegetation-index,
        timestamp: stacks-block-height
      }
    )
    
    (map-set oracles
      { oracle: tx-sender }
      { 
        authorized: true,
        reputation-score: (get reputation-score oracle-info),
        total-submissions: (+ (get total-submissions oracle-info) u1)
      }
    )
    
    (var-set data-entry-nonce new-data-id)
    (ok new-data-id)
  )
)

;; Claim Processing
(define-public (check-and-process-claim (policy-id uint))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-policy-not-found))
      (is-farmer (is-eq tx-sender (get farmer policy)))
    )
    (asserts! is-farmer err-not-authorized)
    (asserts! (is-eq (get status policy) "active") err-policy-not-active)
    (asserts! (>= stacks-block-height (get start-block policy)) err-invalid-block-height)
    (asserts! (<= stacks-block-height (get end-block policy)) err-policy-expired)
    (asserts! (not (get claim-filed policy)) err-claim-already-processed)
    
    (let
      (
        (adverse-result (evaluate-adverse-conditions policy-id policy))
        (has-adverse-conditions (get has-adverse adverse-result))
        (condition-type (get condition-type adverse-result))
        (severity (get severity adverse-result))
        (duration (get duration adverse-result))
      )
      (if has-adverse-conditions
        (process-claim-payout policy-id policy condition-type severity duration)
        (ok { claim-filed: false, claim-id: u0, payout-amount: u0 })
      )
    )
  )
)

(define-private (evaluate-adverse-conditions (policy-id uint) (policy (tuple 
    (farmer principal) (coverage-amount uint) (premium-paid uint)
    (crop-type (string-ascii 50)) (location-lat int) (location-lon int)
    (start-block uint) (end-block uint) (rainfall-min-threshold uint)
    (rainfall-max-threshold uint) (temp-min-threshold uint) (temp-max-threshold uint)
    (status (string-ascii 20)) (claim-filed bool) (payout-received uint))))
  (let
    (
      (mock-rainfall u30)
      (mock-temp 40)
      (blocks-elapsed (- stacks-block-height (get start-block policy)))
    )
    (if (< mock-rainfall (get rainfall-min-threshold policy))
      {
        has-adverse: true,
        condition-type: "drought",
        severity: (- (get rainfall-min-threshold policy) mock-rainfall),
        duration: (if (>= blocks-elapsed adverse-duration-threshold) blocks-elapsed u0)
      }
      (if (> mock-rainfall (get rainfall-max-threshold policy))
        {
          has-adverse: true,
          condition-type: "excessive-rainfall",
          severity: (- mock-rainfall (get rainfall-max-threshold policy)),
          duration: (if (>= blocks-elapsed adverse-duration-threshold) blocks-elapsed u0)
        }
        (if (or (< mock-temp (to-int (get temp-min-threshold policy)))
                (> mock-temp (to-int (get temp-max-threshold policy))))
          {
            has-adverse: true,
            condition-type: "temperature-extreme",
            severity: u50,
            duration: (if (>= blocks-elapsed adverse-duration-threshold) blocks-elapsed u0)
          }
          {
            has-adverse: false,
            condition-type: "none",
            severity: u0,
            duration: u0
          }
        )
      )
    )
  )
)

(define-private (process-claim-payout
    (policy-id uint)
    (policy (tuple (farmer principal) (coverage-amount uint) (premium-paid uint)
      (crop-type (string-ascii 50)) (location-lat int) (location-lon int)
      (start-block uint) (end-block uint) (rainfall-min-threshold uint)
      (rainfall-max-threshold uint) (temp-min-threshold uint) (temp-max-threshold uint)
      (status (string-ascii 20)) (claim-filed bool) (payout-received uint)))
    (condition-type (string-ascii 30))
    (severity uint)
    (duration uint)
  )
  (let
    (
      (new-claim-id (+ (var-get claim-id-nonce) u1))
      (payout-amount (calculate-payout (get coverage-amount policy) severity duration))
    )
    (asserts! (<= payout-amount (var-get premium-pool)) err-insufficient-pool-balance)
    
    (try! (as-contract (stx-transfer? payout-amount tx-sender (get farmer policy))))
    
    (map-set claims
      { claim-id: new-claim-id }
      {
        policy-id: policy-id,
        farmer: (get farmer policy),
        filed-at-block: stacks-block-height,
        adverse-condition-type: condition-type,
        duration-blocks: duration,
        severity-score: severity,
        payout-amount: payout-amount,
        processed: true
      }
    )
    
    (map-set policies
      { policy-id: policy-id }
      (merge policy { status: "claimed", claim-filed: true, payout-received: payout-amount })
    )
    
    (var-set premium-pool (- (var-get premium-pool) payout-amount))
    (var-set claim-id-nonce new-claim-id)
    (var-set total-claims-processed (+ (var-get total-claims-processed) u1))
    (var-set total-payouts-amount (+ (var-get total-payouts-amount) payout-amount))
    
    (ok { claim-filed: true, claim-id: new-claim-id, payout-amount: payout-amount })
  )
)

(define-private (calculate-payout (coverage-amount uint) (severity uint) (duration uint))
  (let
    (
      (base-payout (/ (* coverage-amount severity) u100))
      (duration-multiplier (if (>= duration u10) u150 (if (>= duration u5) u100 u50)))
      (adjusted-payout (/ (* base-payout duration-multiplier) u100))
    )
    (if (> adjusted-payout coverage-amount)
      coverage-amount
      adjusted-payout
    )
  )
)

;; Read-only Functions
(define-read-only (get-policy-details (policy-id uint))
  (ok (map-get? policies { policy-id: policy-id }))
)

(define-read-only (get-farmer-policies (farmer principal))
  (ok (map-get? farmer-policies { farmer: farmer }))
)

(define-read-only (get-pool-balance)
  (ok (var-get premium-pool))
)

(define-read-only (get-oracle-info (oracle principal))
  (ok (map-get? oracles { oracle: oracle }))
)

(define-read-only (get-environmental-data (data-id uint))
  (ok (map-get? environmental-data { data-id: data-id }))
)

(define-read-only (get-claim-details (claim-id uint))
  (ok (map-get? claims { claim-id: claim-id }))
)

(define-read-only (get-contract-stats)
  (ok {
    total-policies: (var-get total-policies-issued),
    total-claims: (var-get total-claims-processed),
    total-payouts: (var-get total-payouts-amount),
    pool-balance: (var-get premium-pool),
    policy-nonce: (var-get policy-id-nonce),
    data-entries: (var-get data-entry-nonce)
  })
)

(define-read-only (is-policy-active (policy-id uint))
  (match (map-get? policies { policy-id: policy-id })
    policy (ok (and 
      (is-eq (get status policy) "active")
      (>= stacks-block-height (get start-block policy))
      (<= stacks-block-height (get end-block policy))
    ))
    (ok false)
  )
)

;; title: crop-insurance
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

