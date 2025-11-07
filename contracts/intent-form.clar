;; Intent Form Contract
;; Requires users to submit a written intent before accessing restricted content
;; Provides accountability through on-chain intent declarations

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-INTENT-TOO-SHORT (err u201))
(define-constant ERR-DOMAIN-NOT-FOUND (err u202))
(define-constant ERR-NO-INTENT-SUBMITTED (err u203))
(define-constant ERR-INTENT-EXPIRED (err u204))
(define-constant ERR-ALREADY-HAS-INTENT (err u205))
(define-constant ERR-INVALID-DOMAIN (err u206))
(define-constant ERR-DOMAIN-NOT-RESTRICTED (err u207))

(define-constant MIN-INTENT-LENGTH u10) ;; Minimum 10 characters
(define-constant INTENT-VALIDITY-BLOCKS u144) ;; ~24 hours (assuming 10 min blocks)

;; Data structures
;; Store domain restrictions requiring intents
(define-map restricted-domains
  { user: principal, domain: (string-ascii 256) }
  {
    enabled: bool,
    created-at: uint,
    total-intents: uint,
    require-new-intent: bool
  }
)

;; Store submitted intents
(define-map user-intents
  { user: principal, domain: (string-ascii 256) }
  {
    intent-text: (string-utf8 500),
    submitted-at: uint,
    validated: bool,
    access-granted: bool
  }
)

;; Intent history for accountability
(define-map intent-history
  { user: principal, domain: (string-ascii 256), intent-id: uint }
  {
    intent-text: (string-utf8 500),
    timestamp: uint,
    accessed: bool
  }
)

;; Track user's restricted domain count
(define-map user-restricted-count
  { user: principal }
  { count: uint }
)

;; Global statistics
(define-data-var total-intents-submitted uint u0)
(define-data-var total-domains-restricted uint u0)
(define-data-var total-accesses-granted uint u0)

;; Private functions

;; Validate intent text meets minimum length
(define-private (is-valid-intent-length (intent (string-utf8 500)))
  (>= (len intent) MIN-INTENT-LENGTH)
)

;; Validate domain is not empty
(define-private (is-valid-domain (domain (string-ascii 256)))
  (> (len domain) u0)
)

;; Get user's restricted domain count
(define-private (get-user-restriction-count (user principal))
  (default-to { count: u0 }
    (map-get? user-restricted-count { user: user })
  )
)

;; Check if intent is still valid (not expired)
(define-private (is-intent-valid (submitted-at uint))
  (let
    (
      (blocks-elapsed (- stacks-block-height submitted-at))
    )
    (<= blocks-elapsed INTENT-VALIDITY-BLOCKS)
  )
)

;; Public functions

;; Require intent for a specific domain
(define-public (require-intent-for-domain (domain (string-ascii 256)))
  (let
    (
      (user tx-sender)
      (existing (map-get? restricted-domains { user: user, domain: domain }))
      (user-count (get-user-restriction-count user))
    )
    ;; Validate domain
    (asserts! (is-valid-domain domain) ERR-INVALID-DOMAIN)
    
    ;; Only add if not already restricted
    (if (is-none existing)
      (begin
        ;; Create new restriction
        (map-set restricted-domains
          { user: user, domain: domain }
          {
            enabled: true,
            created-at: stacks-block-height,
            total-intents: u0,
            require-new-intent: true
          }
        )
        
        ;; Update user count
        (map-set user-restricted-count
          { user: user }
          { count: (+ (get count user-count) u1) }
        )
        
        ;; Update global stats
        (var-set total-domains-restricted 
          (+ (var-get total-domains-restricted) u1)
        )
        
        (ok true)
      )
      ;; Already exists, just ensure it's enabled
      (begin
        (map-set restricted-domains
          { user: user, domain: domain }
          (merge (unwrap-panic existing) { enabled: true })
        )
        (ok true)
      )
    )
  )
)

