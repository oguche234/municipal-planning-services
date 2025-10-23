;; Municipal Planning Services System
;; Urban development platform for zoning, comprehensive planning, and public hearing coordination

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-status (err u104))

(define-map zoning-applications
  { application-id: uint }
  {
    parcel-id: (string-utf8 50),
    applicant: principal,
    current-zone: (string-ascii 20),
    requested-zone: (string-ascii 20),
    status: (string-ascii 20),
    submission-date: uint,
    planner: principal
  }
)

(define-map comprehensive-plans
  { plan-id: uint }
  {
    title: (string-utf8 200),
    municipality: (string-utf8 100),
    status: (string-ascii 20),
    adoption-date: uint,
    revision-date: uint,
    coordinator: principal
  }
)

(define-map public-hearings
  { hearing-id: uint }
  {
    topic: (string-utf8 200),
    related-application: uint,
    scheduled-date: uint,
    location: (string-utf8 150),
    status: (string-ascii 20),
    organizer: principal
  }
)

(define-map implementation-tasks
  { task-id: uint }
  {
    plan-id: uint,
    description: (string-utf8 300),
    assigned-to: principal,
    priority: (string-ascii 10),
    status: (string-ascii 20),
    deadline: uint
  }
)

(define-data-var application-nonce uint u0)
(define-data-var plan-nonce uint u0)
(define-data-var hearing-nonce uint u0)
(define-data-var task-nonce uint u0)

(define-read-only (get-zoning-application (application-id uint))
  (map-get? zoning-applications { application-id: application-id })
)

(define-read-only (get-comprehensive-plan (plan-id uint))
  (map-get? comprehensive-plans { plan-id: plan-id })
)

(define-read-only (get-public-hearing (hearing-id uint))
  (map-get? public-hearings { hearing-id: hearing-id })
)

(define-read-only (get-implementation-task (task-id uint))
  (map-get? implementation-tasks { task-id: task-id })
)

(define-public (submit-zoning-application
  (parcel-id (string-utf8 50))
  (current-zone (string-ascii 20))
  (requested-zone (string-ascii 20))
  (planner principal))
  (let
    ((application-id (+ (var-get application-nonce) u1)))
    (map-set zoning-applications
      { application-id: application-id }
      {
        parcel-id: parcel-id,
        applicant: tx-sender,
        current-zone: current-zone,
        requested-zone: requested-zone,
        status: "pending",
        submission-date: stacks-block-height,
        planner: planner
      }
    )
    (var-set application-nonce application-id)
    (ok application-id)
  )
)

(define-public (update-zoning-status (application-id uint) (new-status (string-ascii 20)))
  (let
    ((application (unwrap! (get-zoning-application application-id) err-not-found)))
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get planner application))) err-unauthorized)
    (map-set zoning-applications
      { application-id: application-id }
      (merge application { status: new-status })
    )
    (ok true)
  )
)

(define-public (create-comprehensive-plan
  (title (string-utf8 200))
  (municipality (string-utf8 100))
  (coordinator principal))
  (let
    ((plan-id (+ (var-get plan-nonce) u1)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set comprehensive-plans
      { plan-id: plan-id }
      {
        title: title,
        municipality: municipality,
        status: "draft",
        adoption-date: u0,
        revision-date: stacks-block-height,
        coordinator: coordinator
      }
    )
    (var-set plan-nonce plan-id)
    (ok plan-id)
  )
)

(define-public (update-plan-status (plan-id uint) (new-status (string-ascii 20)))
  (let
    ((plan (unwrap! (get-comprehensive-plan plan-id) err-not-found)))
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get coordinator plan))) err-unauthorized)
    (map-set comprehensive-plans
      { plan-id: plan-id }
      (merge plan { 
        status: new-status,
        adoption-date: (if (is-eq new-status "adopted") stacks-block-height (get adoption-date plan))
      })
    )
    (ok true)
  )
)

(define-public (schedule-public-hearing
  (topic (string-utf8 200))
  (related-application uint)
  (scheduled-date uint)
  (location (string-utf8 150)))
  (let
    ((hearing-id (+ (var-get hearing-nonce) u1)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set public-hearings
      { hearing-id: hearing-id }
      {
        topic: topic,
        related-application: related-application,
        scheduled-date: scheduled-date,
        location: location,
        status: "scheduled",
        organizer: tx-sender
      }
    )
    (var-set hearing-nonce hearing-id)
    (ok hearing-id)
  )
)

(define-public (update-hearing-status (hearing-id uint) (new-status (string-ascii 20)))
  (let
    ((hearing (unwrap! (get-public-hearing hearing-id) err-not-found)))
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get organizer hearing))) err-unauthorized)
    (map-set public-hearings
      { hearing-id: hearing-id }
      (merge hearing { status: new-status })
    )
    (ok true)
  )
)

(define-public (create-implementation-task
  (plan-id uint)
  (description (string-utf8 300))
  (assigned-to principal)
  (priority (string-ascii 10))
  (deadline uint))
  (let
    ((task-id (+ (var-get task-nonce) u1)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-some (get-comprehensive-plan plan-id)) err-not-found)
    (map-set implementation-tasks
      { task-id: task-id }
      {
        plan-id: plan-id,
        description: description,
        assigned-to: assigned-to,
        priority: priority,
        status: "pending",
        deadline: deadline
      }
    )
    (var-set task-nonce task-id)
    (ok task-id)
  )
)

(define-public (update-task-status (task-id uint) (new-status (string-ascii 20)))
  (let
    ((task (unwrap! (get-implementation-task task-id) err-not-found)))
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get assigned-to task))) err-unauthorized)
    (map-set implementation-tasks
      { task-id: task-id }
      (merge task { status: new-status })
    )
    (ok true)
  )
)

