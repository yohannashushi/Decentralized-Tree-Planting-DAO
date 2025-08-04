(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-coordinates (err u105))
(define-constant err-proposal-not-active (err u106))
(define-constant err-already-voted (err u107))
(define-constant err-voting-ended (err u108))
(define-constant err-not-verified (err u109))

(define-constant err-invalid-health-score (err u110))
(define-constant err-report-too-recent (err u111))
(define-constant err-health-threshold (err u112))

(define-data-var health-report-cooldown uint u144)
(define-data-var critical-health-threshold uint u30)

(define-data-var next-proposal-id uint u1)
(define-data-var next-tree-id uint u1)
(define-data-var treasury-balance uint u0)
(define-data-var min-proposal-amount uint u1000000)

(define-map proposals
  uint
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    funding-amount: uint,
    location-lat: int,
    location-lng: int,
    votes-for: uint,
    votes-against: uint,
    status: (string-ascii 20),
    created-at: uint,
    voting-ends-at: uint
  }
)

(define-map proposal-votes
  { proposal-id: uint, voter: principal }
  { vote: bool, amount: uint }
)

(define-map trees
  uint
  {
    proposal-id: uint,
    planter: principal,
    species: (string-ascii 50),
    location-lat: int,
    location-lng: int,
    planted-at: uint,
    verified: bool,
    verifier: (optional principal),
    nft-id: (optional uint)
  }
)

(define-map tree-nfts
  uint
  {
    tree-id: uint,
    owner: principal,
    metadata-uri: (string-ascii 200)
  }
)

(define-map member-voting-power
  principal
  uint
)

(define-map verifiers
  principal
  bool
)

(define-public (initialize)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set verifiers contract-owner true)
    (map-set member-voting-power contract-owner u100)
    (ok true)
  )
)

(define-public (add-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set verifiers verifier true)
    (ok true)
  )
)

(define-public (contribute-to-treasury (amount uint))
  (begin
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set treasury-balance (+ (var-get treasury-balance) amount))
    (map-set member-voting-power 
      tx-sender 
      (+ (default-to u0 (map-get? member-voting-power tx-sender)) (/ amount u10000))
    )
    (ok true)
  )
)

(define-public (create-proposal 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (funding-amount uint)
  (location-lat int)
  (location-lng int)
)
  (let
    (
      (proposal-id (var-get next-proposal-id))
      (voting-period u144)
    )
    (asserts! (>= funding-amount (var-get min-proposal-amount)) err-insufficient-funds)
    (asserts! (and (>= location-lat -90000000) (<= location-lat 90000000)) err-invalid-coordinates)
    (asserts! (and (>= location-lng -180000000) (<= location-lng 180000000)) err-invalid-coordinates)
    (asserts! (<= funding-amount (var-get treasury-balance)) err-insufficient-funds)
    
    (map-set proposals proposal-id {
      proposer: tx-sender,
      title: title,
      description: description,
      funding-amount: funding-amount,
      location-lat: location-lat,
      location-lng: location-lng,
      votes-for: u0,
      votes-against: u0,
      status: "active",
      created-at: stacks-block-height,
      voting-ends-at: (+ stacks-block-height voting-period)
    })
    
    (var-set next-proposal-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
      (voter-power (default-to u0 (map-get? member-voting-power tx-sender)))
      (vote-key { proposal-id: proposal-id, voter: tx-sender })
    )
    (asserts! (is-eq (get status proposal) "active") err-proposal-not-active)
    (asserts! (<= stacks-block-height (get voting-ends-at proposal)) err-voting-ended)
    (asserts! (is-none (map-get? proposal-votes vote-key)) err-already-voted)
    (asserts! (> voter-power u0) err-unauthorized)
    
    (map-set proposal-votes vote-key { vote: vote-for, amount: voter-power })
    
    (if vote-for
      (map-set proposals proposal-id 
        (merge proposal { votes-for: (+ (get votes-for proposal) voter-power) }))
      (map-set proposals proposal-id 
        (merge proposal { votes-against: (+ (get votes-against proposal) voter-power) }))
    )
    (ok true)
  )
)

(define-public (finalize-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
    )
    (asserts! (is-eq (get status proposal) "active") err-proposal-not-active)
    (asserts! (> stacks-block-height (get voting-ends-at proposal)) err-voting-ended)
    
    (if (> (get votes-for proposal) (get votes-against proposal))
      (begin
        (map-set proposals proposal-id (merge proposal { status: "approved" }))
        (try! (as-contract (stx-transfer? (get funding-amount proposal) tx-sender (get proposer proposal))))
        (var-set treasury-balance (- (var-get treasury-balance) (get funding-amount proposal)))
        (ok "approved")
      )
      (begin
        (map-set proposals proposal-id (merge proposal { status: "rejected" }))
        (ok "rejected")
      )
    )
  )
)