;; Submit intent for accessing a domain
(define-public (submit-intent (domain (string-ascii 256)) (intent-text (string-utf8 500)))
  (let
    (
      (user tx-sender)
      (restriction (map-get? restricted-domains { user: user, domain: domain }))
      (existing-intent (map-get? user-intents { user: user, domain: domain }))
    )
    ;; Validate intent length
    (asserts! (is-valid-intent-length intent-text) ERR-INTENT-TOO-SHORT)
    
    ;; Verify domain is restricted
    (asserts! (is-some restriction) ERR-DOMAIN-NOT-RESTRICTED)
    
    (let
      (
        (restriction-config (unwrap-panic restriction))
      )
      ;; Check if enabled
      (asserts! (get enabled restriction-config) ERR-NOT-AUTHORIZED)
      
      ;; Check if we need a new intent or can use existing
      (if (is-some existing-intent)
        ;; Has existing intent - check if valid
        (let
          (
            (current-intent (unwrap-panic existing-intent))
          )
          ;; Check if existing intent is still valid
          (asserts! 
            (or 
              (not (is-intent-valid (get submitted-at current-intent)))
              (get require-new-intent restriction-config))
            ERR-ALREADY-HAS-INTENT)
          
          ;; Need new intent - proceed with submission
          (begin
            (map-set user-intents
              { user: user, domain: domain }
              {
                intent-text: intent-text,
                submitted-at: stacks-block-height,
                validated: true,
                access-granted: false
              }
            )
            
            ;; Update restriction stats
            (map-set restricted-domains
              { user: user, domain: domain }
              (merge restriction-config 
                { 
                  total-intents: (+ (get total-intents restriction-config) u1),
                  require-new-intent: false
                }
              )
            )
            
            ;; Update global stats
            (var-set total-intents-submitted 
              (+ (var-get total-intents-submitted) u1)
            )
            
            (ok true)
          )
        )
        ;; No existing intent - create new one
        (begin
          (map-set user-intents
            { user: user, domain: domain }
            {
              intent-text: intent-text,
              submitted-at: stacks-block-height,
              validated: true,
              access-granted: false
            }
          )
          
          ;; Update restriction stats
          (map-set restricted-domains
            { user: user, domain: domain }
            (merge restriction-config 
              { 
                total-intents: (+ (get total-intents restriction-config) u1),
                require-new-intent: false
              }
            )
          )
          
          ;; Update global stats
          (var-set total-intents-submitted 
            (+ (var-get total-intents-submitted) u1)
          )
          
          (ok true)
        )
      )
    )
  )
)

;; Check if user has permission to access domain
(define-public (check-access-permission (domain (string-ascii 256)))
  (let
    (
      (user tx-sender)
      (restriction (map-get? restricted-domains { user: user, domain: domain }))
      (intent (map-get? user-intents { user: user, domain: domain }))
    )
    ;; Check if domain is restricted
    (asserts! (is-some restriction) ERR-DOMAIN-NOT-RESTRICTED)
    
    (let
      (
        (restriction-config (unwrap-panic restriction))
      )
      ;; Check if restriction is enabled
      (asserts! (get enabled restriction-config) ERR-NOT-AUTHORIZED)
      
      ;; Check if intent exists
      (asserts! (is-some intent) ERR-NO-INTENT-SUBMITTED)
      
      (let
        (
          (intent-data (unwrap-panic intent))
        )
        ;; Validate intent
        (asserts! (get validated intent-data) ERR-NOT-AUTHORIZED)
        
        ;; Check if intent is still valid
        (asserts! (is-intent-valid (get submitted-at intent-data)) ERR-INTENT-EXPIRED)
        
        ;; Grant access
        (map-set user-intents
          { user: user, domain: domain }
          (merge intent-data { access-granted: true })
        )
        
        ;; Update global stats
        (var-set total-accesses-granted 
          (+ (var-get total-accesses-granted) u1)
        )
        
        (ok true)
      )
    )
  )
)

