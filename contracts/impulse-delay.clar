;; Impulse Delay Contract
;; Adds configurable delays (10-30 seconds) to predefined distracting URLs/apps
;; Enforces just-in-time friction before accessing distracting content

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-DELAY (err u101))
(define-constant ERR-DISTRACTION-NOT-FOUND (err u102))
(define-constant ERR-DELAY-NOT-ELAPSED (err u103))
(define-constant ERR-NO-ACCESS-REQUEST (err u104))
(define-constant ERR-ALREADY-REGISTERED (err u105))
(define-constant ERR-INVALID-DOMAIN (err u106))

(define-constant MIN-DELAY u10) ;; 10 seconds minimum
(define-constant MAX-DELAY u30) ;; 30 seconds maximum

;; Data structures
;; Store distraction configuration for each user
(define-map distractions
  { user: principal, domain: (string-ascii 256) }
  {
    delay-seconds: uint,
    enabled: bool,
    created-at: uint,
    total-accesses: uint
  }
)

;; Store access request timestamps
(define-map access-requests
  { user: principal, domain: (string-ascii 256) }
  {
    request-time: uint,
    verified: bool
  }
)

;; Track user's distraction list
(define-map user-distraction-count
  { user: principal }
  { count: uint }
)

;; Store access history
(define-map access-history
  { user: principal, domain: (string-ascii 256), access-id: uint }
  {
    timestamp: uint,
    delay-applied: uint
  }
)

;; Data variable for global stats
(define-data-var total-distractions-registered uint u0)
(define-data-var total-delays-enforced uint u0)

;; Private functions

;; Validate delay duration is within acceptable range
(define-private (is-valid-delay (delay uint))
  (and (>= delay MIN-DELAY) (<= delay MAX-DELAY))
)

;; Validate domain string is not empty
(define-private (is-valid-domain (domain (string-ascii 256)))
  (> (len domain) u0)
)

;; Get current user's distraction count
(define-private (get-user-count (user principal))
  (default-to { count: u0 }
    (map-get? user-distraction-count { user: user })
  )
)

;; Public functions

;; Register a new distraction with delay duration
(define-public (register-distraction (domain (string-ascii 256)) (delay-seconds uint))
  (let
    (
      (user tx-sender)
      (existing (map-get? distractions { user: user, domain: domain }))
      (user-count (get-user-count user))
    )
    ;; Validate inputs
    (asserts! (is-valid-domain domain) ERR-INVALID-DOMAIN)
    (asserts! (is-valid-delay delay-seconds) ERR-INVALID-DELAY)
    (asserts! (is-none existing) ERR-ALREADY-REGISTERED)
    
    ;; Store distraction configuration
    (map-set distractions
      { user: user, domain: domain }
      {
        delay-seconds: delay-seconds,
        enabled: true,
        created-at: stacks-block-height,
        total-accesses: u0
      }
    )
    
    ;; Update user's distraction count
    (map-set user-distraction-count
      { user: user }
      { count: (+ (get count user-count) u1) }
    )
    
    ;; Update global stats
    (var-set total-distractions-registered 
      (+ (var-get total-distractions-registered) u1)
    )
    
    (ok true)
  )
)

;; Update delay duration for existing distraction
(define-public (update-delay-duration (domain (string-ascii 256)) (new-delay uint))
  (let
    (
      (user tx-sender)
      (existing (map-get? distractions { user: user, domain: domain }))
    )
    ;; Validate
    (asserts! (is-valid-delay new-delay) ERR-INVALID-DELAY)
    (asserts! (is-some existing) ERR-DISTRACTION-NOT-FOUND)
    
    ;; Update delay
    (map-set distractions
      { user: user, domain: domain }
      (merge (unwrap-panic existing) { delay-seconds: new-delay })
    )
    
    (ok true)
  )
)

;; Toggle distraction enabled/disabled
(define-public (toggle-distraction (domain (string-ascii 256)))
  (let
    (
      (user tx-sender)
      (existing (map-get? distractions { user: user, domain: domain }))
    )
    (asserts! (is-some existing) ERR-DISTRACTION-NOT-FOUND)
    
    (let
      (
        (config (unwrap-panic existing))
        (current-state (get enabled config))
      )
      (map-set distractions
        { user: user, domain: domain }
        (merge config { enabled: (not current-state) })
      )
      (ok (not current-state))
    )
  )
)

