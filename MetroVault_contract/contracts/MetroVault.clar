;; title: MetroVault
;; version: 1.0.0
;; summary: Metropolitan growth derivative platform
;; description: Issues synthetic tokens pegged to global city expansion metrics,
;;              urban infrastructure deployment, and megacity economic acceleration indicators.

;; =============================================
;; TRAITS
;; =============================================

;; =============================================
;; TOKEN DEFINITIONS
;; =============================================

;; Synthetic Metro Token (sMETRO) - represents tokenized city growth derivatives
(define-fungible-token smetro)

;; =============================================
;; CONSTANTS
;; =============================================

;; Contract owner
(define-constant CONTRACT_OWNER tx-sender)

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_CITY (err u101))
(define-constant ERR_INSUFFICIENT_BALANCE (err u102))
(define-constant ERR_INVALID_AMOUNT (err u103))
(define-constant ERR_CITY_EXISTS (err u104))
(define-constant ERR_CITY_NOT_FOUND (err u105))
(define-constant ERR_ORACLE_NOT_SET (err u106))
(define-constant ERR_INVALID_METRIC (err u107))
(define-constant ERR_VAULT_PAUSED (err u108))
(define-constant ERR_INSUFFICIENT_COLLATERAL (err u109))
(define-constant ERR_POSITION_NOT_FOUND (err u110))
(define-constant ERR_BELOW_MIN_COLLATERAL (err u111))

;; Collateralization ratio (150% = 15000 basis points)
(define-constant MIN_COLLATERAL_RATIO u15000)
(define-constant BASIS_POINTS u10000)

;; Minimum deposit amount (in microSTX)
(define-constant MIN_DEPOSIT u1000000)

;; =============================================
;; DATA VARIABLES
;; =============================================

;; Contract pause state
(define-data-var vault-paused bool false)

;; Oracle address for price feeds
(define-data-var oracle-address (optional principal) none)

;; Global metrics
(define-data-var total-collateral-locked uint u0)
(define-data-var total-synthetic-minted uint u0)
(define-data-var city-count uint u0)

;; =============================================
;; DATA MAPS
;; =============================================

;; City registry - stores metropolitan area data
(define-map cities
    { city-id: uint }
    {
        name: (string-ascii 64),
        region: (string-ascii 32),
        growth-index: uint,           ;; Current growth index (basis points)
        infrastructure-score: uint,    ;; Infrastructure deployment score (0-10000)
        economic-acceleration: uint,   ;; Economic acceleration indicator (basis points)
        last-updated: uint,           ;; Block height of last update
        active: bool
    }
)

;; City name to ID mapping
(define-map city-name-to-id
    { name: (string-ascii 64) }
    { city-id: uint }
)

;; User vault positions
(define-map vault-positions
    { owner: principal, city-id: uint }
    {
        collateral-amount: uint,      ;; STX collateral deposited
        synthetic-minted: uint,       ;; sMETRO minted against this position
        entry-growth-index: uint,     ;; Growth index at position opening
        created-at: uint              ;; Block height when created
    }
)

;; User total balances across all cities
(define-map user-totals
    { owner: principal }
    {
        total-collateral: uint,
        total-minted: uint,
        position-count: uint
    }
)

;; Authorized operators (can update city metrics)
(define-map authorized-operators
    { operator: principal }
    { authorized: bool }
)

;; =============================================
;; PRIVATE FUNCTIONS
;; =============================================

;; Check if caller is contract owner
(define-private (is-owner)
    (is-eq tx-sender CONTRACT_OWNER)
)

;; Check if caller is authorized operator
(define-private (is-authorized-operator)
    (default-to false (get authorized (map-get? authorized-operators { operator: tx-sender })))
)

;; Calculate collateral ratio for a position
(define-private (calculate-collateral-ratio (collateral uint) (synthetic uint) (growth-index uint))
    (if (is-eq synthetic u0)
        u0
        (/ (* collateral BASIS_POINTS) (* synthetic (/ growth-index BASIS_POINTS)))
    )
)

