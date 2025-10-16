;; Emergency Claims Contract
;; Handles fire damage claims and disbursements from relief pools
;; Works in conjunction with the fire-relief-pool contract

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-insufficient-funds (err u202))
(define-constant err-claim-exists (err u203))
(define-constant err-invalid-amount (err u204))
(define-constant err-unauthorized (err u205))
(define-constant err-claim-expired (err u206))
(define-constant err-cooling-period (err u207))
(define-constant err-invalid-status (err u208))
(define-constant err-max-claims-reached (err u209))

;; Claim status constants
(define-constant status-pending u0)
(define-constant status-under-review u1)
(define-constant status-verified u2)
(define-constant status-approved u3)
(define-constant status-paid u4)
(define-constant status-rejected u5)
(define-constant status-expired u6)

;; Data Variables
(define-data-var next-claim-id uint u1)
(define-data-var total-claims-submitted uint u0)
(define-data-var total-claims-approved uint u0)
(define-data-var total-funds-disbursed uint u0)
(define-data-var claim-review-period uint u1440) ;; blocks (~10 days)
(define-data-var cooling-off-period uint u2016) ;; blocks (~2 weeks)
(define-data-var max-claims-per-address uint u3)

;; Data Maps
;; Main claims storage
(define-map claims
    { claim-id: uint }
    {
        pool-id: uint,
        claimant: principal,
        amount-requested: uint,
        amount-approved: uint,
        fire-incident-date: uint,
        claim-submitted: uint,
        description: (string-ascii 500),
        evidence-hash: (string-ascii 64),
        status: uint,
        verified-by: (optional principal),
        verification-date: (optional uint),
        payout-date: (optional uint),
        last-updated: uint
    }
)

;; Claim verifiers (authorized personnel)
(define-map claim-verifiers
    { verifier: principal }
    { is-authorized: bool, verification-count: uint }
)

;; Claimant history
(define-map claimant-history
    { claimant: principal }
    {
        total-claims: uint,
        approved-claims: uint,
        total-received: uint,
        last-claim-date: uint,
        first-claim-date: uint
    }
)

;; Pool claim statistics
(define-map pool-claim-stats
    { pool-id: uint }
    {
        total-claims: uint,
        approved-claims: uint,
        total-disbursed: uint,
        last-claim-date: uint
    }
)

;; Evidence verification
(define-map evidence-verification
    { claim-id: uint }
    {
        fire-dept-verified: bool,
        photos-verified: bool,
        damage-assessment: (optional uint),
        verification-notes: (string-ascii 200)
    }
)

;; Private Functions

;; Check if caller is authorized verifier
(define-private (is-authorized-verifier (caller principal))
    (default-to false 
        (get is-authorized 
            (map-get? claim-verifiers { verifier: caller })))
)

;; Check if claimant is in cooling-off period
(define-private (in-cooling-period (claimant principal))
    (let 
        (
            (history (map-get? claimant-history { claimant: claimant }))
            (last-claim (default-to u0 (get last-claim-date history)))
        )
        (< (- burn-block-height last-claim) (var-get cooling-off-period))
    )
)

;; Update claimant history
(define-private (update-claimant-history (claimant principal) (amount uint) (approved bool))
    (let 
        (
            (current-history (default-to 
                { total-claims: u0, approved-claims: u0, total-received: u0, 
                  last-claim-date: u0, first-claim-date: u0 }
                (map-get? claimant-history { claimant: claimant })))
        )
        (map-set claimant-history
            { claimant: claimant }
            {
                total-claims: (+ (get total-claims current-history) u1),
                approved-claims: (if approved 
                                   (+ (get approved-claims current-history) u1)
                                   (get approved-claims current-history)),
                total-received: (if approved 
                                  (+ (get total-received current-history) amount)
                                  (get total-received current-history)),
                last-claim-date: burn-block-height,
                first-claim-date: (if (is-eq (get total-claims current-history) u0)
                                    burn-block-height
                                    (get first-claim-date current-history))
            }
        )
    )
)

;; Update pool claim statistics
(define-private (update-pool-stats (pool-id uint) (amount uint) (approved bool))
    (let 
        (
            (current-stats (default-to 
                { total-claims: u0, approved-claims: u0, 
                  total-disbursed: u0, last-claim-date: u0 }
                (map-get? pool-claim-stats { pool-id: pool-id })))
        )
        (map-set pool-claim-stats
            { pool-id: pool-id }
            {
                total-claims: (+ (get total-claims current-stats) u1),
                approved-claims: (if approved 
                                   (+ (get approved-claims current-stats) u1)
                                   (get approved-claims current-stats)),
                total-disbursed: (if approved 
                                   (+ (get total-disbursed current-stats) amount)
                                   (get total-disbursed current-stats)),
                last-claim-date: burn-block-height
            }
        )
    )
)

