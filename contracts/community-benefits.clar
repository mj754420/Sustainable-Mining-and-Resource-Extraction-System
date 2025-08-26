;; Community Benefits Contract
;; Manages benefit sharing with local communities and employment programs for sustainable mining operations

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-INVALID-INPUT (err u201))
(define-constant ERR-RECORD-NOT-FOUND (err u202))
(define-constant ERR-INSUFFICIENT-FUNDS (err u203))
(define-constant ERR-ALREADY-EXISTS (err u204))

;; Data Variables
(define-data-var next-community-id uint u1)
(define-data-var next-employment-id uint u1)
(define-data-var next-investment-id uint u1)
(define-data-var total-revenue-pool uint u0)
(define-data-var total-distributed uint u0)

;; Data Maps
(define-map registered-communities
  { community-id: uint }
  {
    community-name: (string-ascii 100),
    location: (string-ascii 100),
    population: uint,
    representative: principal,
    registration-date: uint,
    benefit-share-percentage: uint,
    total-benefits-received: uint,
    status: (string-ascii 20)
  }
)

(define-map employment-programs
  { employment-id: uint }
  {
    community-id: uint,
    program-name: (string-ascii 100),
    program-type: (string-ascii 50),
    start-date: uint,
    end-date: (optional uint),
    target-positions: uint,
    filled-positions: uint,
    local-hire-percentage: uint,
    total-wages-paid: uint,
    program-manager: principal,
    status: (string-ascii 20)
  }
)

(define-map community-investments
  { investment-id: uint }
  {
    community-id: uint,
    investment-type: (string-ascii 50),
    description: (string-ascii 500),
    amount: uint,
    funding-date: uint,
    completion-date: (optional uint),
    beneficiaries: uint,
    impact-score: uint,
    responsible-party: principal,
    status: (string-ascii 20)
  }
)

(define-map revenue-distributions
  { community-id: uint, distribution-period: uint }
  {
    revenue-amount: uint,
    distribution-amount: uint,
    distribution-date: uint,
    distribution-method: (string-ascii 50),
    recipient-count: uint,
    status: (string-ascii 20)
  }
)

(define-map authorized-managers
  { manager: principal }
  { authorized: bool }
)

(define-map employee-records
  { employee: principal }
  {
    community-id: uint,
    employment-id: uint,
    hire-date: uint,
    position: (string-ascii 50),
    wage-rate: uint,
    is-local-resident: bool,
    status: (string-ascii 20)
  }
)

;; Authorization Functions
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-authorized-manager)
  (default-to false (get authorized (map-get? authorized-managers { manager: tx-sender })))
)

(define-private (is-community-representative (community-id uint))
  (match (map-get? registered-communities { community-id: community-id })
    community (is-eq tx-sender (get representative community))
    false
  )
)

;; Public Functions

;; Add authorized manager (only contract owner)
(define-public (add-authorized-manager (manager principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set authorized-managers { manager: manager } { authorized: true }))
  )
)

;; Remove authorized manager (only contract owner)
(define-public (remove-authorized-manager (manager principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set authorized-managers { manager: manager } { authorized: false }))
  )
)

;; Register community (authorized managers only)
(define-public (register-community
  (community-name (string-ascii 100))
  (location (string-ascii 100))
  (population uint)
  (representative principal)
  (benefit-share-percentage uint))
  (let
    ((community-id (var-get next-community-id)))
    (begin
      (asserts! (is-authorized-manager) ERR-NOT-AUTHORIZED)
      (asserts! (> population u0) ERR-INVALID-INPUT)
      (asserts! (<= benefit-share-percentage u100) ERR-INVALID-INPUT)
      (map-set registered-communities
        { community-id: community-id }
        {
          community-name: community-name,
          location: location,
          population: population,
          representative: representative,
          registration-date: block-height,
          benefit-share-percentage: benefit-share-percentage,
          total-benefits-received: u0,
          status: "active"
        })
      (var-set next-community-id (+ community-id u1))
      (ok community-id)
    )
  )
)

