;; App Reinstallation Speed Benchmark Contract
;; Times the interval between dramatic app deletion and sheepish re-download
;; Current record: 37 minutes (a testament to modern digital addiction)

;; Define error constants
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-ALREADY-EXISTS (err u402))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-INVALID-TIMESTAMP (err u400))
(define-constant ERR-INVALID-SPEED (err u403))

;; Define data structures for deletion records
(define-map deletion-records
    { user: principal, app-name: (string-ascii 50) }
    {
        deletion-timestamp: uint,
        deletion-reason: (string-ascii 200),
        declared-duration: uint,
        witness-count: uint
    }
)

;; Define data structures for reinstallation records
(define-map reinstallation-records
    { user: principal, app-name: (string-ascii 50) }
    {
        reinstallation-timestamp: uint,
        actual-duration: uint,
        excuse-given: (string-ascii 200),
        shame-level: uint
    }
)

;; Speed records leaderboard (fastest failures)
(define-map speed-records
    { rank: uint }
    {
        user: principal,
        app-name: (string-ascii 50),
        duration-minutes: uint,
        excuse: (string-ascii 200),
        timestamp: uint
    }
)

;; Global statistics
(define-data-var total-deletions uint u0)
(define-data-var total-reinstallations uint u0)
(define-data-var current-record-holder principal tx-sender)
(define-data-var fastest-relapse-time uint u999999)
(define-data-var average-relapse-time uint u0)
(define-data-var shame-counter uint u0)
(define-data-var timestamp-counter uint u1000000)

;; User statistics
(define-map user-stats
    { user: principal }
    {
        total-attempts: uint,
        total-failures: uint,
        best-time: uint,
        worst-excuse: (string-ascii 200),
        shame-points: uint
    }
)

;; Record an app deletion event
(define-public (record-deletion 
    (app-name (string-ascii 50))
    (reason (string-ascii 200))
    (declared-duration-hours uint))
    (let
        (
            (user tx-sender)
            (current-time (var-get timestamp-counter))
            (declared-minutes (* declared-duration-hours u60))
        )
        ;; Validate inputs
        (asserts! (> (len app-name) u0) ERR-INVALID-TIMESTAMP)
        (asserts! (> declared-duration-hours u0) ERR-INVALID-TIMESTAMP)
        
        ;; Check if deletion record already exists
        (asserts! (is-none (map-get? deletion-records { user: user, app-name: app-name })) ERR-ALREADY-EXISTS)
        
        ;; Record the deletion
        (map-set deletion-records
            { user: user, app-name: app-name }
            {
                deletion-timestamp: current-time,
                deletion-reason: reason,
                declared-duration: declared-minutes,
                witness-count: u0
            }
        )
        
        ;; Update global statistics
        (var-set total-deletions (+ (var-get total-deletions) u1))
        (var-set timestamp-counter (+ (var-get timestamp-counter) u1))
        
        ;; Update user statistics
        (let
            (
                (current-stats (default-to
                    { total-attempts: u0, total-failures: u0, best-time: u999999, worst-excuse: "", shame-points: u0 }
                    (map-get? user-stats { user: user })
                ))
            )
            (map-set user-stats
                { user: user }
                (merge current-stats { total-attempts: (+ (get total-attempts current-stats) u1) })
            )
        )
        
        (ok true)
    )
)