;; Get city growth index or default
(define-private (get-city-growth-index (city-id uint))
    (default-to u10000 (get growth-index (map-get? cities { city-id: city-id })))
)

;; =============================================
;; PUBLIC FUNCTIONS
;; =============================================

;; Initialize a new city in the registry
(define-public (register-city
    (name (string-ascii 64))
    (region (string-ascii 32))
    (initial-growth-index uint)
    (initial-infrastructure-score uint)
    (initial-economic-acceleration uint))
    (let
        (
            (new-city-id (+ (var-get city-count) u1))
        )
        ;; Only owner or authorized operators can register cities
        (asserts! (or (is-owner) (is-authorized-operator)) ERR_UNAUTHORIZED)
        ;; Check city doesn't already exist
        (asserts! (is-none (map-get? city-name-to-id { name: name })) ERR_CITY_EXISTS)
        ;; Validate scores
        (asserts! (<= initial-infrastructure-score u10000) ERR_INVALID_METRIC)

        ;; Register the city
        (map-set cities
            { city-id: new-city-id }
            {
                name: name,
                region: region,
                growth-index: initial-growth-index,
                infrastructure-score: initial-infrastructure-score,
                economic-acceleration: initial-economic-acceleration,
                last-updated: stacks-block-height,
                active: true
            }
        )

        ;; Set name to ID mapping
        (map-set city-name-to-id { name: name } { city-id: new-city-id })

        ;; Increment city count
        (var-set city-count new-city-id)

        (ok new-city-id)
    )
)

;; Deposit collateral and mint synthetic tokens for a specific city
(define-public (open-position (city-id uint) (collateral-amount uint) (mint-amount uint))
    (let
        (
            (city (unwrap! (map-get? cities { city-id: city-id }) ERR_CITY_NOT_FOUND))
            (current-growth-index (get growth-index city))
            (existing-position (map-get? vault-positions { owner: tx-sender, city-id: city-id }))
            (user-total (default-to { total-collateral: u0, total-minted: u0, position-count: u0 }
                        (map-get? user-totals { owner: tx-sender })))
        )
        ;; Check vault is not paused
        (asserts! (not (var-get vault-paused)) ERR_VAULT_PAUSED)
        ;; Check city is active
        (asserts! (get active city) ERR_INVALID_CITY)
        ;; Check minimum deposit
        (asserts! (>= collateral-amount MIN_DEPOSIT) ERR_INVALID_AMOUNT)
        ;; Check no existing position (use add-collateral instead)
        (asserts! (is-none existing-position) ERR_CITY_EXISTS)
        ;; Check collateralization ratio
        (asserts! (>= (calculate-collateral-ratio collateral-amount mint-amount current-growth-index)
                      MIN_COLLATERAL_RATIO) ERR_INSUFFICIENT_COLLATERAL)

        ;; Transfer STX collateral to contract
        (try! (stx-transfer? collateral-amount tx-sender (as-contract tx-sender)))

        ;; Mint synthetic tokens
        (try! (ft-mint? smetro mint-amount tx-sender))

        ;; Create vault position
        (map-set vault-positions
            { owner: tx-sender, city-id: city-id }
            {
                collateral-amount: collateral-amount,
                synthetic-minted: mint-amount,
                entry-growth-index: current-growth-index,
                created-at: stacks-block-height
            }
        )

        ;; Update user totals
        (map-set user-totals
            { owner: tx-sender }
            {
                total-collateral: (+ (get total-collateral user-total) collateral-amount),
                total-minted: (+ (get total-minted user-total) mint-amount),
                position-count: (+ (get position-count user-total) u1)
            }
        )

        ;; Update global metrics
        (var-set total-collateral-locked (+ (var-get total-collateral-locked) collateral-amount))
        (var-set total-synthetic-minted (+ (var-get total-synthetic-minted) mint-amount))

        (ok { collateral: collateral-amount, minted: mint-amount, city-id: city-id })
    )
)