;; Request access to a distracting domain (starts the delay timer)
(define-public (request-access (domain (string-ascii 256)))
  (let
    (
      (user tx-sender)
      (distraction (map-get? distractions { user: user, domain: domain }))
    )
    ;; Verify distraction is registered and enabled
    (asserts! (is-some distraction) ERR-DISTRACTION-NOT-FOUND)
    
    (let
      (
        (config (unwrap-panic distraction))
      )
      (asserts! (get enabled config) ERR-NOT-AUTHORIZED)
      
      ;; Record access request with current time (block height as proxy)
      (map-set access-requests
        { user: user, domain: domain }
        {
          request-time: stacks-block-height,
          verified: false
        }
      )
      
      (ok (get delay-seconds config))
    )
  )
)

;; Verify that delay has elapsed and grant access
(define-public (verify-delay (domain (string-ascii 256)))
  (let
    (
      (user tx-sender)
      (distraction (map-get? distractions { user: user, domain: domain }))
      (request (map-get? access-requests { user: user, domain: domain }))
    )
    ;; Check if access was requested
    (asserts! (is-some request) ERR-NO-ACCESS-REQUEST)
    (asserts! (is-some distraction) ERR-DISTRACTION-NOT-FOUND)
    
    (let
      (
        (config (unwrap-panic distraction))
        (req-data (unwrap-panic request))
        (elapsed-blocks (- stacks-block-height (get request-time req-data)))
        (required-delay (get delay-seconds config))
      )
      ;; In a real implementation, we'd convert blocks to seconds
      ;; For simplicity, treating each block as ~1 second equivalent
      (asserts! (>= elapsed-blocks required-delay) ERR-DELAY-NOT-ELAPSED)
      
      ;; Mark as verified
      (map-set access-requests
        { user: user, domain: domain }
        (merge req-data { verified: true })
      )
      
      ;; Update access count
      (map-set distractions
        { user: user, domain: domain }
        (merge config { total-accesses: (+ (get total-accesses config) u1) })
      )
      
      ;; Update global stats
      (var-set total-delays-enforced 
        (+ (var-get total-delays-enforced) u1)
      )
      
      (ok true)
    )
  )
)

;; Remove a distraction from user's list
(define-public (remove-distraction (domain (string-ascii 256)))
  (let
    (
      (user tx-sender)
      (existing (map-get? distractions { user: user, domain: domain }))
      (user-count (get-user-count user))
    )
    (asserts! (is-some existing) ERR-DISTRACTION-NOT-FOUND)
    
    ;; Delete distraction
    (map-delete distractions { user: user, domain: domain })
    (map-delete access-requests { user: user, domain: domain })
    
    ;; Update count
    (map-set user-distraction-count
      { user: user }
      { count: (- (get count user-count) u1) }
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get distraction configuration
(define-read-only (get-distraction (user principal) (domain (string-ascii 256)))
  (map-get? distractions { user: user, domain: domain })
)

;; Get current access request status
(define-read-only (get-access-request (user principal) (domain (string-ascii 256)))
  (map-get? access-requests { user: user, domain: domain })
)

;; Get user's total distraction count
(define-read-only (get-user-distraction-count (user principal))
  (get count (get-user-count user))
)

;; Check if delay has elapsed without modifying state
(define-read-only (check-delay-elapsed (user principal) (domain (string-ascii 256)))
  (match (map-get? access-requests { user: user, domain: domain })
    request
      (match (map-get? distractions { user: user, domain: domain })
        distraction
          (let
            (
              (elapsed (- stacks-block-height (get request-time request)))
              (required (get delay-seconds distraction))
            )
            (ok (>= elapsed required))
          )
        (err ERR-DISTRACTION-NOT-FOUND)
      )
    (err ERR-NO-ACCESS-REQUEST)
  )
)

;; Get global statistics
(define-read-only (get-global-stats)
  {
    total-distractions: (var-get total-distractions-registered),
    total-delays: (var-get total-delays-enforced)
  }
)

;; Get remaining delay time
(define-read-only (get-remaining-delay (user principal) (domain (string-ascii 256)))
  (match (map-get? access-requests { user: user, domain: domain })
    request
      (match (map-get? distractions { user: user, domain: domain })
        distraction
          (let
            (
              (elapsed (- stacks-block-height (get request-time request)))
              (required (get delay-seconds distraction))
            )
            (if (>= elapsed required)
              (ok u0)
              (ok (- required elapsed))
            )
          )
        (err ERR-DISTRACTION-NOT-FOUND)
      )
    (err ERR-NO-ACCESS-REQUEST)
  )
)

;; title: impulse-delay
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

