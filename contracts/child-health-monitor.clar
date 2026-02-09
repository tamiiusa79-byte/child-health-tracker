;; title: child-health-monitor
;; version: 1.0.0
;; summary: Blockchain-based child health monitoring system for vaccinations and growth milestones
;; description: Enables healthcare providers to register children, track vaccinations, record growth measurements,
;;              and log developmental milestones with immutable on-chain verification.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-unauthorized (err u101))
(define-constant err-not-found (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-not-active (err u105))
(define-constant err-invalid-provider (err u106))
(define-constant err-invalid-date (err u107))
(define-constant err-invalid-measurements (err u108))

;; data vars
(define-data-var child-id-nonce uint u0)
(define-data-var vaccination-id-nonce uint u0)
(define-data-var growth-id-nonce uint u0)
(define-data-var milestone-id-nonce uint u0)
(define-data-var provider-id-nonce uint u0)

;; data maps
(define-map children
  { child-id: uint }
  {
    birth-date: uint,
    parent: principal,
    registered-provider: principal,
    registration-date: uint,
    is-active: bool
  }
)

(define-map child-by-parent
  { parent: principal, index: uint }
  { child-id: uint }
)

(define-map parent-child-count
  { parent: principal }
  { count: uint }
)

(define-map vaccinations
  { vaccination-id: uint }
  {
    child-id: uint,
    vaccine-name: (string-ascii 50),
    vaccine-type: (string-ascii 30),
    dose-number: uint,
    administration-date: uint,
    administered-by: principal,
    verified: bool,
    notes: (string-ascii 200)
  }
)

(define-map child-vaccination-count
  { child-id: uint }
  { count: uint }
)

(define-map child-vaccinations
  { child-id: uint, index: uint }
  { vaccination-id: uint }
)

(define-map growth-records
  { growth-id: uint }
  {
    child-id: uint,
    measurement-date: uint,
    height-cm: uint,
    weight-kg: uint,
    head-circumference-cm: uint,
    growth-percentile: uint,
    recorded-by: principal,
    notes: (string-ascii 150)
  }
)

(define-map child-growth-count
  { child-id: uint }
  { count: uint }
)

(define-map child-growth-records
  { child-id: uint, index: uint }
  { growth-id: uint }
)

(define-map milestones
  { milestone-id: uint }
  {
    child-id: uint,
    milestone-date: uint,
    category: (string-ascii 30),
    description: (string-ascii 200),
    age-months: uint,
    verified-by: principal,
    achievement-level: (string-ascii 20)
  }
)

(define-map child-milestone-count
  { child-id: uint }
  { count: uint }
)

(define-map child-milestones
  { child-id: uint, index: uint }
  { milestone-id: uint }
)

(define-map healthcare-providers
  { provider: principal }
  {
    provider-id: uint,
    license-number: (string-ascii 50),
    specialty: (string-ascii 50),
    registration-date: uint,
    is-active: bool,
    verified: bool
  }
)

(define-map provider-stats
  { provider: principal }
  {
    total-children: uint,
    total-vaccinations: uint,
    total-checkups: uint
  }
)

;; private functions
(define-private (get-next-child-id)
  (let ((current-id (var-get child-id-nonce)))
    (var-set child-id-nonce (+ current-id u1))
    current-id
  )
)

(define-private (get-next-vaccination-id)
  (let ((current-id (var-get vaccination-id-nonce)))
    (var-set vaccination-id-nonce (+ current-id u1))
    current-id
  )
)

(define-private (get-next-growth-id)
  (let ((current-id (var-get growth-id-nonce)))
    (var-set growth-id-nonce (+ current-id u1))
    current-id
  )
)

(define-private (get-next-milestone-id)
  (let ((current-id (var-get milestone-id-nonce)))
    (var-set milestone-id-nonce (+ current-id u1))
    current-id
  )
)

(define-private (get-next-provider-id)
  (let ((current-id (var-get provider-id-nonce)))
    (var-set provider-id-nonce (+ current-id u1))
    current-id
  )
)

(define-private (increment-parent-child-count (parent principal))
  (let (
    (current-count (default-to u0 (get count (map-get? parent-child-count { parent: parent }))))
  )
    (map-set parent-child-count { parent: parent } { count: (+ current-count u1) })
    current-count
  )
)

(define-private (increment-child-vaccination-count (child-id uint))
  (let (
    (current-count (default-to u0 (get count (map-get? child-vaccination-count { child-id: child-id }))))
  )
    (map-set child-vaccination-count { child-id: child-id } { count: (+ current-count u1) })
    current-count
  )
)

(define-private (increment-child-growth-count (child-id uint))
  (let (
    (current-count (default-to u0 (get count (map-get? child-growth-count { child-id: child-id }))))
  )
    (map-set child-growth-count { child-id: child-id } { count: (+ current-count u1) })
    current-count
  )
)

(define-private (increment-child-milestone-count (child-id uint))
  (let (
    (current-count (default-to u0 (get count (map-get? child-milestone-count { child-id: child-id }))))
  )
    (map-set child-milestone-count { child-id: child-id } { count: (+ current-count u1) })
    current-count
  )
)

(define-private (update-provider-stats (provider principal) (stat-type (string-ascii 20)))
  (let (
    (current-stats (default-to 
      { total-children: u0, total-vaccinations: u0, total-checkups: u0 }
      (map-get? provider-stats { provider: provider })
    ))
  )
    (if (is-eq stat-type "child")
      (map-set provider-stats { provider: provider }
        (merge current-stats { total-children: (+ (get total-children current-stats) u1) })
      )
      (if (is-eq stat-type "vaccination")
        (map-set provider-stats { provider: provider }
          (merge current-stats { total-vaccinations: (+ (get total-vaccinations current-stats) u1) })
        )
        (map-set provider-stats { provider: provider }
          (merge current-stats { total-checkups: (+ (get total-checkups current-stats) u1) })
        )
      )
    )
  )
)

;; public functions
(define-public (register-provider (license-number (string-ascii 50)) (specialty (string-ascii 50)))
  (let (
    (provider-id (get-next-provider-id))
  )
    (asserts! (is-none (map-get? healthcare-providers { provider: tx-sender })) err-already-exists)
    (map-set healthcare-providers
      { provider: tx-sender }
      {
        provider-id: provider-id,
        license-number: license-number,
        specialty: specialty,
        registration-date: stacks-block-height,
        is-active: true,
        verified: false
      }
    )
    (ok provider-id)
  )
)

(define-public (verify-provider (provider principal))
  (let (
    (provider-data (unwrap! (map-get? healthcare-providers { provider: provider }) err-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set healthcare-providers
      { provider: provider }
      (merge provider-data { verified: true })
    )
    (ok true)
  )
)

(define-public (register-child (birth-date uint) (parent principal))
  (let (
    (child-id (get-next-child-id))
    (provider-data (unwrap! (map-get? healthcare-providers { provider: tx-sender }) err-invalid-provider))
    (parent-index (increment-parent-child-count parent))
  )
    (asserts! (get is-active provider-data) err-not-active)
    (asserts! (<= birth-date stacks-block-height) err-invalid-date)
    (map-set children
      { child-id: child-id }
      {
        birth-date: birth-date,
        parent: parent,
        registered-provider: tx-sender,
        registration-date: stacks-block-height,
        is-active: true
      }
    )
    (map-set child-by-parent
      { parent: parent, index: parent-index }
      { child-id: child-id }
    )
    (update-provider-stats tx-sender "child")
    (ok child-id)
  )
)

(define-public (add-vaccination 
  (child-id uint)
  (vaccine-name (string-ascii 50))
  (vaccine-type (string-ascii 30))
  (dose-number uint)
  (administration-date uint)
  (notes (string-ascii 200))
)
  (let (
    (vaccination-id (get-next-vaccination-id))
    (child-data (unwrap! (map-get? children { child-id: child-id }) err-not-found))
    (provider-data (unwrap! (map-get? healthcare-providers { provider: tx-sender }) err-invalid-provider))
    (vacc-index (increment-child-vaccination-count child-id))
  )
    (asserts! (get is-active child-data) err-not-active)
    (asserts! (get is-active provider-data) err-not-active)
    (asserts! (<= administration-date stacks-block-height) err-invalid-date)
    (asserts! (>= administration-date (get birth-date child-data)) err-invalid-date)
    (asserts! (> dose-number u0) err-invalid-input)
    (map-set vaccinations
      { vaccination-id: vaccination-id }
      {
        child-id: child-id,
        vaccine-name: vaccine-name,
        vaccine-type: vaccine-type,
        dose-number: dose-number,
        administration-date: administration-date,
        administered-by: tx-sender,
        verified: true,
        notes: notes
      }
    )
    (map-set child-vaccinations
      { child-id: child-id, index: vacc-index }
      { vaccination-id: vaccination-id }
    )
    (update-provider-stats tx-sender "vaccination")
    (ok vaccination-id)
  )
)

(define-public (record-growth
  (child-id uint)
  (measurement-date uint)
  (height-cm uint)
  (weight-kg uint)
  (head-circumference-cm uint)
  (growth-percentile uint)
  (notes (string-ascii 150))
)
  (let (
    (growth-id (get-next-growth-id))
    (child-data (unwrap! (map-get? children { child-id: child-id }) err-not-found))
    (provider-data (unwrap! (map-get? healthcare-providers { provider: tx-sender }) err-invalid-provider))
    (growth-index (increment-child-growth-count child-id))
  )
    (asserts! (get is-active child-data) err-not-active)
    (asserts! (get is-active provider-data) err-not-active)
    (asserts! (<= measurement-date stacks-block-height) err-invalid-date)
    (asserts! (>= measurement-date (get birth-date child-data)) err-invalid-date)
    (asserts! (and (> height-cm u0) (> weight-kg u0)) err-invalid-measurements)
    (asserts! (<= growth-percentile u100) err-invalid-input)
    (map-set growth-records
      { growth-id: growth-id }
      {
        child-id: child-id,
        measurement-date: measurement-date,
        height-cm: height-cm,
        weight-kg: weight-kg,
        head-circumference-cm: head-circumference-cm,
        growth-percentile: growth-percentile,
        recorded-by: tx-sender,
        notes: notes
      }
    )
    (map-set child-growth-records
      { child-id: child-id, index: growth-index }
      { growth-id: growth-id }
    )
    (update-provider-stats tx-sender "checkup")
    (ok growth-id)
  )
)

(define-public (log-milestone
  (child-id uint)
  (milestone-date uint)
  (category (string-ascii 30))
  (description (string-ascii 200))
  (age-months uint)
  (achievement-level (string-ascii 20))
)
  (let (
    (milestone-id (get-next-milestone-id))
    (child-data (unwrap! (map-get? children { child-id: child-id }) err-not-found))
    (provider-data (unwrap! (map-get? healthcare-providers { provider: tx-sender }) err-invalid-provider))
    (milestone-index (increment-child-milestone-count child-id))
  )
    (asserts! (get is-active child-data) err-not-active)
    (asserts! (get is-active provider-data) err-not-active)
    (asserts! (<= milestone-date stacks-block-height) err-invalid-date)
    (asserts! (>= milestone-date (get birth-date child-data)) err-invalid-date)
    (map-set milestones
      { milestone-id: milestone-id }
      {
        child-id: child-id,
        milestone-date: milestone-date,
        category: category,
        description: description,
        age-months: age-months,
        verified-by: tx-sender,
        achievement-level: achievement-level
      }
    )
    (map-set child-milestones
      { child-id: child-id, index: milestone-index }
      { milestone-id: milestone-id }
    )
    (ok milestone-id)
  )
)

(define-public (transfer-guardianship (child-id uint) (new-parent principal))
  (let (
    (child-data (unwrap! (map-get? children { child-id: child-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get parent child-data)) err-unauthorized)
    (asserts! (get is-active child-data) err-not-active)
    (map-set children
      { child-id: child-id }
      (merge child-data { parent: new-parent })
    )
    (ok true)
  )
)

(define-public (deactivate-child (child-id uint))
  (let (
    (child-data (unwrap! (map-get? children { child-id: child-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get parent child-data)) err-unauthorized)
    (map-set children
      { child-id: child-id }
      (merge child-data { is-active: false })
    )
    (ok true)
  )
)

(define-public (reactivate-child (child-id uint))
  (let (
    (child-data (unwrap! (map-get? children { child-id: child-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get parent child-data)) err-unauthorized)
    (map-set children
      { child-id: child-id }
      (merge child-data { is-active: true })
    )
    (ok true)
  )
)

;; read only functions
(define-read-only (get-child-profile (child-id uint))
  (ok (unwrap! (map-get? children { child-id: child-id }) err-not-found))
)

(define-read-only (get-provider-info (provider principal))
  (ok (unwrap! (map-get? healthcare-providers { provider: provider }) err-not-found))
)

(define-read-only (get-vaccination (vaccination-id uint))
  (ok (unwrap! (map-get? vaccinations { vaccination-id: vaccination-id }) err-not-found))
)

(define-read-only (get-growth-record (growth-id uint))
  (ok (unwrap! (map-get? growth-records { growth-id: growth-id }) err-not-found))
)

(define-read-only (get-milestone (milestone-id uint))
  (ok (unwrap! (map-get? milestones { milestone-id: milestone-id }) err-not-found))
)

(define-read-only (get-child-vaccination-count (child-id uint))
  (ok (default-to u0 (get count (map-get? child-vaccination-count { child-id: child-id }))))
)

(define-read-only (get-child-growth-count (child-id uint))
  (ok (default-to u0 (get count (map-get? child-growth-count { child-id: child-id }))))
)

(define-read-only (get-child-milestone-count (child-id uint))
  (ok (default-to u0 (get count (map-get? child-milestone-count { child-id: child-id }))))
)

(define-read-only (get-parent-child-count (parent principal))
  (ok (default-to u0 (get count (map-get? parent-child-count { parent: parent }))))
)

(define-read-only (get-child-by-parent-index (parent principal) (index uint))
  (ok (unwrap! (map-get? child-by-parent { parent: parent, index: index }) err-not-found))
)

(define-read-only (get-child-vaccination-by-index (child-id uint) (index uint))
  (ok (unwrap! (map-get? child-vaccinations { child-id: child-id, index: index }) err-not-found))
)

(define-read-only (get-child-growth-by-index (child-id uint) (index uint))
  (ok (unwrap! (map-get? child-growth-records { child-id: child-id, index: index }) err-not-found))
)

(define-read-only (get-child-milestone-by-index (child-id uint) (index uint))
  (ok (unwrap! (map-get? child-milestones { child-id: child-id, index: index }) err-not-found))
)

(define-read-only (get-provider-stats (provider principal))
  (ok (default-to 
    { total-children: u0, total-vaccinations: u0, total-checkups: u0 }
    (map-get? provider-stats { provider: provider })
  ))
)

(define-read-only (get-contract-stats)
  (ok {
    total-children: (var-get child-id-nonce),
    total-vaccinations: (var-get vaccination-id-nonce),
    total-growth-records: (var-get growth-id-nonce),
    total-milestones: (var-get milestone-id-nonce),
    total-providers: (var-get provider-id-nonce)
  })
)

