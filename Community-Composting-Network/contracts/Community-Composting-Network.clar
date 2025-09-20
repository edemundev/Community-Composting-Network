;; Community Composting Network Smart Contract
;; Coordinates organic waste processing with reward tokens

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-facility-inactive (err u105))
(define-constant err-unauthorized (err u106))

;; Token configuration
(define-fungible-token compost-token)

;; Data structures
(define-map facilities
  { facility-id: uint }
  {
    owner: principal,
    name: (string-ascii 64),
    location: (string-ascii 128),
    capacity: uint,
    current-load: uint,
    reward-rate: uint,
    is-active: bool,
    total-processed: uint
  }
)

(define-map user-profiles
  { user: principal }
  {
    total-contributions: uint,
    total-rewards: uint,
    reputation-score: uint,
    is-verified: bool
  }
)

(define-map waste-contributions
  { contribution-id: uint }
  {
    contributor: principal,
    facility-id: uint,
    waste-type: (string-ascii 32),
    weight-kg: uint,
    timestamp: uint,
    processed: bool,
    reward-amount: uint
  }
)

(define-map processing-batches
  { batch-id: uint }
  {
    facility-id: uint,
    total-weight: uint,
    start-time: uint,
    estimated-completion: uint,
    status: (string-ascii 20),
    participants: uint
  }
)

;; Data variables
(define-data-var next-facility-id uint u1)
(define-data-var next-contribution-id uint u1)
(define-data-var next-batch-id uint u1)
(define-data-var total-token-supply uint u0)
(define-data-var base-reward-rate uint u10) ;; 10 tokens per kg

;; Register new composting facility
(define-public (register-facility (name (string-ascii 64)) (location (string-ascii 128)) (capacity uint) (reward-rate uint))
  (let
    (
      (facility-id (var-get next-facility-id))
    )
    (asserts! (> capacity u0) err-invalid-amount)
    (asserts! (> reward-rate u0) err-invalid-amount)
    (map-set facilities
      { facility-id: facility-id }
      {
        owner: tx-sender,
        name: name,
        location: location,
        capacity: capacity,
        current-load: u0,
        reward-rate: reward-rate,
        is-active: true,
        total-processed: u0
      }
    )
    (var-set next-facility-id (+ facility-id u1))
    (ok facility-id)
  )
)

;; Register user profile
(define-public (register-user)
  (let
    (
      (existing-profile (map-get? user-profiles { user: tx-sender }))
    )
    (asserts! (is-none existing-profile) err-already-exists)
    (map-set user-profiles
      { user: tx-sender }
      {
        total-contributions: u0,
        total-rewards: u0,
        reputation-score: u100,
        is-verified: false
      }
    )
    (ok true)
  )
)

;; Submit organic waste contribution
(define-public (submit-waste (facility-id uint) (waste-type (string-ascii 32)) (weight-kg uint))
  (let
    (
      (contribution-id (var-get next-contribution-id))
      (facility (unwrap! (map-get? facilities { facility-id: facility-id }) err-not-found))
      (user-profile (default-to 
        { total-contributions: u0, total-rewards: u0, reputation-score: u100, is-verified: false }
        (map-get? user-profiles { user: tx-sender })
      ))
      (reward-amount (* weight-kg (get reward-rate facility)))
    )
    (asserts! (> weight-kg u0) err-invalid-amount)
    (asserts! (get is-active facility) err-facility-inactive)
    (asserts! (<= (+ (get current-load facility) weight-kg) (get capacity facility)) err-invalid-amount)
    
    ;; Record contribution
    (map-set waste-contributions
      { contribution-id: contribution-id }
      {
        contributor: tx-sender,
        facility-id: facility-id,
        waste-type: waste-type,
        weight-kg: weight-kg,
        timestamp: block-height,
        processed: false,
        reward-amount: reward-amount
      }
    )
    
    ;; Update facility load
    (map-set facilities
      { facility-id: facility-id }
      (merge facility { current-load: (+ (get current-load facility) weight-kg) })
    )
    
    ;; Update user profile
    (map-set user-profiles
      { user: tx-sender }
      (merge user-profile 
        { 
          total-contributions: (+ (get total-contributions user-profile) weight-kg),
          reputation-score: (+ (get reputation-score user-profile) u1)
        }
      )
    )
    
    (var-set next-contribution-id (+ contribution-id u1))
    (ok contribution-id)
  )
)

