;; Deadline Reality Diff Engine
;; Computes the delta between planned timelines and emotionally convenient estimates

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-deadline (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-excuse (err u104))
(define-constant err-unauthorized (err u105))

;; Data Variables
(define-data-var task-counter uint u0)
(define-data-var total-drift-hours uint u0)
(define-data-var total-adjustments uint u0)

;; Data Maps
(define-map tasks
  { task-id: uint }
  {
    creator: principal,
    title: (string-ascii 100),
    original-deadline: uint,
    current-deadline: uint,
    created-at: uint,
    adjustment-count: uint,
    total-drift: uint,
    status: (string-ascii 20)
  }
)

(define-map deadline-adjustments
  { task-id: uint, adjustment-id: uint }
  {
    previous-deadline: uint,
    new-deadline: uint,
    excuse: (string-ascii 200),
    excuse-score: uint,
    adjusted-at: uint,
    reality-coefficient: uint
  }
)

(define-map excuse-ratings
  { excuse-hash: (buff 32) }
  {
    total-uses: uint,
    average-drift: uint,
    credibility-score: uint
  }
)

(define-map task-owners
  { owner: principal, index: uint }
  { task-id: uint }
)

(define-map owner-task-counts
  { owner: principal }
  { count: uint }
)

;; Private Functions
(define-private (calculate-excuse-score (excuse (string-ascii 200)))
  (let
    (
      (excuse-length (len excuse))
      (base-score u50)
    )
    (if (> excuse-length u100)
      (+ base-score u30)
      (if (> excuse-length u50)
        (+ base-score u15)
        base-score
      )
    )
  )
)

(define-private (calculate-reality-coefficient (original uint) (adjusted uint))
  (let
    (
      (drift (if (> adjusted original) (- adjusted original) u0))
      (ratio (if (> original u0) (/ (* drift u100) original) u0))
    )
    ratio
  )
)

(define-private (update-excuse-rating (excuse (string-ascii 200)) (drift uint))
  (let
    (
      (excuse-hash (sha256 (unwrap-panic (to-consensus-buff? excuse))))
      (existing-rating (default-to 
        { total-uses: u0, average-drift: u0, credibility-score: u100 }
        (map-get? excuse-ratings { excuse-hash: excuse-hash })
      ))
      (new-total-uses (+ (get total-uses existing-rating) u1))
      (new-average-drift (/ (+ (* (get average-drift existing-rating) (get total-uses existing-rating)) drift) new-total-uses))
      (credibility-penalty (if (> new-average-drift u48) u10 u5))
      (new-credibility (if (> (get credibility-score existing-rating) credibility-penalty)
        (- (get credibility-score existing-rating) credibility-penalty)
        u0
      ))
    )
    (map-set excuse-ratings
      { excuse-hash: excuse-hash }
      {
        total-uses: new-total-uses,
        average-drift: new-average-drift,
        credibility-score: new-credibility
      }
    )
    true
  )
)

;; Public Functions
(define-public (create-task (title (string-ascii 100)) (deadline uint))
  (let
    (
      (new-task-id (+ (var-get task-counter) u1))
      (current-block stacks-block-height)
      (owner-count (default-to { count: u0 } (map-get? owner-task-counts { owner: tx-sender })))
    )
    (asserts! (> deadline current-block) err-invalid-deadline)
    (map-set tasks
      { task-id: new-task-id }
      {
        creator: tx-sender,
        title: title,
        original-deadline: deadline,
        current-deadline: deadline,
        created-at: current-block,
        adjustment-count: u0,
        total-drift: u0,
        status: "active"
      }
    )
    (map-set task-owners
      { owner: tx-sender, index: (get count owner-count) }
      { task-id: new-task-id }
    )
    (map-set owner-task-counts
      { owner: tx-sender }
      { count: (+ (get count owner-count) u1) }
    )
    (var-set task-counter new-task-id)
    (ok new-task-id)
  )
)