;; Public Functions

;; Submit a fire damage claim
(define-public (submit-claim 
    (pool-id uint)
    (amount-requested uint)
    (fire-incident-date uint)
    (description (string-ascii 500))
    (evidence-hash (string-ascii 64))
)
    (let 
        (
            (claim-id (var-get next-claim-id))
            (caller tx-sender)
            (claimant-info (map-get? claimant-history { claimant: caller }))
        )
        ;; Validate claim amount
        (asserts! (> amount-requested u0) err-invalid-amount)
        
        ;; Check cooling-off period
        (asserts! (not (in-cooling-period caller)) err-cooling-period)
        
        ;; Check maximum claims per address
        (asserts! (<= (default-to u0 (get total-claims claimant-info)) (var-get max-claims-per-address)) 
                  err-max-claims-reached)
        
        ;; Validate fire incident date (not in future)
        (asserts! (<= fire-incident-date burn-block-height) err-invalid-amount)
        
        ;; Create the claim
        (map-set claims
            { claim-id: claim-id }
            {
                pool-id: pool-id,
                claimant: caller,
                amount-requested: amount-requested,
                amount-approved: u0,
                fire-incident-date: fire-incident-date,
                claim-submitted: burn-block-height,
                description: description,
                evidence-hash: evidence-hash,
                status: status-pending,
                verified-by: none,
                verification-date: none,
                payout-date: none,
                last-updated: burn-block-height
            }
        )
        
        ;; Initialize evidence verification record
        (map-set evidence-verification
            { claim-id: claim-id }
            {
                fire-dept-verified: false,
                photos-verified: false,
                damage-assessment: none,
                verification-notes: ""
            }
        )
        
        ;; Update statistics
        (update-claimant-history caller u0 false)
        (update-pool-stats pool-id u0 false)
        
        ;; Update global counters
        (var-set next-claim-id (+ claim-id u1))
        (var-set total-claims-submitted (+ (var-get total-claims-submitted) u1))
        
        (ok claim-id)
    )
)

;; Verify and approve/reject a claim
(define-public (verify-claim 
    (claim-id uint)
    (new-status uint)
    (approved-amount uint)
    (verification-notes (string-ascii 200))
)
    (let 
        (
            (caller tx-sender)
            (claim-info (unwrap! (map-get? claims { claim-id: claim-id }) err-not-found))
            (current-evidence (unwrap! (map-get? evidence-verification { claim-id: claim-id }) err-not-found))
        )
        ;; Check if caller is authorized verifier or contract owner
        (asserts! (or (is-eq caller contract-owner) (is-authorized-verifier caller)) err-unauthorized)
        
        ;; Validate status transition
        (asserts! (and (>= new-status status-under-review) (<= new-status status-rejected)) err-invalid-status)
        
        ;; Validate approved amount if approving
        (if (is-eq new-status status-approved)
            (asserts! (and (> approved-amount u0) (<= approved-amount (get amount-requested claim-info))) err-invalid-amount)
            true
        )
        
        ;; Update claim status
        (map-set claims
            { claim-id: claim-id }
            (merge claim-info
                {
                    status: new-status,
                    amount-approved: approved-amount,
                    verified-by: (some caller),
                    verification-date: (some burn-block-height),
                    last-updated: burn-block-height
                }
            )
        )
        
        ;; Update evidence verification
        (map-set evidence-verification
            { claim-id: claim-id }
            (merge current-evidence
                {
                    verification-notes: verification-notes,
                    damage-assessment: (if (> approved-amount u0) (some approved-amount) none)
                }
            )
        )
        
        ;; Update verifier count
        (let 
            (
                (verifier-info (default-to 
                    { is-authorized: true, verification-count: u0 }
                    (map-get? claim-verifiers { verifier: caller })))
            )
            (map-set claim-verifiers
                { verifier: caller }
                (merge verifier-info
                    { verification-count: (+ (get verification-count verifier-info) u1) }
                )
            )
        )
        
        ;; Update statistics if approved
        (if (is-eq new-status status-approved)
            (begin
                (var-set total-claims-approved (+ (var-get total-claims-approved) u1))
                (update-claimant-history (get claimant claim-info) approved-amount true)
                (update-pool-stats (get pool-id claim-info) approved-amount true)
            )
            true
        )
        
        (ok new-status)
    )
)