;; Process waste batch (facility owner only)
(define-public (process-batch (facility-id uint) (contribution-ids (list 20 uint)))
  (let
    (
      (facility (unwrap! (map-get? facilities { facility-id: facility-id }) err-not-found))
      (batch-id (var-get next-batch-id))
    )
    (asserts! (is-eq tx-sender (get owner facility)) err-unauthorized)
    (asserts! (get is-active facility) err-facility-inactive)
    
    ;; Process contributions and mint rewards
    (match (fold process-single-contribution contribution-ids (ok { total-weight: u0, total-rewards: u0 }))
      success (let
        (
          (batch-data (ok success))
          (total-weight (get total-weight success))
          (total-rewards (get total-rewards success))
        )
        ;; Create processing batch
        (map-set processing-batches
          { batch-id: batch-id }
          {
            facility-id: facility-id,
            total-weight: total-weight,
            start-time: block-height,
            estimated-completion: (+ block-height u144), ;; ~24 hours
            status: "processing",
            participants: (len contribution-ids)
          }
        )
        
        ;; Update facility stats
        (map-set facilities
          { facility-id: facility-id }
          (merge facility 
            { 
              current-load: (- (get current-load facility) total-weight),
              total-processed: (+ (get total-processed facility) total-weight)
            }
          )
        )
        
        ;; Mint total rewards
        (try! (ft-mint? compost-token total-rewards contract-owner))
        (var-set total-token-supply (+ (var-get total-token-supply) total-rewards))
        (var-set next-batch-id (+ batch-id u1))
        
        (ok batch-id)
      )
      error (err error)
    )
  )
)

;; Helper function to process single contribution
(define-private (process-single-contribution (contribution-id uint) (result (response { total-weight: uint, total-rewards: uint } uint)))
  (match result
    success (let
      (
        (contribution (unwrap! (map-get? waste-contributions { contribution-id: contribution-id }) (err u999)))
        (reward-amount (get reward-amount contribution))
      )
      (asserts! (not (get processed contribution)) (err u998))
      
      ;; Mark as processed
      (map-set waste-contributions
        { contribution-id: contribution-id }
        (merge contribution { processed: true })
      )
      
      ;; Transfer rewards to contributor
      (try! (ft-transfer? compost-token reward-amount contract-owner (get contributor contribution)))
      
      ;; Update user rewards
      (let
        (
          (user-profile (unwrap! (map-get? user-profiles { user: (get contributor contribution) }) (err u997)))
        )
        (map-set user-profiles
          { user: (get contributor contribution) }
          (merge user-profile { total-rewards: (+ (get total-rewards user-profile) reward-amount) })
        )
      )
      
      (ok {
        total-weight: (+ (get total-weight success) (get weight-kg contribution)),
        total-rewards: (+ (get total-rewards success) reward-amount)
      })
    )
    error (err error)
  )
)

;; Complete processing batch
(define-public (complete-batch (batch-id uint))
  (let
    (
      (batch (unwrap! (map-get? processing-batches { batch-id: batch-id }) err-not-found))
      (facility (unwrap! (map-get? facilities { facility-id: (get facility-id batch) }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner facility)) err-unauthorized)
    (asserts! (>= block-height (get estimated-completion batch)) err-invalid-amount)
    
    (map-set processing-batches
      { batch-id: batch-id }
      (merge batch { status: "completed" })
    )
    
    (ok true)
  )
)

;; Verify user (owner only)
(define-public (verify-user (user principal))
  (let
    (
      (user-profile (unwrap! (map-get? user-profiles { user: user }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set user-profiles
      { user: user }
      (merge user-profile { is-verified: true, reputation-score: (+ (get reputation-score user-profile) u50) })
    )
    
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-facility (facility-id uint))
  (map-get? facilities { facility-id: facility-id })
)

(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles { user: user })
)

(define-read-only (get-contribution (contribution-id uint))
  (map-get? waste-contributions { contribution-id: contribution-id })
)

(define-read-only (get-batch (batch-id uint))
  (map-get? processing-batches { batch-id: batch-id })
)

(define-read-only (get-token-balance (user principal))
  (ft-get-balance compost-token user)
)

(define-read-only (get-total-supply)
  (var-get total-token-supply)
)

;; Initialize contract
(begin
  (try! (ft-mint? compost-token u1000000 contract-owner)) ;; Initial supply for testing
  (var-set total-token-supply u1000000)
)