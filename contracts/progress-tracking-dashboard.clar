;; Smart Rehearsal Analytics Platform - Progress Tracking Dashboard
;; This contract maintains historical performance data and generates improvement insights

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_INVALID_INPUT (err u102))
(define-constant ERR_ALREADY_EXISTS (err u103))

;; Data types

;; Ensemble structure
(define-map ensembles
  { ensemble-id: uint }
  {
    name: (string-ascii 100),
    owner: principal,
    member-count: uint,
    creation-time: uint,
    description: (string-utf8 500)
  }
)

;; Ensemble member structure
(define-map ensemble-members
  { ensemble-id: uint, member-id: uint }
  {
    name: (string-ascii 100),
    principal: principal,
    instrument: (string-ascii 50),
    section: (string-ascii 50),
    join-time: uint
  }
)

;; Rehearsal session structure
(define-map rehearsal-sessions
  { session-id: uint }
  {
    ensemble-id: uint,
    title: (string-ascii 100),
    timestamp: uint,
    duration-minutes: uint,
    recording-id: (optional uint),
    notes: (string-utf8 1000)
  }
)

;; Performance metrics tracked over time
(define-map performance-metrics
  { session-id: uint, metric-type: (string-ascii 50) }
  {
    value: int,
    previous-value: (optional int),
    change: int,
    notes: (string-utf8 500)
  }
)

;; Practice assignments
(define-map practice-assignments
  { assignment-id: uint }
  {
    ensemble-id: uint,
    member-id: (optional uint),
    section: (optional (string-ascii 50)),
    description: (string-utf8 1000),
    created-at: uint,
    due-by: uint,
    priority: uint,
    status: (string-ascii 20) ;; "pending", "in-progress", "completed"
  }
)

;; Reference recordings for comparison
(define-map reference-recordings
  { reference-id: uint }
  {
    ensemble-id: uint,
    title: (string-ascii 100),
    artist: (string-ascii 100),
    url: (string-ascii 255),
    notes: (string-utf8 500),
    added-at: uint
  }
)

;; Rehearsal goals
(define-map rehearsal-goals
  { goal-id: uint }
  {
    ensemble-id: uint,
    title: (string-ascii 100),
    description: (string-utf8 500),
    target-date: uint,
    created-at: uint,
    status: (string-ascii 20), ;; "pending", "in-progress", "completed"
    priority: uint,
    metrics: (list 5 (string-ascii 50))
  }
)

;; Variables to track the latest IDs
(define-data-var last-ensemble-id uint u0)
(define-data-var last-member-id uint u0)
(define-data-var last-session-id uint u0)
(define-data-var last-assignment-id uint u0)
(define-data-var last-reference-id uint u0)
(define-data-var last-goal-id uint u0)

;; Public functions

;; Create a new ensemble
(define-public (create-ensemble
                (name (string-ascii 100))
                (member-count uint)
                (description (string-utf8 500)))
  (let ((new-id (+ (var-get last-ensemble-id) u1)))
    (begin
      (map-set ensembles
        { ensemble-id: new-id }
        {
          name: name,
          owner: tx-sender,
          member-count: member-count,
          creation-time: u0,
          description: description
        }
      )
      (var-set last-ensemble-id new-id)
      (ok new-id)
    )
  )
)

;; Add a member to an ensemble
(define-public (add-ensemble-member
                (ensemble-id uint)
                (name (string-ascii 100))
                (member-principal principal)
                (instrument (string-ascii 50))
                (section (string-ascii 50)))
  (let ((ensemble (map-get? ensembles { ensemble-id: ensemble-id }))
        (new-id (+ (var-get last-member-id) u1)))
    (match ensemble
      ensemble-data
      (if (is-eq tx-sender (get owner ensemble-data))
        (begin
          (map-set ensemble-members
            { ensemble-id: ensemble-id, member-id: new-id }
            {
              name: name,
              principal: member-principal,
              instrument: instrument,
              section: section,
              join-time: u0
            }
          )
          (var-set last-member-id new-id)
          (ok new-id)
        )
        ERR_UNAUTHORIZED
      )
      ERR_NOT_FOUND
    )
  )
)

