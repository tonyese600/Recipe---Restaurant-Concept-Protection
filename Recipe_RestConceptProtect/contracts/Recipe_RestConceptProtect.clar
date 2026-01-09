;; Recipe & Restaurant Concept Protection Smart Contract
;; Protects intellectual property for culinary creations and restaurant concepts

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-insufficient-payment (err u105))
(define-constant err-license-expired (err u106))
(define-constant err-not-verified (err u107))

;; Registration fee in microSTX
(define-constant registration-fee u1000000) ;; 1 STX

;; Data Variables
(define-data-var next-recipe-id uint u1)
(define-data-var next-concept-id uint u1)
(define-data-var next-license-id uint u1)
(define-data-var platform-balance uint u0)

;; Data Maps

;; Recipe Registration
(define-map recipes
  { recipe-id: uint }
  {
    owner: principal,
    name: (string-ascii 100),
    description: (string-ascii 500),
    ingredients-hash: (buff 32),
    instructions-hash: (buff 32),
    category: (string-ascii 50),
    registration-tx: uint,
    is-public: bool,
    is-verified: bool,
    license-price: uint
  }
)

;; Restaurant Concept Registration
(define-map concepts
  { concept-id: uint }
  {
    owner: principal,
    name: (string-ascii 100),
    description: (string-ascii 500),
    concept-hash: (buff 32),
    business-model: (string-ascii 200),
    registration-tx: uint,
    is-public: bool,
    is-verified: bool,
    license-price: uint
  }
)

;; License Tracking
(define-map licenses
  { license-id: uint }
  {
    licensee: principal,
    licensor: principal,
    asset-type: (string-ascii 20),
    asset-id: uint,
    purchase-tx: uint,
    duration-blocks: uint,
    expiry-tx: uint,
    is-active: bool
  }
)

;; Owner's recipes and concepts tracking
(define-map owner-recipes
  { owner: principal, index: uint }
  { recipe-id: uint }
)

(define-map owner-recipe-count
  { owner: principal }
  { count: uint }
)

(define-map owner-concepts
  { owner: principal, index: uint }
  { concept-id: uint }
)

(define-map owner-concept-count
  { owner: principal }
  { count: uint }
)

;; Verification status for trusted verifiers
(define-map verifiers
  { verifier: principal }
  { is-active: bool }
)

;; Dispute tracking
(define-map disputes
  { dispute-id: uint }
  {
    claimant: principal,
    respondent: principal,
    asset-type: (string-ascii 20),
    asset-id: uint,
    reason: (string-ascii 500),
    status: (string-ascii 20),
    filed-tx: uint
  }
)

(define-data-var next-dispute-id uint u1)

;; Private Functions

(define-private (increment-recipe-id)
  (let ((current-id (var-get next-recipe-id)))
    (var-set next-recipe-id (+ current-id u1))
    current-id
  )
)

(define-private (increment-concept-id)
  (let ((current-id (var-get next-concept-id)))
    (var-set next-concept-id (+ current-id u1))
    current-id
  )
)

(define-private (increment-license-id)
  (let ((current-id (var-get next-license-id)))
    (var-set next-license-id (+ current-id u1))
    current-id
  )
)

(define-private (increment-dispute-id)
  (let ((current-id (var-get next-dispute-id)))
    (var-set next-dispute-id (+ current-id u1))
    current-id
  )
)

;; Public Functions

;; Register a new recipe
(define-public (register-recipe 
    (name (string-ascii 100))
    (description (string-ascii 500))
    (ingredients-hash (buff 32))
    (instructions-hash (buff 32))
    (category (string-ascii 50))
    (is-public bool)
    (license-price uint))
  (let
    (
      (recipe-id (increment-recipe-id))
      (owner-count (default-to u0 (get count (map-get? owner-recipe-count { owner: tx-sender }))))
    )
    ;; Transfer registration fee
    (try! (stx-transfer? registration-fee tx-sender contract-owner))
    
    ;; Store recipe
    (map-set recipes
      { recipe-id: recipe-id }
      {
        owner: tx-sender,
        name: name,
        description: description,
        ingredients-hash: ingredients-hash,
        instructions-hash: instructions-hash,
        category: category,
        registration-tx: stacks-block-height,
        is-public: is-public,
        is-verified: false,
        license-price: license-price
      }
    )
    
    ;; Track owner's recipes
    (map-set owner-recipes
      { owner: tx-sender, index: owner-count }
      { recipe-id: recipe-id }
    )
    
    (map-set owner-recipe-count
      { owner: tx-sender }
      { count: (+ owner-count u1) }
    )
    
    (ok recipe-id)
  )
)