;; Create employment program (authorized managers only)
(define-public (create-employment-program
  (community-id uint)
  (program-name (string-ascii 100))
  (program-type (string-ascii 50))
  (target-positions uint)
  (local-hire-percentage uint))
  (let
    ((employment-id (var-get next-employment-id)))
    (begin
      (asserts! (is-authorized-manager) ERR-NOT-AUTHORIZED)
      (asserts! (is-some (map-get? registered-communities { community-id: community-id })) ERR-RECORD-NOT-FOUND)
      (asserts! (> target-positions u0) ERR-INVALID-INPUT)
      (asserts! (<= local-hire-percentage u100) ERR-INVALID-INPUT)
      (map-set employment-programs
        { employment-id: employment-id }
        {
          community-id: community-id,
          program-name: program-name,
          program-type: program-type,
          start-date: block-height,
          end-date: none,
          target-positions: target-positions,
          filled-positions: u0,
          local-hire-percentage: local-hire-percentage,
          total-wages-paid: u0,
          program-manager: tx-sender,
          status: "active"
        })
      (var-set next-employment-id (+ employment-id u1))
      (ok employment-id)
    )
  )
)

;; Hire employee (authorized managers only)
(define-public (hire-employee
  (employee principal)
  (community-id uint)
  (employment-id uint)
  (position (string-ascii 50))
  (wage-rate uint)
  (is-local-resident bool))
  (let
    ((program-data (unwrap! (map-get? employment-programs { employment-id: employment-id }) ERR-RECORD-NOT-FOUND)))
    (begin
      (asserts! (is-authorized-manager) ERR-NOT-AUTHORIZED)
      (asserts! (is-none (map-get? employee-records { employee: employee })) ERR-ALREADY-EXISTS)
      (asserts! (< (get filled-positions program-data) (get target-positions program-data)) ERR-INVALID-INPUT)
      (asserts! (> wage-rate u0) ERR-INVALID-INPUT)
      (map-set employee-records
        { employee: employee }
        {
          community-id: community-id,
          employment-id: employment-id,
          hire-date: block-height,
          position: position,
          wage-rate: wage-rate,
          is-local-resident: is-local-resident,
          status: "active"
        })
      (map-set employment-programs
        { employment-id: employment-id }
        (merge program-data {
          filled-positions: (+ (get filled-positions program-data) u1)
        }))
      (ok true)
    )
  )
)

;; Record community investment (authorized managers only)
(define-public (record-community-investment
  (community-id uint)
  (investment-type (string-ascii 50))
  (description (string-ascii 500))
  (amount uint)
  (beneficiaries uint))
  (let
    ((investment-id (var-get next-investment-id)))
    (begin
      (asserts! (is-authorized-manager) ERR-NOT-AUTHORIZED)
      (asserts! (is-some (map-get? registered-communities { community-id: community-id })) ERR-RECORD-NOT-FOUND)
      (asserts! (> amount u0) ERR-INVALID-INPUT)
      (asserts! (> beneficiaries u0) ERR-INVALID-INPUT)
      (map-set community-investments
        { investment-id: investment-id }
        {
          community-id: community-id,
          investment-type: investment-type,
          description: description,
          amount: amount,
          funding-date: block-height,
          completion-date: none,
          beneficiaries: beneficiaries,
          impact-score: u0,
          responsible-party: tx-sender,
          status: "funded"
        })
      (var-set next-investment-id (+ investment-id u1))
      (ok investment-id)
    )
  )
)

;; Complete community investment (authorized managers only)
(define-public (complete-community-investment
  (investment-id uint)
  (impact-score uint))
  (let
    ((investment-data (unwrap! (map-get? community-investments { investment-id: investment-id }) ERR-RECORD-NOT-FOUND)))
    (begin
      (asserts! (is-authorized-manager) ERR-NOT-AUTHORIZED)
      (asserts! (<= impact-score u100) ERR-INVALID-INPUT)
      (map-set community-investments
        { investment-id: investment-id }
        (merge investment-data {
          completion-date: (some block-height),
          impact-score: impact-score,
          status: "completed"
        }))
      (ok true)
    )
  )
)

;; Add revenue to pool (authorized managers only)
(define-public (add-revenue-to-pool (amount uint))
  (begin
    (asserts! (is-authorized-manager) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-INPUT)
    (var-set total-revenue-pool (+ (var-get total-revenue-pool) amount))
    (ok (var-get total-revenue-pool))
  )
)