;; Add collateral to existing position
(define-public (add-collateral (city-id uint) (additional-amount uint))
    (let
        (
            (position (unwrap! (map-get? vault-positions { owner: tx-sender, city-id: city-id })
                              ERR_POSITION_NOT_FOUND))
            (user-total (unwrap! (map-get? user-totals { owner: tx-sender }) ERR_POSITION_NOT_FOUND))
            (new-collateral (+ (get collateral-amount position) additional-amount))
        )
        ;; Check vault is not paused
        (asserts! (not (var-get vault-paused)) ERR_VAULT_PAUSED)
        ;; Check valid amount
        (asserts! (> additional-amount u0) ERR_INVALID_AMOUNT)

        ;; Transfer additional STX
        (try! (stx-transfer? additional-amount tx-sender (as-contract tx-sender)))

        ;; Update position
        (map-set vault-positions
            { owner: tx-sender, city-id: city-id }
            (merge position { collateral-amount: new-collateral })
        )

        ;; Update user totals
        (map-set user-totals
            { owner: tx-sender }
            (merge user-total { total-collateral: (+ (get total-collateral user-total) additional-amount) })
        )

        ;; Update global metrics
        (var-set total-collateral-locked (+ (var-get total-collateral-locked) additional-amount))

        (ok { new-collateral: new-collateral })
    )
)

;; Repay synthetic tokens and withdraw collateral
(define-public (close-position (city-id uint) (repay-amount uint))
    (let
        (
            (position-owner tx-sender)
            (position (unwrap! (map-get? vault-positions { owner: position-owner, city-id: city-id })
                              ERR_POSITION_NOT_FOUND))
            (user-total (unwrap! (map-get? user-totals { owner: position-owner }) ERR_POSITION_NOT_FOUND))
            (current-growth-index (get-city-growth-index city-id))
            (collateral (get collateral-amount position))
            (minted (get synthetic-minted position))
        )
        ;; Check vault is not paused
        (asserts! (not (var-get vault-paused)) ERR_VAULT_PAUSED)
        ;; Check repay amount
        (asserts! (<= repay-amount minted) ERR_INVALID_AMOUNT)
        ;; Check user has enough tokens
        (asserts! (>= (ft-get-balance smetro tx-sender) repay-amount) ERR_INSUFFICIENT_BALANCE)

        (if (is-eq repay-amount minted)
            ;; Full repayment - close position entirely
            (begin
                ;; Burn synthetic tokens
                (try! (ft-burn? smetro repay-amount tx-sender))

                ;; Return all collateral to the position owner
                (try! (as-contract (stx-transfer? collateral tx-sender position-owner)))

                ;; Delete position
                (map-delete vault-positions { owner: position-owner, city-id: city-id })

                ;; Update user totals
                (map-set user-totals
                    { owner: position-owner }
                    {
                        total-collateral: (- (get total-collateral user-total) collateral),
                        total-minted: (- (get total-minted user-total) minted),
                        position-count: (- (get position-count user-total) u1)
                    }
                )

                ;; Update global metrics
                (var-set total-collateral-locked (- (var-get total-collateral-locked) collateral))
                (var-set total-synthetic-minted (- (var-get total-synthetic-minted) minted))

                (ok { returned-collateral: collateral, burned-synthetic: repay-amount, position-closed: true })
            )
            ;; Partial repayment
            (let
                (
                    (new-minted (- minted repay-amount))
                    (collateral-to-release (/ (* collateral repay-amount) minted))
                    (remaining-collateral (- collateral collateral-to-release))
                )
                ;; Ensure remaining position is still sufficiently collateralized
                (asserts! (>= (calculate-collateral-ratio remaining-collateral new-minted current-growth-index)
                              MIN_COLLATERAL_RATIO) ERR_BELOW_MIN_COLLATERAL)

                ;; Burn synthetic tokens
                (try! (ft-burn? smetro repay-amount tx-sender))

                ;; Return proportional collateral to position owner
                (try! (as-contract (stx-transfer? collateral-to-release tx-sender position-owner)))

                ;; Update position
                (map-set vault-positions
                    { owner: position-owner, city-id: city-id }
                    (merge position {
                        collateral-amount: remaining-collateral,
                        synthetic-minted: new-minted
                    })
                )

                ;; Update user totals
                (map-set user-totals
                    { owner: position-owner }
                    {
                        total-collateral: (- (get total-collateral user-total) collateral-to-release),
                        total-minted: (- (get total-minted user-total) repay-amount),
                        position-count: (get position-count user-total)
                    }
                )

                ;; Update global metrics
                (var-set total-collateral-locked (- (var-get total-collateral-locked) collateral-to-release))
                (var-set total-synthetic-minted (- (var-get total-synthetic-minted) repay-amount))

                (ok { returned-collateral: collateral-to-release, burned-synthetic: repay-amount, position-closed: false })
            )
        )
    )
)

