;; Fire Relief Pool Contract
;; Community-based fire emergency relief funding system
;; Manages pools for collecting and distributing fire relief funds

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-funds (err u102))
(define-constant err-pool-inactive (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-unauthorized (err u106))

;; Data Variables
(define-data-var next-pool-id uint u1)
(define-data-var total-pools-created uint u0)
(define-data-var total-funds-pooled uint u0)

;; Data Maps
;; Pool information storage
(define-map pools
    { pool-id: uint }
    {
        name: (string-ascii 50),
        description: (string-ascii 200),
        admin: principal,
        total-contributed: uint,
        total-contributors: uint,
        is-active: bool,
        created-at: uint,
        min-contribution: uint,
        max-claim-amount: uint
    }
)

;; Individual contributions tracking
(define-map contributions
    { pool-id: uint, contributor: principal }
    {
        total-contributed: uint,
        contribution-count: uint,
        first-contribution: uint,
        last-contribution: uint
    }
)

;; Pool administrators (can have multiple admins per pool)
(define-map pool-admins
    { pool-id: uint, admin: principal }
    { is-admin: bool }
)

;; Pool statistics
(define-map pool-stats
    { pool-id: uint }
    {
        total-claims-submitted: uint,
        total-claims-approved: uint,
        total-funds-disbursed: uint,
        last-activity: uint
    }
)

;; Private Functions

;; Check if caller is pool admin
(define-private (is-pool-admin (pool-id uint) (caller principal))
    (default-to false 
        (get is-admin 
            (map-get? pool-admins { pool-id: pool-id, admin: caller })))
)

;; Update pool statistics
(define-private (update-pool-stats (pool-id uint))
    (let 
        (
            (current-stats (default-to 
                { total-claims-submitted: u0, total-claims-approved: u0, 
                  total-funds-disbursed: u0, last-activity: u0 }
                (map-get? pool-stats { pool-id: pool-id })))
        )
        (map-set pool-stats
            { pool-id: pool-id }
            (merge current-stats { last-activity: burn-block-height })
        )
    )
)

;; Public Functions

;; Create a new relief pool
(define-public (create-pool 
    (name (string-ascii 50))
    (description (string-ascii 200))
    (min-contribution uint)
    (max-claim-amount uint)
)
    (let 
        (
            (pool-id (var-get next-pool-id))
            (caller tx-sender)
        )
        (asserts! (> min-contribution u0) err-invalid-amount)
        (asserts! (> max-claim-amount u0) err-invalid-amount)
        
        ;; Create the pool
        (map-set pools
            { pool-id: pool-id }
            {
                name: name,
                description: description,
                admin: caller,
                total-contributed: u0,
                total-contributors: u0,
                is-active: true,
                created-at: burn-block-height,
                min-contribution: min-contribution,
                max-claim-amount: max-claim-amount
            }
        )
        
        ;; Set creator as admin
        (map-set pool-admins
            { pool-id: pool-id, admin: caller }
            { is-admin: true }
        )
        
        ;; Initialize pool statistics
        (map-set pool-stats
            { pool-id: pool-id }
            {
                total-claims-submitted: u0,
                total-claims-approved: u0,
                total-funds-disbursed: u0,
                last-activity: burn-block-height
            }
        )
        
        ;; Update counters
        (var-set next-pool-id (+ pool-id u1))
        (var-set total-pools-created (+ (var-get total-pools-created) u1))
        
        (ok pool-id)
    )
)

;; Contribute STX to a relief pool
(define-public (contribute-to-pool (pool-id uint) (amount uint))
    (let 
        (
            (caller tx-sender)
            (pool-info (unwrap! (map-get? pools { pool-id: pool-id }) err-not-found))
            (current-contribution (default-to 
                { total-contributed: u0, contribution-count: u0, 
                  first-contribution: u0, last-contribution: u0 }
                (map-get? contributions { pool-id: pool-id, contributor: caller })))
        )
        ;; Validate pool is active
        (asserts! (get is-active pool-info) err-pool-inactive)
        
        ;; Validate minimum contribution
        (asserts! (>= amount (get min-contribution pool-info)) err-invalid-amount)
        
        ;; Transfer STX to contract
        (try! (stx-transfer? amount caller (as-contract tx-sender)))
        
        ;; Update contribution record
        (map-set contributions
            { pool-id: pool-id, contributor: caller }
            {
                total-contributed: (+ (get total-contributed current-contribution) amount),
                contribution-count: (+ (get contribution-count current-contribution) u1),
                first-contribution: (if (is-eq (get contribution-count current-contribution) u0) 
                                      burn-block-height 
                                      (get first-contribution current-contribution)),
                last-contribution: burn-block-height
            }
        )
        
        ;; Update pool totals
        (map-set pools
            { pool-id: pool-id }
            (merge pool-info
                {
                    total-contributed: (+ (get total-contributed pool-info) amount),
                    total-contributors: (if (is-eq (get contribution-count current-contribution) u0)
                                          (+ (get total-contributors pool-info) u1)
                                          (get total-contributors pool-info))
                }
            )
        )
        
        ;; Update global stats
        (var-set total-funds-pooled (+ (var-get total-funds-pooled) amount))
        
        ;; Update pool activity
        (update-pool-stats pool-id)
        
        (ok amount)
    )
)

;; Withdraw funds from pool (admin only)
(define-public (withdraw-from-pool (pool-id uint) (amount uint) (recipient principal))
    (let 
        (
            (caller tx-sender)
            (pool-info (unwrap! (map-get? pools { pool-id: pool-id }) err-not-found))
        )
        ;; Check admin permissions
        (asserts! (or (is-eq caller contract-owner) (is-pool-admin pool-id caller)) err-unauthorized)
        
        ;; Check pool has sufficient funds
        (asserts! (>= (get total-contributed pool-info) amount) err-insufficient-funds)
        
        ;; Transfer funds to recipient
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))
        
        ;; Update pool totals
        (map-set pools
            { pool-id: pool-id }
            (merge pool-info
                {
                    total-contributed: (- (get total-contributed pool-info) amount)
                }
            )
        )
        
        ;; Update pool activity
        (update-pool-stats pool-id)
        
        (ok amount)
    )
)