;; Toggle domain restriction on/off
(define-public (toggle-domain-restriction (domain (string-ascii 256)))
  (let
    (
      (user tx-sender)
      (restriction (map-get? restricted-domains { user: user, domain: domain }))
    )
    (asserts! (is-some restriction) ERR-DOMAIN-NOT-FOUND)
    
    (let
      (
        (config (unwrap-panic restriction))
        (current-state (get enabled config))
      )
      (map-set restricted-domains
        { user: user, domain: domain }
        (merge config { enabled: (not current-state) })
      )
      (ok (not current-state))
    )
  )
)

;; Reset intent requirement (require new intent next time)
(define-public (reset-intent-requirement (domain (string-ascii 256)))
  (let
    (
      (user tx-sender)
      (restriction (map-get? restricted-domains { user: user, domain: domain }))
    )
    (asserts! (is-some restriction) ERR-DOMAIN-NOT-FOUND)
    
    (map-set restricted-domains
      { user: user, domain: domain }
      (merge (unwrap-panic restriction) { require-new-intent: true })
    )
    
    ;; Clear current intent
    (map-delete user-intents { user: user, domain: domain })
    
    (ok true)
  )
)

;; Remove domain from restricted list
(define-public (remove-domain-restriction (domain (string-ascii 256)))
  (let
    (
      (user tx-sender)
      (existing (map-get? restricted-domains { user: user, domain: domain }))
      (user-count (get-user-restriction-count user))
    )
    (asserts! (is-some existing) ERR-DOMAIN-NOT-FOUND)
    
    ;; Delete restriction and intents
    (map-delete restricted-domains { user: user, domain: domain })
    (map-delete user-intents { user: user, domain: domain })
    
    ;; Update count
    (map-set user-restricted-count
      { user: user }
      { count: (- (get count user-count) u1) }
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get domain restriction configuration
(define-read-only (get-domain-restriction (user principal) (domain (string-ascii 256)))
  (map-get? restricted-domains { user: user, domain: domain })
)

;; Get current intent for domain
(define-read-only (get-user-intent (user principal) (domain (string-ascii 256)))
  (map-get? user-intents { user: user, domain: domain })
)

;; Get user's restricted domain count
(define-read-only (get-user-restriction-count-public (user principal))
  (get count (get-user-restriction-count user))
)

;; Check if intent is still valid
(define-read-only (is-intent-still-valid (user principal) (domain (string-ascii 256)))
  (match (map-get? user-intents { user: user, domain: domain })
    intent
      (ok (is-intent-valid (get submitted-at intent)))
    (err ERR-NO-INTENT-SUBMITTED)
  )
)

;; Get global statistics
(define-read-only (get-global-stats)
  {
    total-intents: (var-get total-intents-submitted),
    total-restricted: (var-get total-domains-restricted),
    total-accesses: (var-get total-accesses-granted)
  }
)

;; Validate if user can access domain (read-only check)
(define-read-only (can-access-domain (user principal) (domain (string-ascii 256)))
  (match (map-get? restricted-domains { user: user, domain: domain })
    restriction
      (if (get enabled restriction)
        (match (map-get? user-intents { user: user, domain: domain })
          intent
            (if (and 
                  (get validated intent)
                  (is-intent-valid (get submitted-at intent)))
              (ok true)
              (ok false)
            )
          (ok false)
        )
        (ok true) ;; Restriction disabled
      )
    (ok true) ;; No restriction
  )
)

;; Get intent text (for accountability/review)
(define-read-only (get-intent-text (user principal) (domain (string-ascii 256)))
  (match (map-get? user-intents { user: user, domain: domain })
    intent
      (ok (get intent-text intent))
    (err ERR-NO-INTENT-SUBMITTED)
  )
)

;; title: intent-form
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

