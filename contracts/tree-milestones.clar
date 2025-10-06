(define-constant err-not-found (err u301))
(define-constant err-unauthorized (err u302))
(define-constant err-already-claimed (err u303))
(define-constant err-milestone-not-reached (err u304))
(define-constant err-invalid-milestone (err u305))

(define-data-var next-achievement-id uint u1)
(define-data-var total-achievements-unlocked uint u0)

(define-map tree-milestones
  uint
  {
    tree-id: uint,
    current-stage: uint,
    seedling-reached: uint,
    sapling-reached: uint,
    young-reached: uint,
    mature-reached: uint,
    total-rewards-earned: uint
  }
)

(define-map milestone-achievements
  { tree-id: uint, milestone-stage: uint }
  {
    achievement-id: uint,
    unlocked-by: principal,
    unlocked-at: uint,
    reward-amount: uint,
    badge-uri: (string-ascii 200),
    claimed: bool
  }
)

(define-map planter-milestone-stats
  principal
  {
    total-milestones: uint,
    seedlings: uint,
    saplings: uint,
    young-trees: uint,
    mature-trees: uint,
    lifetime-rewards: uint
  }
)

(define-public (register-milestone 
  (tree-id uint)
  (milestone-stage uint)
  (badge-uri (string-ascii 200))
)
  (let
    (
      (achievement-id (var-get next-achievement-id))
      (current-milestone (default-to 
        { tree-id: tree-id, current-stage: u0, seedling-reached: u0, sapling-reached: u0, 
          young-reached: u0, mature-reached: u0, total-rewards-earned: u0 }
        (map-get? tree-milestones tree-id)))
      (planter-stats (default-to 
        { total-milestones: u0, seedlings: u0, saplings: u0, young-trees: u0, 
          mature-trees: u0, lifetime-rewards: u0 }
        (map-get? planter-milestone-stats tx-sender)))
      (reward-amount (calculate-milestone-reward milestone-stage))
    )
    (asserts! (and (>= milestone-stage u1) (<= milestone-stage u4)) err-invalid-milestone)
    (asserts! (> milestone-stage (get current-stage current-milestone)) err-milestone-not-reached)
    
    (map-set milestone-achievements 
      { tree-id: tree-id, milestone-stage: milestone-stage }
      {
        achievement-id: achievement-id,
        unlocked-by: tx-sender,
        unlocked-at: stacks-block-height,
        reward-amount: reward-amount,
        badge-uri: badge-uri,
        claimed: false
      })
    
    (map-set tree-milestones tree-id 
      (merge current-milestone {
        current-stage: milestone-stage,
        seedling-reached: (if (is-eq milestone-stage u1) stacks-block-height (get seedling-reached current-milestone)),
        sapling-reached: (if (is-eq milestone-stage u2) stacks-block-height (get sapling-reached current-milestone)),
        young-reached: (if (is-eq milestone-stage u3) stacks-block-height (get young-reached current-milestone)),
        mature-reached: (if (is-eq milestone-stage u4) stacks-block-height (get mature-reached current-milestone))
      }))
    
    (map-set planter-milestone-stats tx-sender 
      (merge planter-stats {
        total-milestones: (+ (get total-milestones planter-stats) u1),
        seedlings: (+ (get seedlings planter-stats) (if (is-eq milestone-stage u1) u1 u0)),
        saplings: (+ (get saplings planter-stats) (if (is-eq milestone-stage u2) u1 u0)),
        young-trees: (+ (get young-trees planter-stats) (if (is-eq milestone-stage u3) u1 u0)),
        mature-trees: (+ (get mature-trees planter-stats) (if (is-eq milestone-stage u4) u1 u0))
      }))
    
    (var-set next-achievement-id (+ achievement-id u1))
    (var-set total-achievements-unlocked (+ (var-get total-achievements-unlocked) u1))
    (ok achievement-id)
  )
)

(define-public (claim-milestone-reward (tree-id uint) (milestone-stage uint))
  (let
    (
      (achievement (unwrap! (map-get? milestone-achievements 
        { tree-id: tree-id, milestone-stage: milestone-stage }) err-not-found))
      (current-milestone (unwrap! (map-get? tree-milestones tree-id) err-not-found))
      (planter-stats (unwrap! (map-get? planter-milestone-stats tx-sender) err-not-found))
      (reward (get reward-amount achievement))
    )
    (asserts! (is-eq tx-sender (get unlocked-by achievement)) err-unauthorized)
    (asserts! (not (get claimed achievement)) err-already-claimed)
    
    (map-set milestone-achievements 
      { tree-id: tree-id, milestone-stage: milestone-stage }
      (merge achievement { claimed: true }))
    
    (map-set tree-milestones tree-id 
      (merge current-milestone {
        total-rewards-earned: (+ (get total-rewards-earned current-milestone) reward)
      }))
    
    (map-set planter-milestone-stats tx-sender 
      (merge planter-stats {
        lifetime-rewards: (+ (get lifetime-rewards planter-stats) reward)
      }))
    
    (ok reward)
  )
)

(define-read-only (calculate-milestone-reward (stage uint))
  (if (is-eq stage u1) u10000
    (if (is-eq stage u2) u25000
      (if (is-eq stage u3) u50000 u100000)))
)

(define-read-only (get-tree-milestone (tree-id uint))
  (map-get? tree-milestones tree-id)
)

(define-read-only (get-achievement (tree-id uint) (milestone-stage uint))
  (map-get? milestone-achievements { tree-id: tree-id, milestone-stage: milestone-stage })
)

(define-read-only (get-planter-stats (planter principal))
  (map-get? planter-milestone-stats planter)
)

(define-read-only (get-total-achievements)
  (var-get total-achievements-unlocked)
)