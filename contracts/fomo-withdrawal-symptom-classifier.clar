;; FOMO Withdrawal Symptom Classifier Contract
;; Catalogs the physical manifestations of not knowing what everyone had for lunch today
;; A comprehensive system for tracking digital detox withdrawal symptoms

;; Define error constants
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-INVALID-SEVERITY (err u400))
(define-constant ERR-INVALID-CATEGORY (err u402))
(define-constant ERR-SYMPTOM-NOT-FOUND (err u404))
(define-constant ERR-ALREADY-RECORDED (err u403))

;; Define symptom categories
(define-constant CATEGORY-PHYSICAL u1)
(define-constant CATEGORY-PSYCHOLOGICAL u2)
(define-constant CATEGORY-SOCIAL u3)
(define-constant CATEGORY-BEHAVIORAL u4)

;; Define severity levels (1-10 scale)
(define-constant SEVERITY-MILD u1)
(define-constant SEVERITY-MODERATE u5)
(define-constant SEVERITY-SEVERE u10)

;; Symptom records tracking individual experiences
(define-map symptom-records
    { user: principal, symptom-id: uint }
    {
        symptom-name: (string-ascii 100),
        category: uint,
        severity: uint,
        duration-hours: uint,
        timestamp: uint,
        description: (string-ascii 300),
        trigger-app: (string-ascii 50)
    }
)

;; Global symptom catalog (community-driven knowledge base)
(define-map symptom-catalog
    { symptom-name: (string-ascii 100) }
    {
        category: uint,
        total-reports: uint,
        average-severity: uint,
        average-duration: uint,
        most-common-trigger: (string-ascii 50),
        description: (string-ascii 300)
    }
)

;; User withdrawal profiles
(define-map user-profiles
    { user: principal }
    {
        total-symptoms: uint,
        most-severe-category: uint,
        longest-episode-hours: uint,
        phantom-notification-count: uint,
        scroll-finger-twitches: uint,
        anxiety-level: uint
    }
)

;; Daily withdrawal patterns
(define-map daily-patterns
    { user: principal, day: uint }
    {
        morning-intensity: uint,
        afternoon-intensity: uint,
        evening-intensity: uint,
        midnight-panic-level: uint,
        total-symptoms: uint
    }
)

;; Global statistics
(define-data-var total-symptoms-recorded uint u0)
(define-data-var next-symptom-id uint u1)
(define-data-var most-reported-symptom (string-ascii 100) "phantom-notification")
(define-data-var collective-anxiety-level uint u0)
(define-data-var total-users uint u0)
(define-data-var timestamp-counter uint u1000000)

;; Record a withdrawal symptom
(define-public (record-symptom
    (symptom-name (string-ascii 100))
    (category uint)
    (severity uint)
    (duration-hours uint)
    (description (string-ascii 300))
    (trigger-app (string-ascii 50)))
    (let
        (
            (user tx-sender)
            (symptom-id (var-get next-symptom-id))
            (current-time (var-get timestamp-counter))
        )
        ;; Validate inputs
        (asserts! (and (>= category u1) (<= category u4)) ERR-INVALID-CATEGORY)
        (asserts! (and (>= severity u1) (<= severity u10)) ERR-INVALID-SEVERITY)
        (asserts! (> (len symptom-name) u0) ERR-INVALID-SEVERITY)
        (asserts! (> duration-hours u0) ERR-INVALID-SEVERITY)
        
        ;; Record individual symptom
        (map-set symptom-records
            { user: user, symptom-id: symptom-id }
            {
                symptom-name: symptom-name,
                category: category,
                severity: severity,
                duration-hours: duration-hours,
                timestamp: current-time,
                description: description,
                trigger-app: trigger-app
            }
        )
        
        ;; Update global symptom catalog
        (let
            (
                (existing-catalog (map-get? symptom-catalog { symptom-name: symptom-name }))
            )
            (match existing-catalog
                catalog-entry
                (let
                    (
                        (new-total (+ (get total-reports catalog-entry) u1))
                        (new-avg-severity (/ (+ (* (get average-severity catalog-entry) (get total-reports catalog-entry)) severity) new-total))
                        (new-avg-duration (/ (+ (* (get average-duration catalog-entry) (get total-reports catalog-entry)) duration-hours) new-total))
                    )
                    (map-set symptom-catalog
                        { symptom-name: symptom-name }
                        {
                            category: category,
                            total-reports: new-total,
                            average-severity: new-avg-severity,
                            average-duration: new-avg-duration,
                            most-common-trigger: trigger-app,
                            description: description
                        }
                    )
                )
                ;; First report of this symptom
                (map-set symptom-catalog
                    { symptom-name: symptom-name }
                    {
                        category: category,
                        total-reports: u1,
                        average-severity: severity,
                        average-duration: duration-hours,
                        most-common-trigger: trigger-app,
                        description: description
                    }
                )
            )
        )
        
        ;; Update user profile
        (let
            (
                (current-profile (default-to
                    { total-symptoms: u0, most-severe-category: u1, longest-episode-hours: u0, phantom-notification-count: u0, scroll-finger-twitches: u0, anxiety-level: u0 }
                    (map-get? user-profiles { user: user })
                ))
                (is-phantom (is-eq symptom-name "phantom-notification"))
                (is-scroll-twitch (is-eq symptom-name "scroll-finger-twitch"))
                (new-longest (if (> duration-hours (get longest-episode-hours current-profile)) duration-hours (get longest-episode-hours current-profile)))
            )
            (map-set user-profiles
                { user: user }
                {
                    total-symptoms: (+ (get total-symptoms current-profile) u1),
                    most-severe-category: (if (> severity u7) category (get most-severe-category current-profile)),
                    longest-episode-hours: new-longest,
                    phantom-notification-count: (+ (get phantom-notification-count current-profile) (if is-phantom u1 u0)),
                    scroll-finger-twitches: (+ (get scroll-finger-twitches current-profile) (if is-scroll-twitch u1 u0)),
                    anxiety-level: (/ (+ (* (get anxiety-level current-profile) (get total-symptoms current-profile)) severity) (+ (get total-symptoms current-profile) u1))
                }
            )
        )
        
        ;; Update global statistics
        (var-set total-symptoms-recorded (+ (var-get total-symptoms-recorded) u1))
        (var-set next-symptom-id (+ symptom-id u1))
        (var-set collective-anxiety-level (+ (var-get collective-anxiety-level) severity))
        (var-set timestamp-counter (+ (var-get timestamp-counter) u1))
        
        (ok symptom-id)
    )
)