;; Register a restaurant concept
(define-public (register-concept
    (name (string-ascii 100))
    (description (string-ascii 500))
    (concept-hash (buff 32))
    (business-model (string-ascii 200))
    (is-public bool)
    (license-price uint))
  (let
    (
      (concept-id (increment-concept-id))
      (owner-count (default-to u0 (get count (map-get? owner-concept-count { owner: tx-sender }))))
    )
    ;; Transfer registration fee
    (try! (stx-transfer? registration-fee tx-sender contract-owner))
    
    ;; Store concept
    (map-set concepts
      { concept-id: concept-id }
      {
        owner: tx-sender,
        name: name,
        description: description,
        concept-hash: concept-hash,
        business-model: business-model,
        registration-tx: stacks-block-height,
        is-public: is-public,
        is-verified: false,
        license-price: license-price
      }
    )
    
    ;; Track owner's concepts
    (map-set owner-concepts
      { owner: tx-sender, index: owner-count }
      { concept-id: concept-id }
    )
    
    (map-set owner-concept-count
      { owner: tx-sender }
      { count: (+ owner-count u1) }
    )
    
    (ok concept-id)
  )
)

;; Purchase license for a recipe
(define-public (purchase-recipe-license (recipe-id uint) (duration-blocks uint))
  (let
    (
      (recipe (unwrap! (map-get? recipes { recipe-id: recipe-id }) err-not-found))
      (license-id (increment-license-id))
      (license-price (get license-price recipe))
      (owner (get owner recipe))
    )
    ;; Check if recipe is available for licensing
    (asserts! (get is-public recipe) err-unauthorized)
    
    ;; Transfer license fee to recipe owner
    (try! (stx-transfer? license-price tx-sender owner))
    
    ;; Create license
    (map-set licenses
      { license-id: license-id }
      {
        licensee: tx-sender,
        licensor: owner,
        asset-type: "recipe",
        asset-id: recipe-id,
        purchase-tx: stacks-block-height,
        duration-blocks: duration-blocks,
        expiry-tx: (+ stacks-block-height duration-blocks),
        is-active: true
      }
    )
    
    (ok license-id)
  )
)

;; Purchase license for a concept
(define-public (purchase-concept-license (concept-id uint) (duration-blocks uint))
  (let
    (
      (concept (unwrap! (map-get? concepts { concept-id: concept-id }) err-not-found))
      (license-id (increment-license-id))
      (license-price (get license-price concept))
      (owner (get owner concept))
    )
    ;; Check if concept is available for licensing
    (asserts! (get is-public concept) err-unauthorized)
    
    ;; Transfer license fee to concept owner
    (try! (stx-transfer? license-price tx-sender owner))
    
    ;; Create license
    (map-set licenses
      { license-id: license-id }
      {
        licensee: tx-sender,
        licensor: owner,
        asset-type: "concept",
        asset-id: concept-id,
        purchase-tx: stacks-block-height,
        duration-blocks: duration-blocks,
        expiry-tx: (+ stacks-block-height duration-blocks),
        is-active: true
      }
    )
    
    (ok license-id)
  )
)

;; Verify a recipe (only by authorized verifiers)
(define-public (verify-recipe (recipe-id uint))
  (let
    (
      (recipe (unwrap! (map-get? recipes { recipe-id: recipe-id }) err-not-found))
      (verifier-status (unwrap! (map-get? verifiers { verifier: tx-sender }) err-unauthorized))
    )
    (asserts! (get is-active verifier-status) err-unauthorized)
    
    (map-set recipes
      { recipe-id: recipe-id }
      (merge recipe { is-verified: true })
    )
    
    (ok true)
  )
)

