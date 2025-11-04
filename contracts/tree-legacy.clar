(define-constant err-not-found (err u401))
(define-constant err-unauthorized (err u402))
(define-constant err-already-designated (err u403))
(define-constant err-inheritance-locked (err u404))
(define-constant err-self-inheritance (err u405))

(define-data-var next-legacy-id uint u1)
(define-data-var total-legacies-created uint u0)
(define-data-var total-inheritances-completed uint u0)

(define-map tree-legacies
  uint
  {
    tree-id: uint,
    original-planter: principal,
    current-custodian: principal,
    designated-heir: (optional principal),
    inheritance-block: uint,
    generation: uint,
    legacy-message: (string-ascii 200),
    transferable-after: uint,
    locked: bool
  }
)

(define-map custodian-history
  { tree-id: uint, generation: uint }
  {
    custodian: principal,
    inherited-at: uint,
    tenure-blocks: uint,
    care-score: uint
  }
)

(define-map heir-privileges
  principal
  {
    pending-inheritances: uint,
    completed-inheritances: uint,
    total-trees-inherited: uint,
    legacy-steward-score: uint
  }
)

(define-public (create-legacy
  (tree-id uint)
  (heir principal)
  (inheritance-block uint)
  (legacy-message (string-ascii 200))
)
  (let
    (
      (legacy-id (var-get next-legacy-id))
      (heir-stats (default-to 
        { pending-inheritances: u0, completed-inheritances: u0, 
          total-trees-inherited: u0, legacy-steward-score: u0 }
        (map-get? heir-privileges heir)))
    )
    (asserts! (not (is-eq tx-sender heir)) err-self-inheritance)
    (asserts! (> inheritance-block stacks-block-height) err-inheritance-locked)
    
    (map-set tree-legacies legacy-id {
      tree-id: tree-id,
      original-planter: tx-sender,
      current-custodian: tx-sender,
      designated-heir: (some heir),
      inheritance-block: inheritance-block,
      generation: u1,
      legacy-message: legacy-message,
      transferable-after: inheritance-block,
      locked: false
    })
    
    (map-set custodian-history { tree-id: tree-id, generation: u1 } {
      custodian: tx-sender,
      inherited-at: stacks-block-height,
      tenure-blocks: u0,
      care-score: u100
    })
    
    (map-set heir-privileges heir 
      (merge heir-stats {
        pending-inheritances: (+ (get pending-inheritances heir-stats) u1)
      }))
    
    (var-set next-legacy-id (+ legacy-id u1))
    (var-set total-legacies-created (+ (var-get total-legacies-created) u1))
    (ok legacy-id)
  )
)

(define-public (transfer-legacy (legacy-id uint))
  (let
    (
      (legacy (unwrap! (map-get? tree-legacies legacy-id) err-not-found))
      (heir (unwrap! (get designated-heir legacy) err-not-found))
      (heir-stats (unwrap! (map-get? heir-privileges heir) err-not-found))
      (current-history (unwrap! (map-get? custodian-history 
        { tree-id: (get tree-id legacy), generation: (get generation legacy) }) err-not-found))
      (new-generation (+ (get generation legacy) u1))
    )
    (asserts! (not (get locked legacy)) err-inheritance-locked)
    (asserts! (>= stacks-block-height (get inheritance-block legacy)) err-inheritance-locked)
    (asserts! (or (is-eq tx-sender (get current-custodian legacy)) (is-eq tx-sender heir)) err-unauthorized)
    
    (map-set custodian-history { tree-id: (get tree-id legacy), generation: (get generation legacy) }
      (merge current-history {
        tenure-blocks: (- stacks-block-height (get inherited-at current-history))
      }))
    
    (map-set tree-legacies legacy-id 
      (merge legacy {
        current-custodian: heir,
        designated-heir: none,
        generation: new-generation,
        inheritance-block: u0
      }))
    
    (map-set custodian-history { tree-id: (get tree-id legacy), generation: new-generation } {
      custodian: heir,
      inherited-at: stacks-block-height,
      tenure-blocks: u0,
      care-score: u100
    })
    
    (map-set heir-privileges heir {
      pending-inheritances: (- (get pending-inheritances heir-stats) u1),
      completed-inheritances: (+ (get completed-inheritances heir-stats) u1),
      total-trees-inherited: (+ (get total-trees-inherited heir-stats) u1),
      legacy-steward-score: (+ (get legacy-steward-score heir-stats) u10)
    })
    
    (var-set total-inheritances-completed (+ (var-get total-inheritances-completed) u1))
    (ok true)
  )
)

(define-public (update-heir (legacy-id uint) (new-heir principal))
  (let
    (
      (legacy (unwrap! (map-get? tree-legacies legacy-id) err-not-found))
      (old-heir (get designated-heir legacy))
    )
    (asserts! (is-eq tx-sender (get current-custodian legacy)) err-unauthorized)
    (asserts! (not (is-eq tx-sender new-heir)) err-self-inheritance)
    
    (if (is-some old-heir)
      (let
        ((old-heir-stats (unwrap! (map-get? heir-privileges (unwrap-panic old-heir)) err-not-found)))
        (map-set heir-privileges (unwrap-panic old-heir)
          (merge old-heir-stats {
            pending-inheritances: (- (get pending-inheritances old-heir-stats) u1)
          })))
      true)
    
    (let
      ((new-heir-stats (default-to 
        { pending-inheritances: u0, completed-inheritances: u0, 
          total-trees-inherited: u0, legacy-steward-score: u0 }
        (map-get? heir-privileges new-heir))))
      (map-set heir-privileges new-heir
        (merge new-heir-stats {
          pending-inheritances: (+ (get pending-inheritances new-heir-stats) u1)
        })))
    
    (map-set tree-legacies legacy-id (merge legacy { designated-heir: (some new-heir) }))
    (ok true)
  )
)

(define-read-only (get-legacy (legacy-id uint))
  (map-get? tree-legacies legacy-id)
)

(define-read-only (get-custodian-history (tree-id uint) (generation uint))
  (map-get? custodian-history { tree-id: tree-id, generation: generation })
)

(define-read-only (get-heir-privileges (heir principal))
  (map-get? heir-privileges heir)
)

(define-read-only (get-legacy-stats)
  (ok { 
    total-created: (var-get total-legacies-created),
    total-inherited: (var-get total-inheritances-completed)
  })
)