;; Mint additional synthetic tokens against existing collateral
(define-public (mint-additional (city-id uint) (mint-amount uint))
    (let
        (
            (position (unwrap! (map-get? vault-positions { owner: tx-sender, city-id: city-id })
                              ERR_POSITION_NOT_FOUND))
            (user-total (unwrap! (map-get? user-totals { owner: tx-sender }) ERR_POSITION_NOT_FOUND))
            (current-growth-index (get-city-growth-index city-id))
            (collateral (get collateral-amount position))
            (current-minted (get synthetic-minted position))
            (new-minted (+ current-minted mint-amount))
        )
        ;; Check vault is not paused
        (asserts! (not (var-get vault-paused)) ERR_VAULT_PAUSED)
        ;; Check valid amount
        (asserts! (> mint-amount u0) ERR_INVALID_AMOUNT)
        ;; Check collateralization ratio after minting
        (asserts! (>= (calculate-collateral-ratio collateral new-minted current-growth-index)
                      MIN_COLLATERAL_RATIO) ERR_INSUFFICIENT_COLLATERAL)

        ;; Mint additional synthetic tokens
        (try! (ft-mint? smetro mint-amount tx-sender))

        ;; Update position
        (map-set vault-positions
            { owner: tx-sender, city-id: city-id }
            (merge position { synthetic-minted: new-minted })
        )

        ;; Update user totals
        (map-set user-totals
            { owner: tx-sender }
            (merge user-total { total-minted: (+ (get total-minted user-total) mint-amount) })
        )

        ;; Update global metrics
        (var-set total-synthetic-minted (+ (var-get total-synthetic-minted) mint-amount))

        (ok { total-minted: new-minted })
    )
)

;; Update city metrics (oracle/operator function)
(define-public (update-city-metrics
    (city-id uint)
    (new-growth-index uint)
    (new-infrastructure-score uint)
    (new-economic-acceleration uint))
    (let
        (
            (city (unwrap! (map-get? cities { city-id: city-id }) ERR_CITY_NOT_FOUND))
        )
        ;; Only owner or authorized operators can update
        (asserts! (or (is-owner) (is-authorized-operator)) ERR_UNAUTHORIZED)
        ;; Validate infrastructure score
        (asserts! (<= new-infrastructure-score u10000) ERR_INVALID_METRIC)

        ;; Update city data
        (map-set cities
            { city-id: city-id }
            (merge city {
                growth-index: new-growth-index,
                infrastructure-score: new-infrastructure-score,
                economic-acceleration: new-economic-acceleration,
                last-updated: stacks-block-height
            })
        )

        (ok true)
    )
)

