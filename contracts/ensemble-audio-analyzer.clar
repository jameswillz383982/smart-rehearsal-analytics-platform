;; Smart Rehearsal Analytics Platform - Ensemble Audio Analyzer
;; This contract processes ensemble audio recordings to analyze performance metrics
;; including intonation, rhythm, balance, and blend.

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_INVALID_INPUT (err u102))
(define-constant ERR_ALREADY_EXISTS (err u103))

;; Data types

;; Recording structure
(define-map recordings
  { recording-id: uint }
  {
    owner: principal,
    timestamp: uint,
    title: (string-ascii 100),
    description: (string-utf8 500),
    duration-seconds: uint,
    channel-count: uint,
    metadata: (string-utf8 1000)
  }
)

;; Analysis metrics structure
(define-map analysis-metrics
  { recording-id: uint, metric-type: (string-ascii 50) }
  {
    value: int,
    confidence: uint,
    notes: (string-utf8 500)
  }
)

;; Problem areas identified in recordings
(define-map problem-areas
  { recording-id: uint, area-id: uint }
  {
    start-time: uint,
    end-time: uint,
    affected-channels: (list 10 uint),
    issue-type: (string-ascii 50),
    severity: uint, ;; 1-10 scale
    description: (string-utf8 500)
  }
)

;; Improvement recommendations
(define-map recommendations
  { recording-id: uint, recommendation-id: uint }
  {
    target-channels: (list 10 uint),
    issue-type: (string-ascii 50),
    description: (string-utf8 500),
    priority: uint ;; 1-10 scale
  }
)

;; Variables to track the latest IDs
(define-data-var last-recording-id uint u0)
(define-data-var last-area-id uint u0)
(define-data-var last-recommendation-id uint u0)

;; Functions

;; Register a new recording
(define-public (register-recording 
                (title (string-ascii 100))
                (description (string-utf8 500))
                (duration-seconds uint)
                (channel-count uint)
                (metadata (string-utf8 1000)))
  (let ((new-id (+ (var-get last-recording-id) u1)))
    (begin
      (map-set recordings
        { recording-id: new-id }
        {
          owner: tx-sender,
          timestamp: u0,
          title: title,
          description: description,
          duration-seconds: duration-seconds,
          channel-count: channel-count,
          metadata: metadata
        }
      )
      (var-set last-recording-id new-id)
      (ok new-id)
    )
  )
)

;; Add a metric analysis result
(define-public (add-analysis-metric 
                (recording-id uint)
                (metric-type (string-ascii 50))
                (value int)
                (confidence uint)
                (notes (string-utf8 500)))
  (let ((recording (map-get? recordings { recording-id: recording-id })))
    (match recording
      recording-data
      (if (is-eq tx-sender (get owner recording-data))
        (begin
          (map-set analysis-metrics
            { recording-id: recording-id, metric-type: metric-type }
            {
              value: value,
              confidence: confidence,
              notes: notes
            }
          )
          (ok true)
        )
        ERR_UNAUTHORIZED
      )
      ERR_NOT_FOUND
    )
  )
)

;; Register a problem area in a recording
(define-public (register-problem-area
                (recording-id uint)
                (start-time uint)
                (end-time uint)
                (affected-channels (list 10 uint))
                (issue-type (string-ascii 50))
                (severity uint)
                (description (string-utf8 500)))
  (let ((recording (map-get? recordings { recording-id: recording-id }))
        (new-id (+ (var-get last-area-id) u1)))
    (match recording
      recording-data
      (if (is-eq tx-sender (get owner recording-data))
        (begin
          (map-set problem-areas
            { recording-id: recording-id, area-id: new-id }
            {
              start-time: start-time,
              end-time: end-time,
              affected-channels: affected-channels,
              issue-type: issue-type,
              severity: severity,
              description: description
            }
          )
          (var-set last-area-id new-id)
          (ok new-id)
        )
        ERR_UNAUTHORIZED
      )
      ERR_NOT_FOUND
    )
  )
)

