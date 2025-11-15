;; Clinical Laboratory Quality Control Failure Investigation Contract
;; This contract manages the complete lifecycle of QC failures in clinical laboratories
;; including documentation, investigation, corrective actions, and prevention

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-FAILURE-NOT-FOUND (err u101))
(define-constant ERR-INVALID-FAILURE-ID (err u102))
(define-constant ERR-ALREADY-INVESTIGATED (err u103))
(define-constant ERR-INVALID-STATUS (err u104))
(define-constant ERR-ACTION-NOT-FOUND (err u105))
(define-constant ERR-ALREADY-VERIFIED (err u106))
(define-constant ERR-INVALID-ACTION-ID (err u107))
(define-constant ERR-PREVENTION-EXISTS (err u108))
(define-constant ERR-INVALID-PARAMETERS (err u109))

;; Data Variables
(define-data-var failure-counter uint u0)
(define-data-var investigation-counter uint u0)
(define-data-var action-counter uint u0)
(define-data-var verification-counter uint u0)
(define-data-var prevention-counter uint u0)

;; Data Maps

;; QC Failure Records
(define-map qc-failures
    { failure-id: uint }
    {
        laboratory-id: principal,
        test-system: (string-ascii 100),
        control-lot: (string-ascii 50),
        failure-type: (string-ascii 100),
        expected-value: (string-ascii 100),
        observed-value: (string-ascii 100),
        failure-date: uint,
        status: (string-ascii 20),
        investigator: principal,
        created-at: uint
    }
)

;; Investigation Records
(define-map investigations
    { investigation-id: uint }
    {
        failure-id: uint,
        root-cause: (string-ascii 200),
        investigation-method: (string-ascii 100),
        findings: (string-ascii 300),
        investigation-date: uint,
        investigator: principal,
        created-at: uint
    }
)

;; Corrective Actions
(define-map corrective-actions
    { action-id: uint }
    {
        failure-id: uint,
        action-description: (string-ascii 300),
        responsible-party: principal,
        implementation-date: uint,
        status: (string-ascii 20),
        verified: bool,
        created-at: uint
    }
)

;; Resolution Verifications
(define-map verifications
    { verification-id: uint }
    {
        action-id: uint,
        verification-method: (string-ascii 100),
        verification-result: (string-ascii 200),
        effective: bool,
        verification-date: uint,
        verifier: principal,
        created-at: uint
    }
)

;; Prevention Measures
(define-map prevention-measures
    { prevention-id: uint }
    {
        failure-id: uint,
        prevention-strategy: (string-ascii 300),
        implementation-status: (string-ascii 20),
        implemented-by: principal,
        implementation-date: uint,
        created-at: uint
    }
)

;; Authorization mapping
(define-map authorized-investigators principal bool)

;; Failure to Investigation mapping
(define-map failure-investigation-map { failure-id: uint } uint)

;; Failure to Actions mapping (tracks action count per failure)
(define-map failure-action-count { failure-id: uint } uint)

;; Action to Verification mapping
(define-map action-verification-map { action-id: uint } uint)

;; Read-only functions

(define-read-only (get-qc-failure (failure-id uint))
    (map-get? qc-failures { failure-id: failure-id })
)

(define-read-only (get-investigation (investigation-id uint))
    (map-get? investigations { investigation-id: investigation-id })
)

(define-read-only (get-corrective-action (action-id uint))
    (map-get? corrective-actions { action-id: action-id })
)

(define-read-only (get-verification (verification-id uint))
    (map-get? verifications { verification-id: verification-id })
)

(define-read-only (get-prevention-measure (prevention-id uint))
    (map-get? prevention-measures { prevention-id: prevention-id })
)

(define-read-only (get-failure-investigation (failure-id uint))
    (map-get? failure-investigation-map { failure-id: failure-id })
)

(define-read-only (get-action-verification (action-id uint))
    (map-get? action-verification-map { action-id: action-id })
)