;; Transfer synthetic tokens
(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
    (begin
        (asserts! (is-eq tx-sender sender) ERR_UNAUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (try! (ft-transfer? smetro amount sender recipient))
        (match memo to-print (print to-print) 0x)
        (ok true)
    )
)

;; =============================================
;; ADMIN FUNCTIONS
;; =============================================

;; Set authorized operator
(define-public (set-operator (operator principal) (authorized bool))
    (begin
        (asserts! (is-owner) ERR_UNAUTHORIZED)
        (map-set authorized-operators { operator: operator } { authorized: authorized })
        (ok true)
    )
)

;; Set oracle address
(define-public (set-oracle (oracle principal))
    (begin
        (asserts! (is-owner) ERR_UNAUTHORIZED)
        (var-set oracle-address (some oracle))
        (ok true)
    )
)

;; Pause/unpause vault
(define-public (set-vault-paused (paused bool))
    (begin
        (asserts! (is-owner) ERR_UNAUTHORIZED)
        (var-set vault-paused paused)
        (ok true)
    )
)

;; Deactivate a city
(define-public (deactivate-city (city-id uint))
    (let
        (
            (city (unwrap! (map-get? cities { city-id: city-id }) ERR_CITY_NOT_FOUND))
        )
        (asserts! (is-owner) ERR_UNAUTHORIZED)
        (map-set cities
            { city-id: city-id }
            (merge city { active: false })
        )
        (ok true)
    )
)

;; =============================================
;; READ-ONLY FUNCTIONS
;; =============================================

;; Get city information
(define-read-only (get-city (city-id uint))
    (map-get? cities { city-id: city-id })
)

;; Get city by name
(define-read-only (get-city-by-name (name (string-ascii 64)))
    (match (map-get? city-name-to-id { name: name })
        id-data (map-get? cities { city-id: (get city-id id-data) })
        none
    )
)

;; Get vault position
(define-read-only (get-position (owner principal) (city-id uint))
    (map-get? vault-positions { owner: owner, city-id: city-id })
)

;; Get user total stats
(define-read-only (get-user-totals (owner principal))
    (map-get? user-totals { owner: owner })
)

;; Get position health (collateralization ratio)
(define-read-only (get-position-health (owner principal) (city-id uint))
    (match (map-get? vault-positions { owner: owner, city-id: city-id })
        position
        (let
            (
                (current-growth-index (get-city-growth-index city-id))
                (ratio (calculate-collateral-ratio
                    (get collateral-amount position)
                    (get synthetic-minted position)
                    current-growth-index))
            )
            (some {
                collateral-ratio: ratio,
                is-healthy: (>= ratio MIN_COLLATERAL_RATIO),
                current-growth-index: current-growth-index
            })
        )
        none
    )
)

;; Get global vault statistics
(define-read-only (get-vault-stats)
    {
        total-collateral-locked: (var-get total-collateral-locked),
        total-synthetic-minted: (var-get total-synthetic-minted),
        city-count: (var-get city-count),
        is-paused: (var-get vault-paused)
    }
)

;; Get token balance
(define-read-only (get-balance (account principal))
    (ok (ft-get-balance smetro account))
)

;; Get token name
(define-read-only (get-name)
    (ok "Synthetic Metro Token")
)

;; Get token symbol
(define-read-only (get-symbol)
    (ok "sMETRO")
)

;; Get token decimals
(define-read-only (get-decimals)
    (ok u6)
)

;; Get total supply
(define-read-only (get-total-supply)
    (ok (ft-get-supply smetro))
)

;; Get minimum collateral ratio
(define-read-only (get-min-collateral-ratio)
    MIN_COLLATERAL_RATIO
)

;; Check if operator is authorized
(define-read-only (is-operator-authorized (operator principal))
    (default-to false (get authorized (map-get? authorized-operators { operator: operator })))
)

;; Get oracle address
(define-read-only (get-oracle-address)
    (var-get oracle-address)
)

;; Calculate required collateral for a given mint amount
(define-read-only (calculate-required-collateral (city-id uint) (mint-amount uint))
    (let
        (
            (growth-index (get-city-growth-index city-id))
        )
        (/ (* (* mint-amount (/ growth-index BASIS_POINTS)) MIN_COLLATERAL_RATIO) BASIS_POINTS)
    )
)

;; Calculate maximum mintable amount for given collateral
(define-read-only (calculate-max-mintable (city-id uint) (collateral-amount uint))
    (let
        (
            (growth-index (get-city-growth-index city-id))
        )
        (/ (* collateral-amount BASIS_POINTS) (* MIN_COLLATERAL_RATIO (/ growth-index BASIS_POINTS)))
    )
)