;; Create a new rehearsal session
(define-public (create-rehearsal-session
                (ensemble-id uint)
                (title (string-ascii 100))
                (duration-minutes uint)
                (recording-id (optional uint))
                (notes (string-utf8 1000)))
  (let ((ensemble (map-get? ensembles { ensemble-id: ensemble-id }))
        (new-id (+ (var-get last-session-id) u1)))
    (match ensemble
      ensemble-data
      (if (is-eq tx-sender (get owner ensemble-data))
        (begin
          (map-set rehearsal-sessions
            { session-id: new-id }
            {
              ensemble-id: ensemble-id,
              title: title,
              timestamp: u0,
              duration-minutes: duration-minutes,
              recording-id: recording-id,
              notes: notes
            }
          )
          (var-set last-session-id new-id)
          (ok new-id)
        )
        ERR_UNAUTHORIZED
      )
      ERR_NOT_FOUND
    )
  )
)

;; Record a performance metric for a session
(define-public (record-performance-metric
                (session-id uint)
                (metric-type (string-ascii 50))
                (value int)
                (previous-value (optional int))
                (notes (string-utf8 500)))
  (let ((session (map-get? rehearsal-sessions { session-id: session-id })))
    (match session
      session-data
      (let ((ensemble-id (get ensemble-id session-data))
            (ensemble (map-get? ensembles { ensemble-id: ensemble-id })))
        (match ensemble
          ensemble-data
          (if (is-eq tx-sender (get owner ensemble-data))
            (let ((change (match previous-value
                            prev (- value prev)
                            0)))
              (begin
                (map-set performance-metrics
                  { session-id: session-id, metric-type: metric-type }
                  {
                    value: value,
                    previous-value: previous-value,
                    change: change,
                    notes: notes
                  }
                )
                (ok true)
              )
            )
            ERR_UNAUTHORIZED
          )
          ERR_NOT_FOUND
        )
      )
      ERR_NOT_FOUND
    )
  )
)

;; Create a practice assignment
(define-public (create-practice-assignment
                (ensemble-id uint)
                (member-id (optional uint))
                (section (optional (string-ascii 50)))
                (description (string-utf8 1000))
                (due-by uint)
                (priority uint))
  (let ((ensemble (map-get? ensembles { ensemble-id: ensemble-id }))
        (new-id (+ (var-get last-assignment-id) u1)))
    (match ensemble
      ensemble-data
      (if (is-eq tx-sender (get owner ensemble-data))
        (begin
          (map-set practice-assignments
            { assignment-id: new-id }
            {
              ensemble-id: ensemble-id,
              member-id: member-id,
              section: section,
              description: description,
              created-at: u0,
              due-by: due-by,
              priority: priority,
              status: "pending"
            }
          )
          (var-set last-assignment-id new-id)
          (ok new-id)
        )
        ERR_UNAUTHORIZED
      )
      ERR_NOT_FOUND
    )
  )
)

;; Update practice assignment status
(define-public (update-assignment-status
                (assignment-id uint)
                (status (string-ascii 20)))
  (let ((assignment (map-get? practice-assignments { assignment-id: assignment-id })))
    (match assignment
      assignment-data
      (let ((ensemble-id (get ensemble-id assignment-data))
            (ensemble (map-get? ensembles { ensemble-id: ensemble-id })))
        (match ensemble
          ensemble-data
          (if (or 
                (is-eq tx-sender (get owner ensemble-data))
                (match (get member-id assignment-data)
                  member-id-val 
                  (let ((member (map-get? ensemble-members 
                                  { ensemble-id: ensemble-id, member-id: member-id-val })))
                    (match member
                      member-data (is-eq tx-sender (get principal member-data))
                      false
                    )
                  )
                  false
                )
              )
            (begin
              (map-set practice-assignments
                { assignment-id: assignment-id }
                (merge assignment-data { status: status })
              )
              (ok true)
            )
            ERR_UNAUTHORIZED
          )
          ERR_NOT_FOUND
        )
      )
      ERR_NOT_FOUND
    )
  )
)