;; Record daily withdrawal pattern
(define-public (record-daily-pattern
    (day uint)
    (morning-intensity uint)
    (afternoon-intensity uint)
    (evening-intensity uint)
    (midnight-panic-level uint))
    (let
        (
            (user tx-sender)
            (total-daily-symptoms (+ (+ morning-intensity afternoon-intensity) (+ evening-intensity midnight-panic-level)))
        )
        ;; Validate intensity levels (0-10)
        (asserts! (<= morning-intensity u10) ERR-INVALID-SEVERITY)
        (asserts! (<= afternoon-intensity u10) ERR-INVALID-SEVERITY)
        (asserts! (<= evening-intensity u10) ERR-INVALID-SEVERITY)
        (asserts! (<= midnight-panic-level u10) ERR-INVALID-SEVERITY)
        
        (map-set daily-patterns
            { user: user, day: day }
            {
                morning-intensity: morning-intensity,
                afternoon-intensity: afternoon-intensity,
                evening-intensity: evening-intensity,
                midnight-panic-level: midnight-panic-level,
                total-symptoms: total-daily-symptoms
            }
        )
        
        (ok true)
    )
)

;; Get symptom record
(define-read-only (get-symptom-record (user principal) (symptom-id uint))
    (map-get? symptom-records { user: user, symptom-id: symptom-id })
)

;; Get symptom from catalog
(define-read-only (get-symptom-info (symptom-name (string-ascii 100)))
    (map-get? symptom-catalog { symptom-name: symptom-name })
)

;; Get user withdrawal profile
(define-read-only (get-user-profile (user principal))
    (map-get? user-profiles { user: user })
)

;; Get daily pattern for user and day
(define-read-only (get-daily-pattern (user principal) (day uint))
    (map-get? daily-patterns { user: user, day: day })
)

;; Get global withdrawal statistics
(define-read-only (get-global-withdrawal-stats)
    {
        total-symptoms: (var-get total-symptoms-recorded),
        most-reported-symptom: (var-get most-reported-symptom),
        collective-anxiety: (var-get collective-anxiety-level),
        total-users: (var-get total-users),
        average-user-anxiety: (if (> (var-get total-users) u0) (/ (var-get collective-anxiety-level) (var-get total-users)) u0)
    }
)

;; Analyze withdrawal severity for a user
(define-read-only (analyze-withdrawal-severity (user principal))
    (let
        (
            (profile (default-to
                { total-symptoms: u0, most-severe-category: u1, longest-episode-hours: u0, phantom-notification-count: u0, scroll-finger-twitches: u0, anxiety-level: u0 }
                (map-get? user-profiles { user: user })
            ))
            (total-symptoms (get total-symptoms profile))
            (anxiety (get anxiety-level profile))
        )
        (if (is-eq total-symptoms u0)
            "healthy"
            (if (and (<= total-symptoms u5) (<= anxiety u3))
                "mild"
                (if (and (<= total-symptoms u15) (<= anxiety u6))
                    "moderate"
                    "severe"
                )
            )
        )
    )
)

;; Get most common symptoms by category
(define-read-only (get-category-leader (category uint))
    ;; This would typically involve iterating through catalog, but for simplicity
    ;; we return a placeholder that would be expanded in a full implementation
    (if (is-eq category CATEGORY-PHYSICAL)
        "scroll-finger-twitch"
        (if (is-eq category CATEGORY-PSYCHOLOGICAL)
            "phantom-notification"
            (if (is-eq category CATEGORY-SOCIAL)
                "fomo-panic-attack"
                "compulsive-checking"
            )
        )
    )
)

;; Calculate withdrawal recovery progress
(define-read-only (calculate-recovery-score (user principal))
    (let
        (
            (profile (default-to
                { total-symptoms: u0, most-severe-category: u1, longest-episode-hours: u0, phantom-notification-count: u0, scroll-finger-twitches: u0, anxiety-level: u0 }
                (map-get? user-profiles { user: user })
            ))
            (anxiety (get anxiety-level profile))
            (phantom-count (get phantom-notification-count profile))
            (total-symptoms (get total-symptoms profile))
        )
        ;; Higher score means better recovery (inverse of symptoms)
        (if (is-eq total-symptoms u0)
            u100
            (- u100 (/ (+ anxiety phantom-count) u2))
        )
    )
)

;; title: fomo-withdrawal-symptom-classifier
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