(define-public (plant-tree 
  (proposal-id uint)
  (species (string-ascii 50))
  (location-lat int)
  (location-lng int)
)
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
      (tree-id (var-get next-tree-id))
    )
    (asserts! (is-eq (get status proposal) "approved") err-proposal-not-active)
    (asserts! (is-eq tx-sender (get proposer proposal)) err-unauthorized)
    
    (map-set trees tree-id {
      proposal-id: proposal-id,
      planter: tx-sender,
      species: species,
      location-lat: location-lat,
      location-lng: location-lng,
      planted-at: stacks-block-height,
      verified: false,
      verifier: none,
      nft-id: none
    })
    
    (var-set next-tree-id (+ tree-id u1))
    (ok tree-id)
  )
)

(define-public (verify-tree (tree-id uint))
  (let
    (
      (tree (unwrap! (map-get? trees tree-id) err-not-found))
      (is-verifier (default-to false (map-get? verifiers tx-sender)))
    )
    (asserts! is-verifier err-unauthorized)
    (asserts! (not (get verified tree)) err-already-exists)
    
    (map-set trees tree-id 
      (merge tree { 
        verified: true, 
        verifier: (some tx-sender) 
      })
    )
    (ok true)
  )
)

(define-public (mint-tree-nft (tree-id uint) (metadata-uri (string-ascii 200)))
  (let
    (
      (tree (unwrap! (map-get? trees tree-id) err-not-found))
      (nft-id tree-id)
    )
    (asserts! (get verified tree) err-not-verified)
    (asserts! (is-eq tx-sender (get planter tree)) err-unauthorized)
    (asserts! (is-none (get nft-id tree)) err-already-exists)
    
    (map-set tree-nfts nft-id {
      tree-id: tree-id,
      owner: tx-sender,
      metadata-uri: metadata-uri
    })
    
    (map-set trees tree-id 
      (merge tree { nft-id: (some nft-id) })
    )
    (ok nft-id)
  )
)