;; Distribute revenue to community (authorized managers only)
(define-public (distribute-revenue-to-community
  (community-id uint)
  (distribution-period uint)
  (revenue-amount uint)
  (distribution-method (string-ascii 50))
  (recipient-count uint))
  (let
    ((community-data (unwrap! (map-get? registered-communities { community-id: community-id }) ERR-RECORD-NOT-FOUND))
     (distribution-amount (/ (* revenue-amount (get benefit-share-percentage community-data)) u100)))
    (begin
      (asserts! (is-authorized-manager) ERR-NOT-AUTHORIZED)
      (asserts! (>= (var-get total-revenue-pool) distribution-amount) ERR-INSUFFICIENT-FUNDS)
      (asserts! (> recipient-count u0) ERR-INVALID-INPUT)
      (map-set revenue-distributions
        { community-id: community-id, distribution-period: distribution-period }
        {
          revenue-amount: revenue-amount,
          distribution-amount: distribution-amount,
          distribution-date: block-height,
          distribution-method: distribution-method,
          recipient-count: recipient-count,
          status: "completed"
        })
      (map-set registered-communities
        { community-id: community-id }
        (merge community-data {
          total-benefits-received: (+ (get total-benefits-received community-data) distribution-amount)
        }))
      (var-set total-revenue-pool (- (var-get total-revenue-pool) distribution-amount))
      (var-set total-distributed (+ (var-get total-distributed) distribution-amount))
      (ok distribution-amount)
    )
  )
)

;; Update wage payment (authorized managers only)
(define-public (update-wage-payment
  (employment-id uint)
  (wage-amount uint))
  (let
    ((program-data (unwrap! (map-get? employment-programs { employment-id: employment-id }) ERR-RECORD-NOT-FOUND)))
    (begin
      (asserts! (is-authorized-manager) ERR-NOT-AUTHORIZED)
      (asserts! (> wage-amount u0) ERR-INVALID-INPUT)
      (map-set employment-programs
        { employment-id: employment-id }
        (merge program-data {
          total-wages-paid: (+ (get total-wages-paid program-data) wage-amount)
        }))
      (ok true)
    )
  )
)

;; Read-only Functions

;; Get community details
(define-read-only (get-community (community-id uint))
  (map-get? registered-communities { community-id: community-id })
)

;; Get employment program
(define-read-only (get-employment-program (employment-id uint))
  (map-get? employment-programs { employment-id: employment-id })
)

;; Get community investment
(define-read-only (get-community-investment (investment-id uint))
  (map-get? community-investments { investment-id: investment-id })
)

;; Get revenue distribution
(define-read-only (get-revenue-distribution (community-id uint) (distribution-period uint))
  (map-get? revenue-distributions { community-id: community-id, distribution-period: distribution-period })
)

;; Get employee record
(define-read-only (get-employee-record (employee principal))
  (map-get? employee-records { employee: employee })
)

;; Check if manager is authorized
(define-read-only (is-manager-authorized (manager principal))
  (default-to false (get authorized (map-get? authorized-managers { manager: manager })))
)

;; Get total revenue pool
(define-read-only (get-total-revenue-pool)
  (var-get total-revenue-pool)
)

;; Get total distributed amount
(define-read-only (get-total-distributed)
  (var-get total-distributed)
)

;; Get next community ID
(define-read-only (get-next-community-id)
  (var-get next-community-id)
)

;; Get next employment ID
(define-read-only (get-next-employment-id)
  (var-get next-employment-id)
)

;; Get next investment ID
(define-read-only (get-next-investment-id)
  (var-get next-investment-id)
)

;; Calculate local hire percentage for employment program
(define-read-only (calculate-local-hire-percentage (employment-id uint))
  (let
    ((program-data (unwrap! (map-get? employment-programs { employment-id: employment-id }) ERR-RECORD-NOT-FOUND)))
    (if (> (get filled-positions program-data) u0)
      (ok (/ (* (get local-hire-percentage program-data) u100) (get filled-positions program-data)))
      (ok u0)
    )
  )
)

;; Get community benefit summary
(define-read-only (get-community-benefit-summary (community-id uint))
  (let
    ((community-data (unwrap! (map-get? registered-communities { community-id: community-id }) ERR-RECORD-NOT-FOUND)))
    (ok {
      total-benefits-received: (get total-benefits-received community-data),
      benefit-share-percentage: (get benefit-share-percentage community-data),
      population: (get population community-data),
      per-capita-benefits: (if (> (get population community-data) u0)
                            (/ (get total-benefits-received community-data) (get population community-data))
                            u0)
    })
  )
)