;; Add a recommendation for improvement
(define-public (add-recommendation
                (recording-id uint)
                (target-channels (list 10 uint))
                (issue-type (string-ascii 50))
                (description (string-utf8 500))
                (priority uint))
  (let ((recording (map-get? recordings { recording-id: recording-id }))
        (new-id (+ (var-get last-recommendation-id) u1)))
    (match recording
      recording-data
      (if (is-eq tx-sender (get owner recording-data))
        (begin
          (map-set recommendations
            { recording-id: recording-id, recommendation-id: new-id }
            {
              target-channels: target-channels,
              issue-type: issue-type,
              description: description,
              priority: priority
            }
          )
          (var-set last-recommendation-id new-id)
          (ok new-id)
        )
        ERR_UNAUTHORIZED
      )
      ERR_NOT_FOUND
    )
  )
)

;; Calculate overall performance score from metrics
;; Score is on a scale of 0-1000 (allows decimal precision without floats)
(define-public (calculate-performance-score (recording-id uint))
  (let ((intonation-metric (map-get? analysis-metrics { recording-id: recording-id, metric-type: "intonation" }))
        (rhythm-metric (map-get? analysis-metrics { recording-id: recording-id, metric-type: "rhythm" }))
        (balance-metric (map-get? analysis-metrics { recording-id: recording-id, metric-type: "balance" }))
        (blend-metric (map-get? analysis-metrics { recording-id: recording-id, metric-type: "blend" })))
    (if (and
          (is-some intonation-metric)
          (is-some rhythm-metric) 
          (is-some balance-metric)
          (is-some blend-metric))
      (let ((intonation-data (unwrap! intonation-metric ERR_NOT_FOUND))
            (rhythm-data (unwrap! rhythm-metric ERR_NOT_FOUND))
            (balance-data (unwrap! balance-metric ERR_NOT_FOUND))
            (blend-data (unwrap! blend-metric ERR_NOT_FOUND))
            (intonation-score (get value intonation-data))
            (rhythm-score (get value rhythm-data))
            (balance-score (get value balance-data))
            (blend-score (get value blend-data)))
        ;; Weight the different metrics and compute a weighted average
        (ok (/ (+ (* intonation-score 3)
                  (* rhythm-score 3)
                  (* balance-score 2)
                  (* blend-score 2))
               10))
      )
      ERR_NOT_FOUND
    )
  )
)

;; Read functions

;; Get recording details
(define-read-only (get-recording (recording-id uint))
  (map-get? recordings { recording-id: recording-id })
)

;; Get analysis metric
(define-read-only (get-analysis-metric (recording-id uint) (metric-type (string-ascii 50)))
  (map-get? analysis-metrics { recording-id: recording-id, metric-type: metric-type })
)

;; Get problem area
(define-read-only (get-problem-area (recording-id uint) (area-id uint))
  (map-get? problem-areas { recording-id: recording-id, area-id: area-id })
)

;; Get recommendation
(define-read-only (get-recommendation (recording-id uint) (recommendation-id uint))
  (map-get? recommendations { recording-id: recording-id, recommendation-id: recommendation-id })
)

;; Get total count of recordings
(define-read-only (get-recording-count)
  (var-get last-recording-id)
)

;; Compare two metrics to determine improvement
(define-read-only (compare-metrics
                    (recording-id-1 uint)
                    (recording-id-2 uint)
                    (metric-type (string-ascii 50)))
  (let ((metric-1 (map-get? analysis-metrics { recording-id: recording-id-1, metric-type: metric-type }))
        (metric-2 (map-get? analysis-metrics { recording-id: recording-id-2, metric-type: metric-type })))
    (if (and (is-some metric-1) (is-some metric-2))
      (let ((metric-1-data (unwrap! metric-1 ERR_NOT_FOUND))
            (metric-2-data (unwrap! metric-2 ERR_NOT_FOUND)))
        (ok (- (get value metric-2-data) (get value metric-1-data)))
      )
      ERR_NOT_FOUND
    )
  )
)

;; Calculate the trend in a specific metric over multiple recordings
(define-read-only (calculate-metric-trend 
                    (recording-ids (list 10 uint))
                    (metric-type (string-ascii 50)))
  (let ((values (map get-metric-value recording-ids)))
    (ok values)
  )
)

;; Helper function to get a metric value
(define-private (get-metric-value (recording-id uint))
  (let ((metric (map-get? analysis-metrics { recording-id: recording-id, metric-type: "intonation" })))
    (match metric
      metric-data (get value metric-data)
      0
    )
  )
)

;; Helper function to check if an option has a value
(define-private (is-some-metric (val (optional (tuple (confidence uint) (notes (string-utf8 500)) (value int)))))
  (is-some val)
)