;; Verify a concept (only by authorized verifiers)
(define-public (verify-concept (concept-id uint))
  (let
    (
      (concept (unwrap! (map-get? concepts { concept-id: concept-id }) err-not-found))
      (verifier-status (unwrap! (map-get? verifiers { verifier: tx-sender }) err-unauthorized))
    )
    (asserts! (get is-active verifier-status) err-unauthorized)
    
    (map-set concepts
      { concept-id: concept-id }
      (merge concept { is-verified: true })
    )
    
    (ok true)
  )
)

;; File a dispute
(define-public (file-dispute
    (respondent principal)
    (asset-type (string-ascii 20))
    (asset-id uint)
    (reason (string-ascii 500)))
  (let
    (
      (dispute-id (increment-dispute-id))
    )
    (map-set disputes
      { dispute-id: dispute-id }
      {
        claimant: tx-sender,
        respondent: respondent,
        asset-type: asset-type,
        asset-id: asset-id,
        reason: reason,
        status: "pending",
        filed-tx: stacks-block-height
      }
    )
    
    (ok dispute-id)
  )
)

;; Update recipe visibility
(define-public (update-recipe-visibility (recipe-id uint) (is-public bool))
  (let
    (
      (recipe (unwrap! (map-get? recipes { recipe-id: recipe-id }) err-not-found))
    )
    (asserts! (is-eq (get owner recipe) tx-sender) err-unauthorized)
    
    (map-set recipes
      { recipe-id: recipe-id }
      (merge recipe { is-public: is-public })
    )
    
    (ok true)
  )
)

;; Update concept visibility
(define-public (update-concept-visibility (concept-id uint) (is-public bool))
  (let
    (
      (concept (unwrap! (map-get? concepts { concept-id: concept-id }) err-not-found))
    )
    (asserts! (is-eq (get owner concept) tx-sender) err-unauthorized)
    
    (map-set concepts
      { concept-id: concept-id }
      (merge concept { is-public: is-public })
    )
    
    (ok true)
  )
)

;; Admin: Add verifier
(define-public (add-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set verifiers
      { verifier: verifier }
      { is-active: true }
    )
    
    (ok true)
  )
)

;; Admin: Remove verifier
(define-public (remove-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set verifiers
      { verifier: verifier }
      { is-active: false }
    )
    
    (ok true)
  )
)

;; Admin: Resolve dispute
(define-public (resolve-dispute (dispute-id uint) (resolution (string-ascii 20)))
  (let
    (
      (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set disputes
      { dispute-id: dispute-id }
      (merge dispute { status: resolution })
    )
    
    (ok true)
  )
)

;; Read-only functions

(define-read-only (get-recipe (recipe-id uint))
  (map-get? recipes { recipe-id: recipe-id })
)

(define-read-only (get-concept (concept-id uint))
  (map-get? concepts { concept-id: concept-id })
)

(define-read-only (get-license (license-id uint))
  (map-get? licenses { license-id: license-id })
)

(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes { dispute-id: dispute-id })
)

(define-read-only (is-license-valid (license-id uint))
  (match (map-get? licenses { license-id: license-id })
    license (and 
              (get is-active license)
              (<= stacks-block-height (get expiry-tx license)))
    false
  )
)

(define-read-only (get-owner-recipe-count (owner principal))
  (default-to u0 (get count (map-get? owner-recipe-count { owner: owner })))
)

(define-read-only (get-owner-concept-count (owner principal))
  (default-to u0 (get count (map-get? owner-concept-count { owner: owner })))
)

(define-read-only (get-owner-recipe-at-index (owner principal) (index uint))
  (map-get? owner-recipes { owner: owner, index: index })
)

(define-read-only (get-owner-concept-at-index (owner principal) (index uint))
  (map-get? owner-concepts { owner: owner, index: index })
)

(define-read-only (is-verifier (verifier principal))
  (match (map-get? verifiers { verifier: verifier })
    status (get is-active status)
    false
  )
)