(define-public (adjust-deadline (task-id uint) (new-deadline uint) (excuse (string-ascii 200)))
  (let
    (
      (task (unwrap! (map-get? tasks { task-id: task-id }) err-not-found))
      (current-block stacks-block-height)
      (adjustment-id (get adjustment-count task))
      (current-deadline (get current-deadline task))
      (drift-hours (if (> new-deadline current-deadline) 
        (/ (- new-deadline current-deadline) u6)
        u0
      ))
      (excuse-score (calculate-excuse-score excuse))
      (reality-coeff (calculate-reality-coefficient current-deadline new-deadline))
    )
    (asserts! (is-eq tx-sender (get creator task)) err-unauthorized)
    (asserts! (> new-deadline current-block) err-invalid-deadline)
    (asserts! (> (len excuse) u10) err-invalid-excuse)
    (map-set deadline-adjustments
      { task-id: task-id, adjustment-id: adjustment-id }
      {
        previous-deadline: current-deadline,
        new-deadline: new-deadline,
        excuse: excuse,
        excuse-score: excuse-score,
        adjusted-at: current-block,
        reality-coefficient: reality-coeff
      }
    )
    (map-set tasks
      { task-id: task-id }
      (merge task {
        current-deadline: new-deadline,
        adjustment-count: (+ adjustment-id u1),
        total-drift: (+ (get total-drift task) drift-hours)
      })
    )
    (var-set total-drift-hours (+ (var-get total-drift-hours) drift-hours))
    (var-set total-adjustments (+ (var-get total-adjustments) u1))
    (update-excuse-rating excuse drift-hours)
    (ok true)
  )
)

(define-public (complete-task (task-id uint))
  (let
    (
      (task (unwrap! (map-get? tasks { task-id: task-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator task)) err-unauthorized)
    (map-set tasks
      { task-id: task-id }
      (merge task { status: "completed" })
    )
    (ok true)
  )
)

(define-public (abandon-task (task-id uint))
  (let
    (
      (task (unwrap! (map-get? tasks { task-id: task-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator task)) err-unauthorized)
    (map-set tasks
      { task-id: task-id }
      (merge task { status: "abandoned" })
    )
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-task (task-id uint))
  (map-get? tasks { task-id: task-id })
)

(define-read-only (get-deadline-adjustment (task-id uint) (adjustment-id uint))
  (map-get? deadline-adjustments { task-id: task-id, adjustment-id: adjustment-id })
)

(define-read-only (get-task-drift (task-id uint))
  (match (map-get? tasks { task-id: task-id })
    task (ok (get total-drift task))
    err-not-found
  )
)

(define-read-only (get-reality-coefficient (task-id uint))
  (match (map-get? tasks { task-id: task-id })
    task (ok (calculate-reality-coefficient 
      (get original-deadline task)
      (get current-deadline task)
    ))
    err-not-found
  )
)

(define-read-only (get-excuse-rating (excuse (string-ascii 200)))
  (let
    (
      (excuse-hash (sha256 (unwrap-panic (to-consensus-buff? excuse))))
    )
    (map-get? excuse-ratings { excuse-hash: excuse-hash })
  )
)

(define-read-only (get-owner-task-count (owner principal))
  (default-to { count: u0 } (map-get? owner-task-counts { owner: owner }))
)

(define-read-only (get-owner-task-by-index (owner principal) (index uint))
  (map-get? task-owners { owner: owner, index: index })
)

(define-read-only (get-total-stats)
  (ok {
    total-tasks: (var-get task-counter),
    total-drift-hours: (var-get total-drift-hours),
    total-adjustments: (var-get total-adjustments),
    average-drift: (if (> (var-get total-adjustments) u0)
      (/ (var-get total-drift-hours) (var-get total-adjustments))
      u0
    )
  })
)

(define-read-only (is-task-overdue (task-id uint))
  (match (map-get? tasks { task-id: task-id })
    task (ok (> stacks-block-height (get current-deadline task)))
    err-not-found
  )
)

;; title: deadline-reality-diff-engine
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