;; Process payout for approved claim (requires external pool withdrawal)
(define-public (process-payout (claim-id uint))
    (let 
        (
            (caller tx-sender)
            (claim-info (unwrap! (map-get? claims { claim-id: claim-id }) err-not-found))
        )
        ;; Validate claim is approved
        (asserts! (is-eq (get status claim-info) status-approved) err-invalid-status)
        
        ;; Only contract owner or authorized verifier can process payouts
        (asserts! (or (is-eq caller contract-owner) (is-authorized-verifier caller)) err-unauthorized)
        
        ;; Update claim to paid status
        (map-set claims
            { claim-id: claim-id }
            (merge claim-info
                {
                    status: status-paid,
                    payout-date: (some burn-block-height),
                    last-updated: burn-block-height
                }
            )
        )
        
        ;; Update global disbursed funds counter
        (var-set total-funds-disbursed (+ (var-get total-funds-disbursed) (get amount-approved claim-info)))
        
        (ok (get amount-approved claim-info))
    )
)

;; Add authorized claim verifier (contract owner only)
(define-public (add-verifier (verifier principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set claim-verifiers
            { verifier: verifier }
            { is-authorized: true, verification-count: u0 }
        )
        
        (ok true)
    )
)

;; Remove claim verifier authorization (contract owner only)
(define-public (remove-verifier (verifier principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set claim-verifiers
            { verifier: verifier }
            { is-authorized: false, verification-count: u0 }
        )
        
        (ok true)
    )
)

;; Update evidence verification details
(define-public (update-evidence-verification 
    (claim-id uint)
    (fire-dept-verified bool)
    (photos-verified bool)
    (notes (string-ascii 200))
)
    (let 
        (
            (caller tx-sender)
            (current-evidence (unwrap! (map-get? evidence-verification { claim-id: claim-id }) err-not-found))
        )
        ;; Only authorized verifiers can update evidence
        (asserts! (or (is-eq caller contract-owner) (is-authorized-verifier caller)) err-unauthorized)
        
        (map-set evidence-verification
            { claim-id: claim-id }
            (merge current-evidence
                {
                    fire-dept-verified: fire-dept-verified,
                    photos-verified: photos-verified,
                    verification-notes: notes
                }
            )
        )
        
        (ok true)
    )
)

;; Set system parameters (contract owner only)
(define-public (set-system-params 
    (review-period uint)
    (cooling-period uint)
    (max-claims uint)
)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (var-set claim-review-period review-period)
        (var-set cooling-off-period cooling-period)
        (var-set max-claims-per-address max-claims)
        
        (ok true)
    )
)

;; Read-only Functions

;; Get claim information
(define-read-only (get-claim-info (claim-id uint))
    (map-get? claims { claim-id: claim-id })
)

;; Get claimant history
(define-read-only (get-claimant-history (claimant principal))
    (map-get? claimant-history { claimant: claimant })
)

;; Get pool claim statistics
(define-read-only (get-pool-claim-stats (pool-id uint))
    (map-get? pool-claim-stats { pool-id: pool-id })
)

;; Get evidence verification details
(define-read-only (get-evidence-verification (claim-id uint))
    (map-get? evidence-verification { claim-id: claim-id })
)

;; Check if verifier is authorized
(define-read-only (check-verifier-authorization (verifier principal))
    (is-authorized-verifier verifier)
)

;; Get verifier information
(define-read-only (get-verifier-info (verifier principal))
    (map-get? claim-verifiers { verifier: verifier })
)

;; Get total claims statistics
(define-read-only (get-total-claims-stats)
    {
        total-submitted: (var-get total-claims-submitted),
        total-approved: (var-get total-claims-approved),
        total-disbursed: (var-get total-funds-disbursed),
        next-claim-id: (var-get next-claim-id)
    }
)

;; Get system parameters
(define-read-only (get-system-params)
    {
        review-period: (var-get claim-review-period),
        cooling-period: (var-get cooling-off-period),
        max-claims-per-address: (var-get max-claims-per-address)
    }
)

;; Check if claimant can submit new claim
(define-read-only (can-submit-claim (claimant principal))
    (let 
        (
            (history (map-get? claimant-history { claimant: claimant }))
            (total-claims (default-to u0 (get total-claims history)))
        )
        (and 
            (not (in-cooling-period claimant))
            (< total-claims (var-get max-claims-per-address))
        )
    )
)

;; Get contract owner
(define-read-only (get-contract-owner)
    contract-owner
)

;; title: emergency-claims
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

