(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-insufficient-funds (err u203))
(define-constant err-already-sponsored (err u204))
(define-constant err-invalid-tier (err u205))

(define-data-var next-sponsorship-id uint u1)
(define-data-var total-sponsorship-funds uint u0)

(define-map tree-sponsorships
  uint
  {
    tree-id: uint,
    sponsor: principal,
    tier: uint,
    monthly-amount: uint,
    total-contributed: uint,
    started-at: uint,
    last-payment: uint,
    active: bool
  }
)

(define-map sponsor-benefits
  { sponsorship-id: uint }
  {
    exclusive-updates: bool,
    naming-rights: bool,
    certificate-issued: bool,
    visit-privileges: bool
  }
)

(define-map tree-funding-pools
  uint
  {
    total-received: uint,
    maintenance-reserved: uint,
    available-balance: uint,
    sponsor-count: uint
  }
)

(define-public (sponsor-tree (tree-id uint) (tier uint) (monthly-amount uint))
  (let
    (
      (sponsorship-id (var-get next-sponsorship-id))
      (current-pool (default-to 
        { total-received: u0, maintenance-reserved: u0, available-balance: u0, sponsor-count: u0 }
        (map-get? tree-funding-pools tree-id)))
    )
    (asserts! (and (>= tier u1) (<= tier u3)) err-invalid-tier)
    (asserts! (>= monthly-amount (get-min-sponsorship-amount tier)) err-insufficient-funds)
    
    (try! (stx-transfer? monthly-amount tx-sender (as-contract tx-sender)))
    
    (map-set tree-sponsorships sponsorship-id {
      tree-id: tree-id,
      sponsor: tx-sender,
      tier: tier,
      monthly-amount: monthly-amount,
      total-contributed: monthly-amount,
      started-at: stacks-block-height,
      last-payment: stacks-block-height,
      active: true
    })
    
    (map-set sponsor-benefits { sponsorship-id: sponsorship-id } {
      exclusive-updates: (>= tier u2),
      naming-rights: (is-eq tier u3),
      certificate-issued: true,
      visit-privileges: (>= tier u2)
    })
    
    (map-set tree-funding-pools tree-id {
      total-received: (+ (get total-received current-pool) monthly-amount),
      maintenance-reserved: (+ (get maintenance-reserved current-pool) (/ (* monthly-amount u60) u100)),
      available-balance: (+ (get available-balance current-pool) (/ (* monthly-amount u40) u100)),
      sponsor-count: (+ (get sponsor-count current-pool) u1)
    })
    
    (var-set next-sponsorship-id (+ sponsorship-id u1))
    (var-set total-sponsorship-funds (+ (var-get total-sponsorship-funds) monthly-amount))
    (ok sponsorship-id)
  )
)

(define-public (renew-sponsorship (sponsorship-id uint))
  (let
    (
      (sponsorship (unwrap! (map-get? tree-sponsorships sponsorship-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get sponsor sponsorship)) err-unauthorized)
    (asserts! (get active sponsorship) err-unauthorized)
    
    (try! (stx-transfer? (get monthly-amount sponsorship) tx-sender (as-contract tx-sender)))
    
    (map-set tree-sponsorships sponsorship-id 
      (merge sponsorship {
        total-contributed: (+ (get total-contributed sponsorship) (get monthly-amount sponsorship)),
        last-payment: stacks-block-height
      }))
    (ok true)
  )
)

(define-read-only (get-min-sponsorship-amount (tier uint))
  (if (is-eq tier u1) u50000
    (if (is-eq tier u2) u150000 u500000))
)

(define-read-only (get-sponsorship (sponsorship-id uint))
  (map-get? tree-sponsorships sponsorship-id)
)

(define-read-only (get-tree-funding-pool (tree-id uint))
  (map-get? tree-funding-pools tree-id)
)

(define-read-only (get-total-sponsorship-funds)
  (var-get total-sponsorship-funds)
)