(define-read-only (get-failure-action-count (failure-id uint))
    (default-to u0 (map-get? failure-action-count { failure-id: failure-id }))
)

(define-read-only (is-authorized (investigator principal))
    (or 
        (is-eq investigator CONTRACT-OWNER)
        (default-to false (map-get? authorized-investigators investigator))
    )
)

(define-read-only (get-failure-counter)
    (var-get failure-counter)
)

(define-read-only (get-investigation-counter)
    (var-get investigation-counter)
)

(define-read-only (get-action-counter)
    (var-get action-counter)
)

;; Private functions

(define-private (is-valid-status (status (string-ascii 20)))
    (or 
        (is-eq status "pending")
        (is-eq status "investigating")
        (is-eq status "resolved")
        (is-eq status "closed")
    )
)

(define-private (is-valid-action-status (status (string-ascii 20)))
    (or 
        (is-eq status "planned")
        (is-eq status "in-progress")
        (is-eq status "completed")
    )
)

;; Public functions

;; Authorize investigator
(define-public (authorize-investigator (investigator principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (ok (map-set authorized-investigators investigator true))
    )
)

;; Revoke investigator authorization
(define-public (revoke-investigator (investigator principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (ok (map-set authorized-investigators investigator false))
    )
)

;; Document QC Failure
(define-public (document-qc-failure
    (test-system (string-ascii 100))
    (control-lot (string-ascii 50))
    (failure-type (string-ascii 100))
    (expected-value (string-ascii 100))
    (observed-value (string-ascii 100))
    (failure-date uint)
)
    (let
        (
            (failure-id (+ (var-get failure-counter) u1))
        )
        (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (> (len test-system) u0) ERR-INVALID-PARAMETERS)
        (asserts! (> (len control-lot) u0) ERR-INVALID-PARAMETERS)
        
        (map-set qc-failures
            { failure-id: failure-id }
            {
                laboratory-id: tx-sender,
                test-system: test-system,
                control-lot: control-lot,
                failure-type: failure-type,
                expected-value: expected-value,
                observed-value: observed-value,
                failure-date: failure-date,
                status: "pending",
                investigator: tx-sender,
                created-at: block-height
            }
        )
        (var-set failure-counter failure-id)
        (ok failure-id)
    )
)

;; Investigate Failure
(define-public (investigate-failure
    (failure-id uint)
    (root-cause (string-ascii 200))
    (investigation-method (string-ascii 100))
    (findings (string-ascii 300))
)
    (let
        (
            (failure (unwrap! (get-qc-failure failure-id) ERR-FAILURE-NOT-FOUND))
            (investigation-id (+ (var-get investigation-counter) u1))
        )
        (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (is-none (map-get? failure-investigation-map { failure-id: failure-id })) ERR-ALREADY-INVESTIGATED)
        (asserts! (> (len root-cause) u0) ERR-INVALID-PARAMETERS)
        
        (map-set investigations
            { investigation-id: investigation-id }
            {
                failure-id: failure-id,
                root-cause: root-cause,
                investigation-method: investigation-method,
                findings: findings,
                investigation-date: block-height,
                investigator: tx-sender,
                created-at: block-height
            }
        )
        
        (map-set failure-investigation-map { failure-id: failure-id } investigation-id)
        
        (map-set qc-failures
            { failure-id: failure-id }
            (merge failure { status: "investigating" })
        )
        
        (var-set investigation-counter investigation-id)
        (ok investigation-id)
    )
)

;; Implement Corrective Action
(define-public (implement-corrective-action
    (failure-id uint)
    (action-description (string-ascii 300))
    (responsible-party principal)
)
    (let
        (
            (failure (unwrap! (get-qc-failure failure-id) ERR-FAILURE-NOT-FOUND))
            (action-id (+ (var-get action-counter) u1))
            (current-count (get-failure-action-count failure-id))
        )
        (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (> (len action-description) u0) ERR-INVALID-PARAMETERS)
        
        (map-set corrective-actions
            { action-id: action-id }
            {
                failure-id: failure-id,
                action-description: action-description,
                responsible-party: responsible-party,
                implementation-date: block-height,
                status: "planned",
                verified: false,
                created-at: block-height
            }
        )
        
        (map-set failure-action-count { failure-id: failure-id } (+ current-count u1))
        (var-set action-counter action-id)
        (ok action-id)
    )
)

;; Update Corrective Action Status
(define-public (update-action-status
    (action-id uint)
    (new-status (string-ascii 20))
)
    (let
        (
            (action (unwrap! (get-corrective-action action-id) ERR-ACTION-NOT-FOUND))
        )
        (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (is-valid-action-status new-status) ERR-INVALID-STATUS)
        
        (map-set corrective-actions
            { action-id: action-id }
            (merge action { status: new-status })
        )
        (ok true)
    )
)

;; Verify Resolution
(define-public (verify-resolution
    (action-id uint)
    (verification-method (string-ascii 100))
    (verification-result (string-ascii 200))
    (effective bool)
)
    (let
        (
            (action (unwrap! (get-corrective-action action-id) ERR-ACTION-NOT-FOUND))
            (verification-id (+ (var-get verification-counter) u1))
        )
        (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get verified action) false) ERR-ALREADY-VERIFIED)
        (asserts! (> (len verification-method) u0) ERR-INVALID-PARAMETERS)
        
        (map-set verifications
            { verification-id: verification-id }
            {
                action-id: action-id,
                verification-method: verification-method,
                verification-result: verification-result,
                effective: effective,
                verification-date: block-height,
                verifier: tx-sender,
                created-at: block-height
            }
        )
        
        (map-set corrective-actions
            { action-id: action-id }
            (merge action { verified: true, status: "completed" })
        )
        
        (map-set action-verification-map { action-id: action-id } verification-id)
        
        ;; Update failure status if effective
        (if effective
            (let
                (
                    (failure (unwrap! (get-qc-failure (get failure-id action)) ERR-FAILURE-NOT-FOUND))
                )
                (map-set qc-failures
                    { failure-id: (get failure-id action) }
                    (merge failure { status: "resolved" })
                )
            )
            true
        )
        
        (var-set verification-counter verification-id)
        (ok verification-id)
    )
)

