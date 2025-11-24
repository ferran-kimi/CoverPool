;; title: CoverPool
;; version: 1.0.0
;; summary: AMM pool providing liquidity for synthetic Bitcoin transaction insurance derivatives
;; description: An automated market maker that allows users to provide liquidity and trade
;;              insurance coverage against smart contract risks for Bitcoin transactions.

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_BALANCE (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_POOL_EMPTY (err u103))
(define-constant ERR_SLIPPAGE_TOO_HIGH (err u104))
(define-constant ERR_COVERAGE_NOT_FOUND (err u105))
(define-constant ERR_COVERAGE_EXPIRED (err u106))
(define-constant ERR_CLAIM_ALREADY_PROCESSED (err u107))
(define-constant ERR_INVALID_COVERAGE_PERIOD (err u108))
(define-constant ERR_INSUFFICIENT_LIQUIDITY (err u109))

;; Pool parameters
(define-constant FEE_BASIS_POINTS u30) ;; 0.3% fee
(define-constant BASIS_POINTS u10000)
(define-constant MIN_LIQUIDITY u1000)
(define-constant MAX_COVERAGE_PERIOD u52560) ;; ~1 year in blocks (assuming 10 min blocks)
(define-constant RISK_MULTIPLIER u150) ;; 1.5x base premium for risk

;; Data Variables
(define-data-var pool-stx-balance uint u0)
(define-data-var pool-coverage-tokens uint u0)
(define-data-var total-lp-tokens uint u0)
(define-data-var coverage-id-nonce uint u0)
(define-data-var paused bool false)

;; Data Maps
(define-map liquidity-providers
    principal
    {
        lp-tokens: uint,
        last-deposit-block: uint
    }
)

(define-map coverage-policies
    uint
    {
        holder: principal,
        coverage-amount: uint,
        premium-paid: uint,
        start-block: uint,
        end-block: uint,
        active: bool,
        claimed: bool
    }
)

(define-map user-coverage-ids
    principal
    (list 100 uint)
)

;; Read-only functions

(define-read-only (get-pool-balance)
    {
        stx-balance: (var-get pool-stx-balance),
        coverage-tokens: (var-get pool-coverage-tokens),
        total-lp-tokens: (var-get total-lp-tokens)
    }
)

(define-read-only (get-lp-balance (provider principal))
    (default-to
        { lp-tokens: u0, last-deposit-block: u0 }
        (map-get? liquidity-providers provider)
    )
)

(define-read-only (get-coverage-policy (coverage-id uint))
    (map-get? coverage-policies coverage-id)
)

(define-read-only (get-user-coverage-ids (user principal))
    (default-to (list) (map-get? user-coverage-ids user))
)

(define-read-only (calculate-premium (coverage-amount uint) (coverage-period uint))
    (let
        (
            (base-premium (/ (* coverage-amount coverage-period) u52560))
            (risk-adjusted (/ (* base-premium RISK_MULTIPLIER) u100))
        )
        risk-adjusted
    )
)

(define-read-only (calculate-lp-tokens (stx-amount uint))
    (let
        (
            (current-stx (var-get pool-stx-balance))
            (current-lp (var-get total-lp-tokens))
        )
        (if (is-eq current-lp u0)
            stx-amount
            (/ (* stx-amount current-lp) current-stx)
        )
    )
)

(define-read-only (is-paused)
    (var-get paused)
)

;; Private functions

(define-private (add-coverage-id-to-user (user principal) (coverage-id uint))
    (let
        (
            (current-ids (default-to (list) (map-get? user-coverage-ids user)))
        )
        (map-set user-coverage-ids user (unwrap-panic (as-max-len? (append current-ids coverage-id) u100)))
    )
)

;; Public functions

(define-public (add-liquidity (stx-amount uint))
    (let
        (
            (sender tx-sender)
            (current-stx (var-get pool-stx-balance))
            (lp-tokens-to-mint (calculate-lp-tokens stx-amount))
            (current-lp-data (get-lp-balance sender))
        )
        (asserts! (not (var-get paused)) ERR_UNAUTHORIZED)
        (asserts! (> stx-amount u0) ERR_INVALID_AMOUNT)

        ;; Transfer STX to contract
        (try! (stx-transfer? stx-amount sender (as-contract tx-sender)))

        ;; Update pool balance
        (var-set pool-stx-balance (+ current-stx stx-amount))
        (var-set total-lp-tokens (+ (var-get total-lp-tokens) lp-tokens-to-mint))

        ;; Update provider's LP tokens
        (map-set liquidity-providers sender {
            lp-tokens: (+ (get lp-tokens current-lp-data) lp-tokens-to-mint),
            last-deposit-block: stacks-block-height
        })

        (ok lp-tokens-to-mint)
    )
)