;; Record an app reinstallation event (the inevitable moment of weakness)
(define-public (record-reinstallation
    (app-name (string-ascii 50))
    (excuse (string-ascii 200))
    (shame-level uint))
    (let
        (
            (user tx-sender)
            (current-time (var-get timestamp-counter))
            (deletion-data (unwrap! (map-get? deletion-records { user: user, app-name: app-name }) ERR-NOT-FOUND))
            (actual-duration (- current-time (get deletion-timestamp deletion-data)))
            (duration-minutes (/ actual-duration u60))
        )
        ;; Validate shame level (1-10 scale)
        (asserts! (and (>= shame-level u1) (<= shame-level u10)) ERR-INVALID-SPEED)
        
        ;; Record the reinstallation
        (map-set reinstallation-records
            { user: user, app-name: app-name }
            {
                reinstallation-timestamp: current-time,
                actual-duration: duration-minutes,
                excuse-given: excuse,
                shame-level: shame-level
            }
        )
        
        ;; Update global statistics
        (var-set total-reinstallations (+ (var-get total-reinstallations) u1))
        (var-set shame-counter (+ (var-get shame-counter) shame-level))
        (var-set timestamp-counter (+ (var-get timestamp-counter) u1))
        
        ;; Check if this is a new speed record (faster failure)
        (if (< duration-minutes (var-get fastest-relapse-time))
            (begin
                (var-set fastest-relapse-time duration-minutes)
                (var-set current-record-holder user)
                ;; Update leaderboard
                (map-set speed-records
                    { rank: u1 }
                    {
                        user: user,
                        app-name: app-name,
                        duration-minutes: duration-minutes,
                        excuse: excuse,
                        timestamp: current-time
                    }
                )
            )
            true
        )
        
        ;; Update user statistics
        (let
            (
                (current-stats (default-to
                    { total-attempts: u0, total-failures: u0, best-time: u999999, worst-excuse: "", shame-points: u0 }
                    (map-get? user-stats { user: user })
                ))
                (new-best-time (if (< duration-minutes (get best-time current-stats)) duration-minutes (get best-time current-stats)))
            )
            (map-set user-stats
                { user: user }
                {
                    total-attempts: (get total-attempts current-stats),
                    total-failures: (+ (get total-failures current-stats) u1),
                    best-time: new-best-time,
                    worst-excuse: (if (> shame-level u7) excuse (get worst-excuse current-stats)),
                    shame-points: (+ (get shame-points current-stats) shame-level)
                }
            )
        )
        
        ;; Remove the deletion record as it's now complete
        (map-delete deletion-records { user: user, app-name: app-name })
        
        ;; Calculate new average relapse time
        (let
            (
                (total-relapses (var-get total-reinstallations))
                (current-avg (var-get average-relapse-time))
                (new-avg (if (is-eq total-relapses u1)
                    duration-minutes
                    (/ (+ (* current-avg (- total-relapses u1)) duration-minutes) total-relapses)
                ))
            )
            (var-set average-relapse-time new-avg)
        )
        
        (ok duration-minutes)
    )
)

;; Get deletion record for a user and app
(define-read-only (get-deletion-record (user principal) (app-name (string-ascii 50)))
    (map-get? deletion-records { user: user, app-name: app-name })
)

;; Get reinstallation record for a user and app
(define-read-only (get-reinstallation-record (user principal) (app-name (string-ascii 50)))
    (map-get? reinstallation-records { user: user, app-name: app-name })
)

;; Get global statistics
(define-read-only (get-global-stats)
    {
        total-deletions: (var-get total-deletions),
        total-reinstallations: (var-get total-reinstallations),
        current-record-holder: (var-get current-record-holder),
        fastest-relapse-minutes: (var-get fastest-relapse-time),
        average-relapse-minutes: (var-get average-relapse-time),
        collective-shame: (var-get shame-counter)
    }
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
    (map-get? user-stats { user: user })
)

;; Get speed record by rank
(define-read-only (get-speed-record (rank uint))
    (map-get? speed-records { rank: rank })
)

;; Calculate success rate (staying strong vs. giving in)
(define-read-only (calculate-success-rate (user principal))
    (let
        (
            (user-data (default-to
                { total-attempts: u0, total-failures: u0, best-time: u999999, worst-excuse: "", shame-points: u0 }
                (map-get? user-stats { user: user })
            ))
            (attempts (get total-attempts user-data))
            (failures (get total-failures user-data))
        )
        (if (is-eq attempts u0)
            u100
            (* (/ (- attempts failures) attempts) u100)
        )
    )
)

;; Get the most shameful excuse on record
(define-read-only (get-hall-of-shame)
    (let
        (
            (record-1 (map-get? speed-records { rank: u1 }))
        )
        record-1
    )
)

;; title: app-reinstallation-speed-benchmark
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

