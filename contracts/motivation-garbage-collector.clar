;; Motivation Garbage Collector
;; Periodically frees abandoned ambitions from memory after repeated context switching

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-collected (err u202))
(define-constant err-not-abandoned (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-invalid-motivation (err u205))

;; Thresholds
(define-constant abandonment-threshold u10)
(define-constant context-switch-limit u5)
(define-constant motivation-decay-rate u5)
(define-constant collection-cooldown u144)

;; Data Variables
(define-data-var task-counter uint u0)
(define-data-var total-collected uint u0)
(define-data-var total-context-switches uint u0)
(define-data-var global-motivation-score uint u100)

;; Data Maps
(define-map tracked-tasks
  { task-id: uint }
  {
    owner: principal,
    description: (string-ascii 150),
    initial-motivation: uint,
    current-motivation: uint,
    context-switch-count: uint,
    last-activity: uint,
    created-at: uint,
    is-collected: bool,
    collection-reason: (string-ascii 50)
  }
)

(define-map context-switches
  { task-id: uint, switch-id: uint }
  {
    distraction-type: (string-ascii 100),
    motivation-impact: uint,
    switched-at: uint,
    duration-estimate: uint
  }
)

(define-map distraction-stats
  { distraction-hash: (buff 32) }
  {
    occurrence-count: uint,
    average-impact: uint,
    total-time-wasted: uint
  }
)

(define-map user-profiles
  { user: principal }
  {
    total-tasks: uint,
    abandoned-tasks: uint,
    collected-tasks: uint,
    average-motivation: uint,
    procrastination-score: uint
  }
)

(define-map collection-history
  { collection-id: uint }
  {
    task-id: uint,
    collected-at: uint,
    final-motivation: uint,
    total-switches: uint,
    collector: principal
  }
)

;; Private Functions
(define-private (calculate-motivation-decay (initial uint) (switches uint))
  (let
    (
      (decay (* switches motivation-decay-rate))
      (decayed-motivation (if (> initial decay) (- initial decay) u0))
    )
    decayed-motivation
  )
)

(define-private (is-eligible-for-collection (task-id uint))
  (match (map-get? tracked-tasks { task-id: task-id })
    task
      (let
        (
          (blocks-inactive (- stacks-block-height (get last-activity task)))
          (motivation-low (< (get current-motivation task) u20))
          (too-many-switches (>= (get context-switch-count task) context-switch-limit))
        )
        (and
          (not (get is-collected task))
          (or
            (> blocks-inactive collection-cooldown)
            motivation-low
            too-many-switches
          )
        )
      )
    false
  )
)

(define-private (update-distraction-stats (distraction (string-ascii 100)) (impact uint) (duration uint))
  (let
    (
      (distraction-hash (sha256 (unwrap-panic (to-consensus-buff? distraction))))
      (existing-stats (default-to
        { occurrence-count: u0, average-impact: u0, total-time-wasted: u0 }
        (map-get? distraction-stats { distraction-hash: distraction-hash })
      ))
      (new-count (+ (get occurrence-count existing-stats) u1))
      (new-total-impact (+ (* (get average-impact existing-stats) (get occurrence-count existing-stats)) impact))
      (new-average-impact (/ new-total-impact new-count))
      (new-time-wasted (+ (get total-time-wasted existing-stats) duration))
    )
    (map-set distraction-stats
      { distraction-hash: distraction-hash }
      {
        occurrence-count: new-count,
        average-impact: new-average-impact,
        total-time-wasted: new-time-wasted
      }
    )
    true
  )
)

(define-private (update-user-profile (user principal) (task-collected bool))
  (let
    (
      (profile (default-to
        { total-tasks: u0, abandoned-tasks: u0, collected-tasks: u0, average-motivation: u100, procrastination-score: u0 }
        (map-get? user-profiles { user: user })
      ))
      (new-collected (if task-collected (+ (get collected-tasks profile) u1) (get collected-tasks profile)))
      (new-procrastination (if task-collected (+ (get procrastination-score profile) u5) (get procrastination-score profile)))
    )
    (map-set user-profiles
      { user: user }
      (merge profile {
        collected-tasks: new-collected,
        procrastination-score: new-procrastination
      })
    )
    true
  )
)

;; Public Functions
(define-public (register-task (description (string-ascii 150)) (initial-motivation uint))
  (let
    (
      (new-task-id (+ (var-get task-counter) u1))
      (current-block stacks-block-height)
    )
    (asserts! (and (>= initial-motivation u0) (<= initial-motivation u100)) err-invalid-motivation)
    (map-set tracked-tasks
      { task-id: new-task-id }
      {
        owner: tx-sender,
        description: description,
        initial-motivation: initial-motivation,
        current-motivation: initial-motivation,
        context-switch-count: u0,
        last-activity: current-block,
        created-at: current-block,
        is-collected: false,
        collection-reason: ""
      }
    )
    (var-set task-counter new-task-id)
    (let
      (
        (profile (default-to
          { total-tasks: u0, abandoned-tasks: u0, collected-tasks: u0, average-motivation: u100, procrastination-score: u0 }
          (map-get? user-profiles { user: tx-sender })
        ))
      )
      (map-set user-profiles
        { user: tx-sender }
        (merge profile { total-tasks: (+ (get total-tasks profile) u1) })
      )
    )
    (ok new-task-id)
  )
)

(define-public (log-context-switch (task-id uint) (distraction-type (string-ascii 100)) (duration-estimate uint))
  (let
    (
      (task (unwrap! (map-get? tracked-tasks { task-id: task-id }) err-not-found))
      (current-block stacks-block-height)
      (switch-id (get context-switch-count task))
      (calculated-impact (+ u5 (* switch-id u2)))
      (motivation-impact (if (< calculated-impact u15) calculated-impact u15))
      (new-motivation (calculate-motivation-decay (get current-motivation task) u1))
    )
    (asserts! (is-eq tx-sender (get owner task)) err-unauthorized)
    (asserts! (not (get is-collected task)) err-already-collected)
    (map-set context-switches
      { task-id: task-id, switch-id: switch-id }
      {
        distraction-type: distraction-type,
        motivation-impact: motivation-impact,
        switched-at: current-block,
        duration-estimate: duration-estimate
      }
    )
    (map-set tracked-tasks
      { task-id: task-id }
      (merge task {
        context-switch-count: (+ switch-id u1),
        current-motivation: new-motivation,
        last-activity: current-block
      })
    )
    (var-set total-context-switches (+ (var-get total-context-switches) u1))
    (update-distraction-stats distraction-type motivation-impact duration-estimate)
    (ok true)
  )
)

(define-public (collect-garbage (task-id uint) (reason (string-ascii 50)))
  (let
    (
      (task (unwrap! (map-get? tracked-tasks { task-id: task-id }) err-not-found))
      (eligible (is-eligible-for-collection task-id))
      (collection-id (var-get total-collected))
    )
    (asserts! (is-eq tx-sender (get owner task)) err-unauthorized)
    (asserts! eligible err-not-abandoned)
    (asserts! (not (get is-collected task)) err-already-collected)
    (map-set tracked-tasks
      { task-id: task-id }
      (merge task {
        is-collected: true,
        collection-reason: reason
      })
    )
    (map-set collection-history
      { collection-id: collection-id }
      {
        task-id: task-id,
        collected-at: stacks-block-height,
        final-motivation: (get current-motivation task),
        total-switches: (get context-switch-count task),
        collector: tx-sender
      }
    )
    (var-set total-collected (+ collection-id u1))
    (update-user-profile tx-sender true)
    (ok true)
  )
)

(define-public (revive-task (task-id uint) (new-motivation uint))
  (let
    (
      (task (unwrap! (map-get? tracked-tasks { task-id: task-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner task)) err-unauthorized)
    (asserts! (and (>= new-motivation u0) (<= new-motivation u100)) err-invalid-motivation)
    (map-set tracked-tasks
      { task-id: task-id }
      (merge task {
        current-motivation: new-motivation,
        last-activity: stacks-block-height,
        is-collected: false
      })
    )
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-task (task-id uint))
  (map-get? tracked-tasks { task-id: task-id })
)

(define-read-only (get-context-switch (task-id uint) (switch-id uint))
  (map-get? context-switches { task-id: task-id, switch-id: switch-id })
)

(define-read-only (is-abandoned (task-id uint))
  (ok (is-eligible-for-collection task-id))
)

(define-read-only (get-motivation-score (task-id uint))
  (match (map-get? tracked-tasks { task-id: task-id })
    task (ok (get current-motivation task))
    err-not-found
  )
)

(define-read-only (get-distraction-stats (distraction (string-ascii 100)))
  (let
    (
      (distraction-hash (sha256 (unwrap-panic (to-consensus-buff? distraction))))
    )
    (map-get? distraction-stats { distraction-hash: distraction-hash })
  )
)

(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles { user: user })
)

(define-read-only (get-collection-history (collection-id uint))
  (map-get? collection-history { collection-id: collection-id })
)

(define-read-only (get-global-stats)
  (ok {
    total-tasks: (var-get task-counter),
    total-collected: (var-get total-collected),
    total-context-switches: (var-get total-context-switches),
    global-motivation: (var-get global-motivation-score),
    collection-rate: (if (> (var-get task-counter) u0)
      (/ (* (var-get total-collected) u100) (var-get task-counter))
      u0
    )
  })
)

(define-read-only (calculate-procrastination-index (task-id uint))
  (match (map-get? tracked-tasks { task-id: task-id })
    task
      (let
        (
          (motivation-loss (- (get initial-motivation task) (get current-motivation task)))
          (switch-penalty (* (get context-switch-count task) u10))
          (index (+ motivation-loss switch-penalty))
        )
        (ok index)
      )
    err-not-found
  )
)

(define-read-only (get-abandonment-risk (task-id uint))
  (match (map-get? tracked-tasks { task-id: task-id })
    task
      (let
        (
          (blocks-inactive (- stacks-block-height (get last-activity task)))
          (motivation-factor (if (< (get current-motivation task) u30) u3 u1))
          (switch-factor (if (>= (get context-switch-count task) u3) u2 u1))
          (risk-score (* (* blocks-inactive motivation-factor) switch-factor))
        )
        (ok risk-score)
      )
    err-not-found
  )
)

;; title: motivation-garbage-collector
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