(define-public (transfer-tree-nft (nft-id uint) (recipient principal))
  (let
    (
      (nft (unwrap! (map-get? tree-nfts nft-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner nft)) err-unauthorized)
    
    (map-set tree-nfts nft-id 
      (merge nft { owner: recipient })
    )
    (ok true)
  )
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

(define-read-only (get-tree (tree-id uint))
  (map-get? trees tree-id)
)

(define-read-only (get-tree-nft (nft-id uint))
  (map-get? tree-nfts nft-id)
)

(define-read-only (get-voting-power (member principal))
  (default-to u0 (map-get? member-voting-power member))
)

(define-read-only (get-treasury-balance)
  (var-get treasury-balance)
)

(define-read-only (is-verifier (address principal))
  (default-to false (map-get? verifiers address))
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? proposal-votes { proposal-id: proposal-id, voter: voter })
)

(define-map tree-impact
  uint
  {
    carbon-kg: uint,
    biodiversity-points: uint,
    age-months: uint,
    last-updated: uint
  }
)

(define-map planter-rewards
  principal
  {
    total-impact-score: uint,
    reward-tokens: uint,
    last-claim: uint
  }
)

(define-data-var reward-pool uint u0)

(define-public (update-tree-impact (tree-id uint) (carbon-kg uint) (biodiversity-points uint))
  (let
    (
      (tree (unwrap! (map-get? trees tree-id) err-not-found))
      (is-verifier (default-to false (map-get? verifiers tx-sender)))
      (current-impact (default-to { carbon-kg: u0, biodiversity-points: u0, age-months: u0, last-updated: u0 } 
                        (map-get? tree-impact tree-id)))
    )
    (asserts! is-verifier err-unauthorized)
    (asserts! (get verified tree) err-not-verified)
    
    (map-set tree-impact tree-id {
      carbon-kg: carbon-kg,
      biodiversity-points: biodiversity-points,
      age-months: (+ (get age-months current-impact) u1),
      last-updated: stacks-block-height
    })
    (ok true)
  )
)

(define-public (claim-impact-rewards)
  (let
    (
      (current-rewards (default-to { total-impact-score: u0, reward-tokens: u0, last-claim: u0 } 
                         (map-get? planter-rewards tx-sender)))
      (new-impact-score (calculate-planter-impact tx-sender))
      (reward-amount (/ (* (- new-impact-score (get total-impact-score current-rewards)) u100) u1000))
    )
    (asserts! (> reward-amount u0) err-insufficient-funds)
    
    (map-set planter-rewards tx-sender {
      total-impact-score: new-impact-score,
      reward-tokens: (+ (get reward-tokens current-rewards) reward-amount),
      last-claim: stacks-block-height
    })
    (ok reward-amount)
  )
)

(define-read-only (calculate-planter-impact (planter principal))
  (let
    (
      (tree-count (get count (get-planter-tree-count planter)))
      (base-score (* tree-count u100))
    )
    base-score
  )
)

(define-read-only (get-planter-tree-count (planter principal))
  (fold check-tree-planter (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10) { planter: planter, count: u0 })
)

(define-read-only (check-tree-planter (tree-id uint) (data { planter: principal, count: uint }))
  (let
    (
      (tree (map-get? trees tree-id))
    )
    (if (and (is-some tree) (is-eq (get planter (unwrap-panic tree)) (get planter data)))
      { planter: (get planter data), count: (+ (get count data) u1) }
      data
    )
  )
)

(define-read-only (get-tree-impact (tree-id uint))
  (map-get? tree-impact tree-id)
)

(define-read-only (get-planter-rewards (planter principal))
  (map-get? planter-rewards planter)
)

(define-map tree-health
  uint
  {
    current-score: uint,
    last-report-block: uint,
    total-reports: uint,
    reporter-count: uint,
    status: (string-ascii 20)
  }
)

(define-map health-reports
  { tree-id: uint, reporter: principal, report-id: uint }
  {
    health-score: uint,
    condition-notes: (string-ascii 100),
    photo-hash: (string-ascii 64),
    reported-at: uint,
    weather-impact: uint
  }
)

(define-map reporter-reputation
  principal
  {
    total-reports: uint,
    accurate-reports: uint,
    reputation-score: uint
  }
)

(define-data-var next-report-id uint u1)

(define-public (report-tree-health 
  (tree-id uint)
  (health-score uint)
  (condition-notes (string-ascii 100))
  (photo-hash (string-ascii 64))
  (weather-impact uint)
)
  (let
    (
      (tree (unwrap! (map-get? trees tree-id) err-not-found))
      (current-health (default-to 
        { current-score: u100, last-report-block: u0, total-reports: u0, reporter-count: u0, status: "healthy" }
        (map-get? tree-health tree-id)))
      (report-id (var-get next-report-id))
      (reporter-rep (default-to 
        { total-reports: u0, accurate-reports: u0, reputation-score: u50 }
        (map-get? reporter-reputation tx-sender)))
      (blocks-since-last (- stacks-block-height (get last-report-block current-health)))
    )
    (asserts! (get verified tree) err-not-verified)
    (asserts! (and (>= health-score u0) (<= health-score u100)) err-invalid-health-score)
    (asserts! (>= blocks-since-last (var-get health-report-cooldown)) err-report-too-recent)
    
    (map-set health-reports 
      { tree-id: tree-id, reporter: tx-sender, report-id: report-id }
      {
        health-score: health-score,
        condition-notes: condition-notes,
        photo-hash: photo-hash,
        reported-at: stacks-block-height,
        weather-impact: weather-impact
      })
    
    (let
      (
        (weighted-score (/ (* health-score (get reputation-score reporter-rep)) u100))
        (new-avg-score (/ (+ (* (get current-score current-health) (get total-reports current-health)) weighted-score)
                          (+ (get total-reports current-health) u1)))
        (new-status (if (< new-avg-score (var-get critical-health-threshold)) "critical" 
                       (if (< new-avg-score u70) "declining" "healthy")))
      )
      
      (map-set tree-health tree-id {
        current-score: new-avg-score,
        last-report-block: stacks-block-height,
        total-reports: (+ (get total-reports current-health) u1),
        reporter-count: (if (> (get total-reports reporter-rep) u0) 
                          (get reporter-count current-health)
                          (+ (get reporter-count current-health) u1)),
        status: new-status
      })
      
      (map-set reporter-reputation tx-sender {
        total-reports: (+ (get total-reports reporter-rep) u1),
        accurate-reports: (get accurate-reports reporter-rep),
        reputation-score: (if (< (+ (get reputation-score reporter-rep) u1) u100) 
                           (+ (get reputation-score reporter-rep) u1) 
                           u100)
      })
      
      (var-set next-report-id (+ report-id u1))
      (ok { report-id: report-id, new-health-score: new-avg-score, status: new-status })
    )
  )
)

(define-read-only (get-tree-health (tree-id uint))
  (map-get? tree-health tree-id)
)

(define-read-only (get-health-report (tree-id uint) (reporter principal) (report-id uint))
  (map-get? health-reports { tree-id: tree-id, reporter: reporter, report-id: report-id })
)

(define-read-only (get-reporter-reputation (reporter principal))
  (map-get? reporter-reputation reporter)
)

(define-read-only (get-critical-trees)
  (filter is-tree-critical (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10))
)

(define-read-only (is-tree-critical (tree-id uint))
  (let
    (
      (health (map-get? tree-health tree-id))
    )
    (if (is-some health)
      (is-eq (get status (unwrap-panic health)) "critical")
      false)
  )
)