;; Add a reference recording for comparison
(define-public (add-reference-recording
                (ensemble-id uint)
                (title (string-ascii 100))
                (artist (string-ascii 100))
                (url (string-ascii 255))
                (notes (string-utf8 500)))
  (let ((ensemble (map-get? ensembles { ensemble-id: ensemble-id }))
        (new-id (+ (var-get last-reference-id) u1)))
    (match ensemble
      ensemble-data
      (if (is-eq tx-sender (get owner ensemble-data))
        (begin
          (map-set reference-recordings
            { reference-id: new-id }
            {
              ensemble-id: ensemble-id,
              title: title,
              artist: artist,
              url: url,
              notes: notes,
              added-at: u0
            }
          )
          (var-set last-reference-id new-id)
          (ok new-id)
        )
        ERR_UNAUTHORIZED
      )
      ERR_NOT_FOUND
    )
  )
)

;; Create a rehearsal goal
(define-public (create-rehearsal-goal
                (ensemble-id uint)
                (title (string-ascii 100))
                (description (string-utf8 500))
                (target-date uint)
                (priority uint)
                (metrics (list 5 (string-ascii 50))))
  (let ((ensemble (map-get? ensembles { ensemble-id: ensemble-id }))
        (new-id (+ (var-get last-goal-id) u1)))
    (match ensemble
      ensemble-data
      (if (is-eq tx-sender (get owner ensemble-data))
        (begin
          (map-set rehearsal-goals
            { goal-id: new-id }
            {
              ensemble-id: ensemble-id,
              title: title,
              description: description,
              target-date: target-date,
              created-at: u0,
              status: "pending",
              priority: priority,
              metrics: metrics
            }
          )
          (var-set last-goal-id new-id)
          (ok new-id)
        )
        ERR_UNAUTHORIZED
      )
      ERR_NOT_FOUND
    )
  )
)

;; Update goal status
(define-public (update-goal-status
                (goal-id uint)
                (status (string-ascii 20)))
  (let ((goal (map-get? rehearsal-goals { goal-id: goal-id })))
    (match goal
      goal-data
      (let ((ensemble-id (get ensemble-id goal-data))
            (ensemble (map-get? ensembles { ensemble-id: ensemble-id })))
        (match ensemble
          ensemble-data
          (if (is-eq tx-sender (get owner ensemble-data))
            (begin
              (map-set rehearsal-goals
                { goal-id: goal-id }
                (merge goal-data { status: status })
              )
              (ok true)
            )
            ERR_UNAUTHORIZED
          )
          ERR_NOT_FOUND
        )
      )
      ERR_NOT_FOUND
    )
  )
)

;; Read-only functions

;; Get ensemble details
(define-read-only (get-ensemble (ensemble-id uint))
  (map-get? ensembles { ensemble-id: ensemble-id })
)

;; Get ensemble member details
(define-read-only (get-ensemble-member (ensemble-id uint) (member-id uint))
  (map-get? ensemble-members { ensemble-id: ensemble-id, member-id: member-id })
)

;; Get rehearsal session details
(define-read-only (get-rehearsal-session (session-id uint))
  (map-get? rehearsal-sessions { session-id: session-id })
)

;; Get performance metric for a session
(define-read-only (get-performance-metric (session-id uint) (metric-type (string-ascii 50)))
  (map-get? performance-metrics { session-id: session-id, metric-type: metric-type })
)

;; Get practice assignment
(define-read-only (get-practice-assignment (assignment-id uint))
  (map-get? practice-assignments { assignment-id: assignment-id })
)

;; Get reference recording
(define-read-only (get-reference-recording (reference-id uint))
  (map-get? reference-recordings { reference-id: reference-id })
)

;; Get rehearsal goal
(define-read-only (get-rehearsal-goal (goal-id uint))
  (map-get? rehearsal-goals { goal-id: goal-id })
)

;; Calculate progress between two sessions for a specific metric
(define-read-only (calculate-progress 
                    (session-id-1 uint)
                    (session-id-2 uint)
                    (metric-type (string-ascii 50)))
  (let ((metric-1 (map-get? performance-metrics { session-id: session-id-1, metric-type: metric-type }))
        (metric-2 (map-get? performance-metrics { session-id: session-id-2, metric-type: metric-type })))
    (if (and (is-some metric-1) (is-some metric-2))
      (let ((metric-1-data (unwrap! metric-1 ERR_NOT_FOUND))
            (metric-2-data (unwrap! metric-2 ERR_NOT_FOUND)))
        (ok (- (get value metric-2-data) (get value metric-1-data)))
      )
      ERR_NOT_FOUND
    )
  )
)