(define-public (remove-liquidity (lp-tokens uint))
    (let
        (
            (sender tx-sender)
            (current-lp-data (get-lp-balance sender))
            (total-lp (var-get total-lp-tokens))
            (pool-stx (var-get pool-stx-balance))
            (stx-to-return (/ (* lp-tokens pool-stx) total-lp))
        )
        (asserts! (>= (get lp-tokens current-lp-data) lp-tokens) ERR_INSUFFICIENT_BALANCE)
        (asserts! (> lp-tokens u0) ERR_INVALID_AMOUNT)
        (asserts! (> total-lp u0) ERR_POOL_EMPTY)
        (asserts! (>= pool-stx stx-to-return) ERR_INSUFFICIENT_LIQUIDITY)

        ;; Update provider's LP tokens
        (map-set liquidity-providers sender {
            lp-tokens: (- (get lp-tokens current-lp-data) lp-tokens),
            last-deposit-block: (get last-deposit-block current-lp-data)
        })

        ;; Update pool balances
        (var-set pool-stx-balance (- pool-stx stx-to-return))
        (var-set total-lp-tokens (- total-lp lp-tokens))

        ;; Transfer STX back to provider
        (try! (as-contract (stx-transfer? stx-to-return tx-sender sender)))

        (ok stx-to-return)
    )
)

(define-public (buy-coverage (coverage-amount uint) (coverage-period uint))
    (let
        (
            (sender tx-sender)
            (premium (calculate-premium coverage-amount coverage-period))
            (coverage-id (var-get coverage-id-nonce))
            (pool-stx (var-get pool-stx-balance))
        )
        (asserts! (not (var-get paused)) ERR_UNAUTHORIZED)
        (asserts! (> coverage-amount u0) ERR_INVALID_AMOUNT)
        (asserts! (and (> coverage-period u0) (<= coverage-period MAX_COVERAGE_PERIOD)) ERR_INVALID_COVERAGE_PERIOD)
        (asserts! (>= pool-stx coverage-amount) ERR_INSUFFICIENT_LIQUIDITY)

        ;; Transfer premium to contract
        (try! (stx-transfer? premium sender (as-contract tx-sender)))

        ;; Update pool balance with premium
        (var-set pool-stx-balance (+ pool-stx premium))

        ;; Create coverage policy
        (map-set coverage-policies coverage-id {
            holder: sender,
            coverage-amount: coverage-amount,
            premium-paid: premium,
            start-block: stacks-block-height,
            end-block: (+ stacks-block-height coverage-period),
            active: true,
            claimed: false
        })

        ;; Add coverage ID to user's list
        (add-coverage-id-to-user sender coverage-id)

        ;; Increment coverage ID nonce
        (var-set coverage-id-nonce (+ coverage-id u1))

        (ok coverage-id)
    )
)

(define-public (file-claim (coverage-id uint))
    (let
        (
            (sender tx-sender)
            (policy (unwrap! (map-get? coverage-policies coverage-id) ERR_COVERAGE_NOT_FOUND))
            (coverage-amount (get coverage-amount policy))
            (pool-stx (var-get pool-stx-balance))
        )
        (asserts! (is-eq sender (get holder policy)) ERR_UNAUTHORIZED)
        (asserts! (get active policy) ERR_COVERAGE_NOT_FOUND)
        (asserts! (not (get claimed policy)) ERR_CLAIM_ALREADY_PROCESSED)
        (asserts! (<= stacks-block-height (get end-block policy)) ERR_COVERAGE_EXPIRED)
        (asserts! (>= pool-stx coverage-amount) ERR_INSUFFICIENT_LIQUIDITY)

        ;; Mark coverage as claimed
        (map-set coverage-policies coverage-id
            (merge policy { active: false, claimed: true })
        )

        ;; Update pool balance
        (var-set pool-stx-balance (- pool-stx coverage-amount))

        ;; Transfer coverage amount to holder
        (try! (as-contract (stx-transfer? coverage-amount tx-sender sender)))

        (ok coverage-amount)
    )
)

(define-public (cancel-coverage (coverage-id uint))
    (let
        (
            (sender tx-sender)
            (policy (unwrap! (map-get? coverage-policies coverage-id) ERR_COVERAGE_NOT_FOUND))
            (blocks-remaining (- (get end-block policy) stacks-block-height))
            (total-blocks (- (get end-block policy) (get start-block policy)))
            (refund-amount (/ (* (get premium-paid policy) blocks-remaining) total-blocks))
        )
        (asserts! (is-eq sender (get holder policy)) ERR_UNAUTHORIZED)
        (asserts! (get active policy) ERR_COVERAGE_NOT_FOUND)
        (asserts! (< stacks-block-height (get end-block policy)) ERR_COVERAGE_EXPIRED)

        ;; Mark coverage as inactive
        (map-set coverage-policies coverage-id
            (merge policy { active: false })
        )

        ;; Transfer partial refund to holder
        (if (> refund-amount u0)
            (try! (as-contract (stx-transfer? refund-amount tx-sender sender)))
            true
        )

        (ok refund-amount)
    )
)

;; Admin functions

(define-public (toggle-pause)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set paused (not (var-get paused)))
        (ok (var-get paused))
    )
)

(define-public (emergency-withdraw)
    (let
        (
            (pool-stx (var-get pool-stx-balance))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (var-get paused) ERR_UNAUTHORIZED)
        (asserts! (> pool-stx u0) ERR_POOL_EMPTY)

        (var-set pool-stx-balance u0)
        (try! (as-contract (stx-transfer? pool-stx tx-sender CONTRACT_OWNER)))

        (ok pool-stx)
    )
)
