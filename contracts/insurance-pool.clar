;; Insurance Pool Smart Contract
;; Collective insurance coverage with automated parametric claim payouts
;; Community-driven insurance with risk pooling and transparent governance

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-POOL-NOT-FOUND (err u101))
(define-constant ERR-MEMBER-NOT-FOUND (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-POOL-NOT-ACTIVE (err u104))
(define-constant ERR-CLAIM-NOT-VALID (err u105))
(define-constant ERR-INVALID-AMOUNT (err u106))
(define-constant ERR-ALREADY-MEMBER (err u107))
(define-constant ERR-PARAMETER-INVALID (err u108))
(define-constant ERR-CLAIM-ALREADY-PROCESSED (err u109))
(define-constant ERR-INSUFFICIENT-RESERVES (err u110))
(define-constant ERR-WITHDRAWAL-NOT-ALLOWED (err u111))

;; Pool Status Constants
(define-constant POOL-STATUS-ACTIVE u1)
(define-constant POOL-STATUS-SUSPENDED u2)
(define-constant POOL-STATUS-CLOSED u3)
(define-constant POOL-STATUS-EMERGENCY u4)

;; Risk Categories
(define-constant RISK-NATURAL-DISASTER u1)
(define-constant RISK-AGRICULTURAL u2)
(define-constant RISK-TRAVEL u3)
(define-constant RISK-BUSINESS u4)
(define-constant RISK-HEALTH u5)
(define-constant RISK-CYBER u6)

;; Claim Status
(define-constant CLAIM-PENDING u1)
(define-constant CLAIM-APPROVED u2)
(define-constant CLAIM-REJECTED u3)
(define-constant CLAIM-PAID u4)

;; Platform Configuration
(define-constant MIN-POOL-SIZE u5) ;; Minimum 5 members
(define-constant MAX-POOL-SIZE u1000) ;; Maximum 1000 members
(define-constant MIN-PREMIUM u100000) ;; 0.1 STX minimum
(define-constant RESERVE-RATIO u2000) ;; 20% reserve ratio (2000/10000)
(define-constant PLATFORM-FEE-RATE u50) ;; 0.5% platform fee (50/10000)

;; Data Variables
(define-data-var pool-counter uint u0)
(define-data-var claim-counter uint u0)
(define-data-var total-pools-value uint u0)
(define-data-var platform-reserves uint u0)
(define-data-var total-claims-paid uint u0)

;; Data Maps

;; Insurance Pools
(define-map insurance-pools
    uint ;; pool-id
    {
        name: (string-ascii 64),
        description: (string-ascii 256),
        risk-category: uint,
        premium-rate: uint, ;; per 10000 (e.g., 100 = 1%)
        coverage-limit: uint,
        minimum-premium: uint,
        maximum-coverage: uint,
        pool-creator: principal,
        creation-date: uint,
        status: uint,
        member-count: uint,
        total-premiums: uint,
        total-reserves: uint,
        total-claims-paid: uint,
        parametric-trigger: (string-ascii 128),
        trigger-threshold: uint,
        oracle-source: (string-ascii 64)
    }
)

;; Pool Members
(define-map pool-members
    {pool-id: uint, member: principal}
    {
        join-date: uint,
        premium-paid: uint,
        coverage-amount: uint,
        risk-score: uint, ;; 0-100 risk assessment
        last-premium-date: uint,
        is-active: bool,
        claims-count: uint,
        total-claims-received: uint
    }
)

;; Claims
(define-map claims
    uint ;; claim-id
    {
        pool-id: uint,
        claimant: principal,
        claim-amount: uint,
        claim-date: uint,
        incident-date: uint,
        trigger-value: uint,
        evidence-hash: (buff 32),
        status: uint,
        processed-date: (optional uint),
        processor: (optional principal),
        payout-amount: uint,
        notes: (string-ascii 256)
    }
)

;; Pool Governance
(define-map pool-governance
    uint ;; pool-id
    {
        governance-token-total: uint,
        voting-power-threshold: uint, ;; minimum tokens to vote
        proposal-threshold: uint, ;; minimum tokens to propose
        voting-period: uint, ;; blocks for voting
        execution-delay: uint, ;; blocks before execution
        governance-active: bool
    }
)

;; Member Governance Tokens
(define-map member-governance-tokens
    {pool-id: uint, member: principal}
    uint ;; token amount
)

;; Risk Parameters
(define-map risk-parameters
    {pool-id: uint, parameter-name: (string-ascii 32)}
    {
        value: uint,
        last-updated: uint,
        updated-by: principal
    }
)

;; Oracle Data
(define-map oracle-data
    {pool-id: uint, data-point: (string-ascii 32)}
    {
        value: uint,
        timestamp: uint,
        source: (string-ascii 32),
        verified: bool
    }
)

;; Pool Performance Metrics
(define-map pool-metrics
    uint ;; pool-id
    {
        loss-ratio: uint, ;; claims/premiums * 10000
        member-satisfaction: uint, ;; 0-100 score
        claims-processing-time: uint, ;; average blocks
        reserve-adequacy: uint, ;; reserves/expected-claims * 10000
        growth-rate: uint ;; member growth rate * 100
    }
)

;; Premium Payment History
(define-map premium-payments
    {pool-id: uint, member: principal, payment-id: uint}
    {
        amount: uint,
        payment-date: uint,
        coverage-period-start: uint,
        coverage-period-end: uint,
        auto-renewal: bool
    }
)

;; Public Functions

;; Create insurance pool
(define-public (create-pool
    (name (string-ascii 64))
    (description (string-ascii 256))
    (risk-category uint)
    (premium-rate uint)
    (coverage-limit uint)
    (minimum-premium uint)
    (maximum-coverage uint)
    (parametric-trigger (string-ascii 128))
    (trigger-threshold uint)
    (oracle-source (string-ascii 64))
    )
    (let
        (
            (pool-id (+ (var-get pool-counter) u1))
        )
        ;; Validate inputs
        (asserts! (and (>= risk-category u1) (<= risk-category u6)) ERR-PARAMETER-INVALID)
        (asserts! (>= minimum-premium MIN-PREMIUM) ERR-PARAMETER-INVALID)
        (asserts! (> coverage-limit u0) ERR-PARAMETER-INVALID)
        (asserts! (> premium-rate u0) ERR-PARAMETER-INVALID)
        
        ;; Create pool
        (map-set insurance-pools pool-id {
            name: name,
            description: description,
            risk-category: risk-category,
            premium-rate: premium-rate,
            coverage-limit: coverage-limit,
            minimum-premium: minimum-premium,
            maximum-coverage: maximum-coverage,
            pool-creator: tx-sender,
            creation-date: stacks-block-height,
            status: POOL-STATUS-ACTIVE,
            member-count: u0,
            total-premiums: u0,
            total-reserves: u0,
            total-claims-paid: u0,
            parametric-trigger: parametric-trigger,
            trigger-threshold: trigger-threshold,
            oracle-source: oracle-source
        })
        
        ;; Initialize governance
        (map-set pool-governance pool-id {
            governance-token-total: u0,
            voting-power-threshold: u100, ;; 1% of tokens
            proposal-threshold: u500, ;; 5% of tokens
            voting-period: u1440, ;; ~10 days
            execution-delay: u144, ;; ~1 day
            governance-active: false ;; activate when min size reached
        })
        
        ;; Initialize metrics
        (map-set pool-metrics pool-id {
            loss-ratio: u0,
            member-satisfaction: u5000, ;; 50% initial
            claims-processing-time: u0,
            reserve-adequacy: u10000, ;; 100% initial
            growth-rate: u0
        })
        
        ;; Update counter
        (var-set pool-counter pool-id)
        
        (ok pool-id)
    )
)

;; Join insurance pool
(define-public (join-pool
    (pool-id uint)
    (coverage-amount uint)
    (risk-data (string-ascii 128))
    )
    (let
        (
            (pool (unwrap! (map-get? insurance-pools pool-id) ERR-POOL-NOT-FOUND))
            (existing-member (map-get? pool-members {pool-id: pool-id, member: tx-sender}))
            (premium-amount (calculate-member-premium pool-id coverage-amount risk-data))
        )
        ;; Validate membership
        (asserts! (is-none existing-member) ERR-ALREADY-MEMBER)
        (asserts! (is-eq (get status pool) POOL-STATUS-ACTIVE) ERR-POOL-NOT-ACTIVE)
        (asserts! (< (get member-count pool) MAX-POOL-SIZE) ERR-PARAMETER-INVALID)
        (asserts! (>= premium-amount (get minimum-premium pool)) ERR-INVALID-AMOUNT)
        (asserts! (<= coverage-amount (get maximum-coverage pool)) ERR-INVALID-AMOUNT)
        
        ;; Calculate platform fee and reserve
        (let
            (
                (platform-fee (/ (* premium-amount PLATFORM-FEE-RATE) u10000))
                (reserve-amount (/ (* premium-amount RESERVE-RATIO) u10000))
                (pool-contribution (- premium-amount platform-fee))
            )
            
            ;; Transfer premium
            (try! (stx-transfer? premium-amount tx-sender (as-contract tx-sender)))
            
            ;; Add member
            (map-set pool-members {pool-id: pool-id, member: tx-sender} {
                join-date: stacks-block-height,
                premium-paid: premium-amount,
                coverage-amount: coverage-amount,
                risk-score: (calculate-risk-score risk-data),
                last-premium-date: stacks-block-height,
                is-active: true,
                claims-count: u0,
                total-claims-received: u0
            })
            
            ;; Update pool statistics
            (map-set insurance-pools pool-id
                (merge pool {
                    member-count: (+ (get member-count pool) u1),
                    total-premiums: (+ (get total-premiums pool) pool-contribution),
                    total-reserves: (+ (get total-reserves pool) reserve-amount)
                })
            )
            
            ;; Issue governance tokens
            (let
                (
                    (governance-tokens (/ (* coverage-amount u100) (get coverage-limit pool)))
                    (current-tokens (default-to u0 (map-get? member-governance-tokens {pool-id: pool-id, member: tx-sender})))
                    (governance (unwrap-panic (map-get? pool-governance pool-id)))
                )
                (map-set member-governance-tokens {pool-id: pool-id, member: tx-sender}
                    (+ current-tokens governance-tokens)
                )
                
                ;; Update governance total
                (map-set pool-governance pool-id
                    (merge governance {
                        governance-token-total: (+ (get governance-token-total governance) governance-tokens),
                        governance-active: (>= (+ (get member-count pool) u1) MIN-POOL-SIZE)
                    })
                )
            )
            
            ;; Update platform reserves
            (var-set platform-reserves (+ (var-get platform-reserves) platform-fee))
            
            (ok true)
        )
    )
)

;; Submit parametric claim
(define-public (submit-claim
    (pool-id uint)
    (claim-amount uint)
    (incident-date uint)
    (trigger-value uint)
    (evidence-hash (buff 32))
    (notes (string-ascii 256))
    )
    (let
        (
            (pool (unwrap! (map-get? insurance-pools pool-id) ERR-POOL-NOT-FOUND))
            (member (unwrap! (map-get? pool-members {pool-id: pool-id, member: tx-sender}) ERR-MEMBER-NOT-FOUND))
            (claim-id (+ (var-get claim-counter) u1))
        )
        ;; Validate claim
        (asserts! (get is-active member) ERR-MEMBER-NOT-FOUND)
        (asserts! (is-eq (get status pool) POOL-STATUS-ACTIVE) ERR-POOL-NOT-ACTIVE)
        (asserts! (<= claim-amount (get coverage-amount member)) ERR-INVALID-AMOUNT)
        (asserts! (>= trigger-value (get trigger-threshold pool)) ERR-CLAIM-NOT-VALID)
        (asserts! (<= incident-date stacks-block-height) ERR-PARAMETER-INVALID)
        
        ;; Create claim
        (map-set claims claim-id {
            pool-id: pool-id,
            claimant: tx-sender,
            claim-amount: claim-amount,
            claim-date: stacks-block-height,
            incident-date: incident-date,
            trigger-value: trigger-value,
            evidence-hash: evidence-hash,
            status: CLAIM-PENDING,
            processed-date: none,
            processor: none,
            payout-amount: u0,
            notes: notes
        })
        
        ;; Process claim automatically if trigger met
        (if (>= trigger-value (get trigger-threshold pool))
            (begin (try! (process-parametric-claim claim-id)) true)
            true
        )
        
        ;; Update counter
        (var-set claim-counter claim-id)
        
        (ok claim-id)
    )
)

;; Process parametric claim (automated)
(define-public (process-parametric-claim (claim-id uint))
    (let
        (
            (claim (unwrap! (map-get? claims claim-id) ERR-CLAIM-NOT-VALID))
            (pool (unwrap! (map-get? insurance-pools (get pool-id claim)) ERR-POOL-NOT-FOUND))
            (member (unwrap! (map-get? pool-members {pool-id: (get pool-id claim), member: (get claimant claim)}) ERR-MEMBER-NOT-FOUND))
        )
        ;; Validate claim processing
        (asserts! (is-eq (get status claim) CLAIM-PENDING) ERR-CLAIM-ALREADY-PROCESSED)
        (asserts! (>= (get trigger-value claim) (get trigger-threshold pool)) ERR-CLAIM-NOT-VALID)
        (asserts! (>= (get total-reserves pool) (get claim-amount claim)) ERR-INSUFFICIENT-RESERVES)
        
        ;; Calculate payout amount (may be adjusted based on reserves)
        (let
            (
                (payout-amount (get claim-amount claim))
                (platform-fee (/ (* payout-amount PLATFORM-FEE-RATE) u10000))
                (net-payout (- payout-amount platform-fee))
            )
            
            ;; Transfer payout
            (try! (as-contract (stx-transfer? net-payout tx-sender (get claimant claim))))
            
            ;; Update claim status
            (map-set claims claim-id
                (merge claim {
                    status: CLAIM-PAID,
                    processed-date: (some stacks-block-height),
                    processor: (some tx-sender),
                    payout-amount: payout-amount
                })
            )
            
            ;; Update member statistics
            (map-set pool-members {pool-id: (get pool-id claim), member: (get claimant claim)}
                (merge member {
                    claims-count: (+ (get claims-count member) u1),
                    total-claims-received: (+ (get total-claims-received member) payout-amount)
                })
            )
            
            ;; Update pool statistics
            (map-set insurance-pools (get pool-id claim)
                (merge pool {
                    total-reserves: (- (get total-reserves pool) payout-amount),
                    total-claims-paid: (+ (get total-claims-paid pool) payout-amount)
                })
            )
            
            ;; Update platform statistics
            (var-set total-claims-paid (+ (var-get total-claims-paid) payout-amount))
            (var-set platform-reserves (+ (var-get platform-reserves) platform-fee))
            
            (ok payout-amount)
        )
    )
)

;; Update risk parameters (governance)
(define-public (update-risk-parameters
    (pool-id uint)
    (parameter-name (string-ascii 32))
    (new-value uint)
    )
    (let
        (
            (pool (unwrap! (map-get? insurance-pools pool-id) ERR-POOL-NOT-FOUND))
            (member-tokens (default-to u0 (map-get? member-governance-tokens {pool-id: pool-id, member: tx-sender})))
            (governance (unwrap! (map-get? pool-governance pool-id) ERR-POOL-NOT-FOUND))
        )
        ;; Validate governance rights
        (asserts! (get governance-active governance) ERR-NOT-AUTHORIZED)
        (asserts! (>= member-tokens (get proposal-threshold governance)) ERR-NOT-AUTHORIZED)
        
        ;; Update parameter
        (map-set risk-parameters {pool-id: pool-id, parameter-name: parameter-name} {
            value: new-value,
            last-updated: stacks-block-height,
            updated-by: tx-sender
        })
        
        (ok true)
    )
)

;; Calculate premium for member
(define-public (calculate-premium
    (pool-id uint)
    (coverage-amount uint)
    (risk-data (string-ascii 128))
    )
    (ok (calculate-member-premium pool-id coverage-amount risk-data))
)

;; Withdraw from pool (with notice period)
(define-public (withdraw-from-pool
    (pool-id uint)
    (withdrawal-amount uint)
    )
    (let
        (
            (pool (unwrap! (map-get? insurance-pools pool-id) ERR-POOL-NOT-FOUND))
            (member (unwrap! (map-get? pool-members {pool-id: pool-id, member: tx-sender}) ERR-MEMBER-NOT-FOUND))
        )
        ;; Validate withdrawal
        (asserts! (get is-active member) ERR-MEMBER-NOT-FOUND)
        (asserts! (<= withdrawal-amount (get premium-paid member)) ERR-INVALID-AMOUNT)
        
        ;; Simple withdrawal logic (in production, would have notice periods)
        (let
            (
                (platform-fee (/ (* withdrawal-amount PLATFORM-FEE-RATE) u10000))
                (net-withdrawal (- withdrawal-amount platform-fee))
            )
            
            ;; Transfer withdrawal amount
            (try! (as-contract (stx-transfer? net-withdrawal tx-sender tx-sender)))
            
            ;; Update member record
            (map-set pool-members {pool-id: pool-id, member: tx-sender}
                (merge member {
                    premium-paid: (- (get premium-paid member) withdrawal-amount),
                    is-active: (> (- (get premium-paid member) withdrawal-amount) u0)
                })
            )
            
            ;; Update pool reserves
            (map-set insurance-pools pool-id
                (merge pool {
                    total-reserves: (- (get total-reserves pool) net-withdrawal)
                })
            )
            
            (ok net-withdrawal)
        )
    )
)

;; Private Functions

;; Calculate member premium based on coverage and risk
(define-private (calculate-member-premium
    (pool-id uint)
    (coverage-amount uint)
    (risk-data (string-ascii 128))
    )
    (let
        (
            (pool (unwrap-panic (map-get? insurance-pools pool-id)))
            (base-premium (/ (* coverage-amount (get premium-rate pool)) u10000))
            (risk-multiplier (calculate-risk-score risk-data))
            (adjusted-premium (/ (* base-premium risk-multiplier) u50)) ;; normalize to 50 baseline
        )
        (if (> adjusted-premium (get minimum-premium pool))
            adjusted-premium
            (get minimum-premium pool)
        )
    )
)

;; Calculate risk score from data
(define-private (calculate-risk-score (risk-data (string-ascii 128)))
    ;; Simplified risk scoring (in production would use more sophisticated algorithms)
    (let
        (
            (data-length (len risk-data))
        )
        ;; Simple length-based risk score (placeholder)
        (if (> data-length u64)
            u75 ;; high risk
            (if (> data-length u32)
                u50 ;; medium risk
                u25 ;; low risk
            )
        )
    )
)

;; Read-Only Functions

;; Get pool information
(define-read-only (get-pool-info (pool-id uint))
    (map-get? insurance-pools pool-id)
)

;; Get member status
(define-read-only (get-member-status (pool-id uint) (member principal))
    (map-get? pool-members {pool-id: pool-id, member: member})
)

;; Get claim details
(define-read-only (get-claim-details (claim-id uint))
    (map-get? claims claim-id)
)

;; Get pool governance info
(define-read-only (get-pool-governance (pool-id uint))
    (map-get? pool-governance pool-id)
)

;; Get member governance tokens
(define-read-only (get-member-governance-tokens (pool-id uint) (member principal))
    (default-to u0 (map-get? member-governance-tokens {pool-id: pool-id, member: member}))
)

;; Get pool performance metrics
(define-read-only (get-pool-metrics (pool-id uint))
    (map-get? pool-metrics pool-id)
)

;; Get risk parameters
(define-read-only (get-risk-parameter (pool-id uint) (parameter-name (string-ascii 32)))
    (map-get? risk-parameters {pool-id: pool-id, parameter-name: parameter-name})
)

;; Get platform statistics
(define-read-only (get-platform-stats)
    {
        total-pools: (var-get pool-counter),
        total-claims: (var-get claim-counter),
        total-pools-value: (var-get total-pools-value),
        platform-reserves: (var-get platform-reserves),
        total-claims-paid: (var-get total-claims-paid)
    }
)

;; Check if parametric trigger is met
(define-read-only (check-parametric-trigger (pool-id uint) (current-value uint))
    (match (map-get? insurance-pools pool-id)
        pool (>= current-value (get trigger-threshold pool))
        false
    )
)

;; Calculate total coverage for pool
(define-read-only (calculate-total-coverage (pool-id uint))
    (match (map-get? insurance-pools pool-id)
        pool (* (get member-count pool) (get coverage-limit pool))
        u0
    )
)