;; Add admin to pool (existing admin only)
(define-public (add-pool-admin (pool-id uint) (new-admin principal))
    (let 
        (
            (caller tx-sender)
            (pool-info (unwrap! (map-get? pools { pool-id: pool-id }) err-not-found))
        )
        ;; Check admin permissions
        (asserts! (or (is-eq caller contract-owner) (is-pool-admin pool-id caller)) err-unauthorized)
        
        ;; Add new admin
        (map-set pool-admins
            { pool-id: pool-id, admin: new-admin }
            { is-admin: true }
        )
        
        (ok true)
    )
)

;; Activate or deactivate pool (admin only)
(define-public (set-pool-status (pool-id uint) (active bool))
    (let 
        (
            (caller tx-sender)
            (pool-info (unwrap! (map-get? pools { pool-id: pool-id }) err-not-found))
        )
        ;; Check admin permissions
        (asserts! (or (is-eq caller contract-owner) (is-pool-admin pool-id caller)) err-unauthorized)
        
        ;; Update pool status
        (map-set pools
            { pool-id: pool-id }
            (merge pool-info { is-active: active })
        )
        
        ;; Update pool activity
        (update-pool-stats pool-id)
        
        (ok active)
    )
)

;; Emergency withdraw (contract owner only)
(define-public (emergency-withdraw (pool-id uint))
    (let 
        (
            (caller tx-sender)
            (pool-info (unwrap! (map-get? pools { pool-id: pool-id }) err-not-found))
            (total-funds (get total-contributed pool-info))
        )
        ;; Only contract owner can emergency withdraw
        (asserts! (is-eq caller contract-owner) err-owner-only)
        
        ;; Transfer all funds to contract owner
        (try! (as-contract (stx-transfer? total-funds tx-sender contract-owner)))
        
        ;; Deactivate pool and reset funds to 0
        (map-set pools
            { pool-id: pool-id }
            (merge pool-info
                {
                    total-contributed: u0,
                    is-active: false
                }
            )
        )
        
        (ok total-funds)
    )
)

;; Read-only Functions

;; Get pool information
(define-read-only (get-pool-info (pool-id uint))
    (map-get? pools { pool-id: pool-id })
)

;; Get contribution information for a specific contributor
(define-read-only (get-contribution-info (pool-id uint) (contributor principal))
    (map-get? contributions { pool-id: pool-id, contributor: contributor })
)

;; Get pool statistics
(define-read-only (get-pool-stats (pool-id uint))
    (map-get? pool-stats { pool-id: pool-id })
)

;; Check if address is pool admin
(define-read-only (check-pool-admin (pool-id uint) (address principal))
    (is-pool-admin pool-id address)
)

;; Get total number of pools created
(define-read-only (get-total-pools)
    (var-get total-pools-created)
)

;; Get total funds pooled across all pools
(define-read-only (get-total-funds-pooled)
    (var-get total-funds-pooled)
)

;; Get next pool ID that will be assigned
(define-read-only (get-next-pool-id)
    (var-get next-pool-id)
)

;; Get contract owner
(define-read-only (get-contract-owner)
    contract-owner
)

;; title: fire-relief-pool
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