;; Implement Prevention Measure
(define-public (implement-prevention
    (failure-id uint)
    (prevention-strategy (string-ascii 300))
)
    (let
        (
            (failure (unwrap! (get-qc-failure failure-id) ERR-FAILURE-NOT-FOUND))
            (prevention-id (+ (var-get prevention-counter) u1))
        )
        (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (> (len prevention-strategy) u0) ERR-INVALID-PARAMETERS)
        
        (map-set prevention-measures
            { prevention-id: prevention-id }
            {
                failure-id: failure-id,
                prevention-strategy: prevention-strategy,
                implementation-status: "planned",
                implemented-by: tx-sender,
                implementation-date: block-height,
                created-at: block-height
            }
        )
        
        (var-set prevention-counter prevention-id)
        (ok prevention-id)
    )
)

;; Update Prevention Status
(define-public (update-prevention-status
    (prevention-id uint)
    (new-status (string-ascii 20))
)
    (let
        (
            (prevention (unwrap! (get-prevention-measure prevention-id) ERR-ACTION-NOT-FOUND))
        )
        (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
        
        (map-set prevention-measures
            { prevention-id: prevention-id }
            (merge prevention { implementation-status: new-status })
        )
        (ok true)
    )
)

;; Close Failure
(define-public (close-failure (failure-id uint))
    (let
        (
            (failure (unwrap! (get-qc-failure failure-id) ERR-FAILURE-NOT-FOUND))
        )
        (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status failure) "resolved") ERR-INVALID-STATUS)
        
        (map-set qc-failures
            { failure-id: failure-id }
            (merge failure { status: "closed" })
        )
        (ok true)
    )
)


;; title: qc-failure-investigator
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

