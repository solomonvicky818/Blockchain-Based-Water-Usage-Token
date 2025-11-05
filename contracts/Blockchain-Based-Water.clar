(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_BALANCE (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_TOKEN_NOT_FOUND (err u103))
(define-constant ERR_LEASE_EXPIRED (err u104))
(define-constant ERR_LEASE_ACTIVE (err u105))
(define-constant ERR_INVALID_DURATION (err u106))
(define-constant ERR_SELF_TRANSFER (err u107))
(define-constant ERR_NO_REWARDS (err u108))
(define-constant ERR_ALREADY_CLAIMED (err u109))
(define-constant EFFICIENCY_THRESHOLD u80)
(define-constant REWARD_MULTIPLIER u5)

(define-constant ERR_REPORT_NOT_FOUND (err u200))
(define-constant ERR_ALREADY_VOTED (err u201))
(define-constant ERR_INSUFFICIENT_STAKE (err u202))
(define-constant ERR_VOTING_CLOSED (err u203))
(define-constant VOTING_PERIOD u1440)
(define-constant MIN_STAKE u100)

(define-constant PREMIUM_RATE u15)
(define-constant PAYOUT_MULTIPLIER u200)
(define-constant POLICY_DURATION u4320)
(define-constant ERR_POLICY_NOT_FOUND (err u300))
(define-constant ERR_POLICY_EXPIRED (err u301))
(define-constant ERR_CLAIM_ALREADY_MADE (err u302))
(define-constant ERR_NO_DROUGHT_DECLARED (err u303))


(define-data-var next-proposal-id uint u1)
(define-data-var total-voting-power uint u0)
(define-constant PROPOSAL_DURATION u720)
(define-constant ERR_NOT_GOVERNOR (err u400))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u401))
(define-constant ERR_PROPOSAL_EXPIRED (err u402))
(define-constant ERR_ALREADY_EXECUTED (err u403))
(define-constant ERR_INSUFFICIENT_VOTES (err u404))

(define-fungible-token water-token)

(define-map user-balances principal uint)
(define-map water-rights 
  uint 
  {
    owner: principal,
    location: (string-ascii 50),
    allocation: uint,
    used: uint,
    active: bool
  }
)

(define-map lease-agreements
  uint
  {
    lessor: principal,
    lessee: principal,
    token-id: uint,
    amount: uint,
    start-block: uint,
    end-block: uint,
    price-per-block: uint,
    active: bool
  }
)

(define-map usage-records
  {user: principal, block: uint}
  {amount: uint, verified: bool}
)

(define-data-var next-token-id uint u1)
(define-data-var next-lease-id uint u1)
(define-data-var total-supply uint u0)

(define-public (mint-water-rights (recipient principal) (location (string-ascii 50)) (allocation uint))
  (let ((token-id (var-get next-token-id)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> allocation u0) ERR_INVALID_AMOUNT)
    (try! (ft-mint? water-token allocation recipient))
    (map-set water-rights token-id {
      owner: recipient,
      location: location,
      allocation: allocation,
      used: u0,
      active: true
    })
    (var-set next-token-id (+ token-id u1))
    (var-set total-supply (+ (var-get total-supply) allocation))
    (ok token-id)
  )
)

(define-public (transfer-tokens (amount uint) (recipient principal))
  (begin
    (asserts! (not (is-eq tx-sender recipient)) ERR_SELF_TRANSFER)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (try! (ft-transfer? water-token amount tx-sender recipient))
    (ok true)
  )
)

(define-public (create-lease (token-id uint) (lessee principal) (amount uint) (duration uint) (price-per-block uint))
  (let (
    (lease-id (var-get next-lease-id))
    (current-block stacks-block-height)
    (token-info (unwrap! (map-get? water-rights token-id) ERR_TOKEN_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get owner token-info)) ERR_UNAUTHORIZED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> duration u0) ERR_INVALID_DURATION)
    (asserts! (not (is-eq tx-sender lessee)) ERR_SELF_TRANSFER)
    (asserts! (<= amount (- (get allocation token-info) (get used token-info))) ERR_INSUFFICIENT_BALANCE)
    (try! (ft-transfer? water-token amount tx-sender lessee))
    (map-set lease-agreements lease-id {
      lessor: tx-sender,
      lessee: lessee,
      token-id: token-id,
      amount: amount,
      start-block: current-block,
      end-block: (+ current-block duration),
      price-per-block: price-per-block,
      active: true
    })
    (var-set next-lease-id (+ lease-id u1))
    (ok lease-id)
  )
)

(define-public (end-lease (lease-id uint))
  (let (
    (lease-info (unwrap! (map-get? lease-agreements lease-id) ERR_TOKEN_NOT_FOUND))
    (current-block stacks-block-height)
  )
    (asserts! (or (is-eq tx-sender (get lessor lease-info)) (is-eq tx-sender (get lessee lease-info))) ERR_UNAUTHORIZED)
    (asserts! (get active lease-info) ERR_LEASE_EXPIRED)
    (try! (ft-transfer? water-token (get amount lease-info) (get lessee lease-info) (get lessor lease-info)))
    (map-set lease-agreements lease-id (merge lease-info {active: false}))
    (ok true)
  )
)

(define-public (record-usage (amount uint))
  (let ((current-block stacks-block-height))
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (>= (ft-get-balance water-token tx-sender) amount) ERR_INSUFFICIENT_BALANCE)
    (try! (ft-burn? water-token amount tx-sender))
    (map-set usage-records {user: tx-sender, block: current-block} {amount: amount, verified: false})
    (ok true)
  )
)

(define-public (verify-usage (user principal) (block uint))
  (let ((usage-key {user: user, block: block}))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (match (map-get? usage-records usage-key)
      usage-info (begin
        (map-set usage-records usage-key (merge usage-info {verified: true}))
        (ok true)
      )
      ERR_TOKEN_NOT_FOUND
    )
  )
)

(define-public (buy-tokens (amount uint))
  (begin
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (try! (stx-transfer? (* amount u1000) tx-sender CONTRACT_OWNER))
    (try! (ft-mint? water-token amount tx-sender))
    (var-set total-supply (+ (var-get total-supply) amount))
    (ok true)
  )
)

(define-public (sell-tokens (amount uint))
  (begin
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (>= (ft-get-balance water-token tx-sender) amount) ERR_INSUFFICIENT_BALANCE)
    (try! (ft-burn? water-token amount tx-sender))
    (try! (as-contract (stx-transfer? (* amount u800) tx-sender tx-sender)))
    (var-set total-supply (- (var-get total-supply) amount))
    (ok true)
  )
)

(define-read-only (get-balance (user principal))
  (ok (ft-get-balance water-token user))
)

(define-read-only (get-water-rights (token-id uint))
  (ok (map-get? water-rights token-id))
)

(define-read-only (get-lease-info (lease-id uint))
  (ok (map-get? lease-agreements lease-id))
)

(define-read-only (get-usage-record (user principal) (block uint))
  (ok (map-get? usage-records {user: user, block: block}))
)

(define-read-only (get-total-supply)
  (ok (var-get total-supply))
)

(define-read-only (is-lease-expired (lease-id uint))
  (match (map-get? lease-agreements lease-id)
    lease-info (ok (>= stacks-block-height (get end-block lease-info)))
    ERR_TOKEN_NOT_FOUND
  )
)

(define-read-only (get-available-allocation (token-id uint))
  (match (map-get? water-rights token-id)
    token-info (ok (- (get allocation token-info) (get used token-info)))
    ERR_TOKEN_NOT_FOUND
  )
)

(define-read-only (get-contract-owner)
  (ok CONTRACT_OWNER)
)

(define-map efficiency-rewards
  principal
  {
    total-saved: uint,
    last-claim-block: uint,
    efficiency-score: uint,
    rewards-earned: uint
  }
)

(define-map monthly-usage
  {user: principal, month: uint}
  {allocated: uint, used: uint, efficiency: uint}
)

(define-data-var reward-pool uint u10000)

(define-public (update-efficiency-score (user principal) (allocated uint) (used uint))
  (let (
    (current-month (/ stacks-block-height u4320))
    (efficiency-percentage (if (> allocated u0) (/ (* (- allocated used) u100) allocated) u0))
    (saved-amount (if (> allocated used) (- allocated used) u0))
    (existing-rewards (default-to {total-saved: u0, last-claim-block: u0, efficiency-score: u0, rewards-earned: u0}
                                  (map-get? efficiency-rewards user)))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set monthly-usage {user: user, month: current-month} {
      allocated: allocated,
      used: used,
      efficiency: efficiency-percentage
    })
    (map-set efficiency-rewards user {
      total-saved: (+ (get total-saved existing-rewards) saved-amount),
      last-claim-block: (get last-claim-block existing-rewards),
      efficiency-score: efficiency-percentage,
      rewards-earned: (get rewards-earned existing-rewards)
    })
    (ok true)
  )
)

(define-public (claim-efficiency-rewards)
  (let (
    (user-rewards (unwrap! (map-get? efficiency-rewards tx-sender) ERR_NO_REWARDS))
    (current-block stacks-block-height)
    (blocks-since-claim (- current-block (get last-claim-block user-rewards)))
    (reward-amount (if (>= (get efficiency-score user-rewards) EFFICIENCY_THRESHOLD)
                      (/ (* (get total-saved user-rewards) REWARD_MULTIPLIER) u100)
                      u0))
  )
    (asserts! (> reward-amount u0) ERR_NO_REWARDS)
    (asserts! (> blocks-since-claim u1440) ERR_ALREADY_CLAIMED)
    (asserts! (>= (var-get reward-pool) reward-amount) ERR_INSUFFICIENT_BALANCE)
    (try! (ft-mint? water-token reward-amount tx-sender))
    (var-set reward-pool (- (var-get reward-pool) reward-amount))
    (map-set efficiency-rewards tx-sender (merge user-rewards {
      last-claim-block: current-block,
      rewards-earned: (+ (get rewards-earned user-rewards) reward-amount)
    }))
    (ok reward-amount)
  )
)

(define-read-only (get-efficiency-rewards (user principal))
  (ok (map-get? efficiency-rewards user))
)

(define-read-only (get-monthly-usage (user principal) (month uint))
  (ok (map-get? monthly-usage {user: user, month: month}))
)

(define-read-only (calculate-potential-rewards (user principal))
  (match (map-get? efficiency-rewards user)
    user-rewards (if (>= (get efficiency-score user-rewards) EFFICIENCY_THRESHOLD)
                    (ok (/ (* (get total-saved user-rewards) REWARD_MULTIPLIER) u100))
                    (ok u0))
    (ok u0)
  )
)

(define-read-only (get-reward-pool)
  (ok (var-get reward-pool))
)


(define-map quality-reports
  uint
  {
    reporter: principal,
    location: (string-ascii 50),
    ph-level: uint,
    turbidity: uint,
    chlorine: uint,
    timestamp: uint,
    verified: bool,
    votes-for: uint,
    votes-against: uint,
    total-stake: uint
  }
)

(define-map quality-votes
  {report-id: uint, voter: principal}
  {vote: bool, stake: uint}
)

(define-map quality-badges
  principal
  {
    bronze: bool,
    silver: bool,
    gold: bool,
    reports-submitted: uint,
    verified-reports: uint
  }
)

(define-map location-quality
  (string-ascii 50)
  {
    average-ph: uint,
    average-turbidity: uint,
    average-chlorine: uint,
    total-reports: uint,
    quality-score: uint
  }
)

(define-data-var next-report-id uint u1)

(define-public (submit-quality-report (location (string-ascii 50)) (ph-level uint) (turbidity uint) (chlorine uint))
  (let ((report-id (var-get next-report-id)))
    (asserts! (and (<= ph-level u1400) (<= turbidity u1000) (<= chlorine u500)) ERR_INVALID_AMOUNT)
    (map-set quality-reports report-id {
      reporter: tx-sender,
      location: location,
      ph-level: ph-level,
      turbidity: turbidity,
      chlorine: chlorine,
      timestamp: stacks-block-height,
      verified: false,
      votes-for: u0,
      votes-against: u0,
      total-stake: u0
    })
    (var-set next-report-id (+ report-id u1))
    (ok report-id)
  )
)

(define-public (vote-on-report (report-id uint) (vote bool) (stake uint))
  (let (
    (report-info (unwrap! (map-get? quality-reports report-id) ERR_REPORT_NOT_FOUND))
    (vote-key {report-id: report-id, voter: tx-sender})
  )
    (asserts! (>= stake MIN_STAKE) ERR_INSUFFICIENT_STAKE)
    (asserts! (>= (ft-get-balance water-token tx-sender) stake) ERR_INSUFFICIENT_BALANCE)
    (asserts! (< (- stacks-block-height (get timestamp report-info)) VOTING_PERIOD) ERR_VOTING_CLOSED)
    (asserts! (is-none (map-get? quality-votes vote-key)) ERR_ALREADY_VOTED)
    (try! (ft-transfer? water-token stake tx-sender (as-contract tx-sender)))
    (map-set quality-votes vote-key {vote: vote, stake: stake})
    (map-set quality-reports report-id (merge report-info {
      votes-for: (if vote (+ (get votes-for report-info) u1) (get votes-for report-info)),
      votes-against: (if vote (get votes-against report-info) (+ (get votes-against report-info) u1)),
      total-stake: (+ (get total-stake report-info) stake)
    }))
    (ok true)
  )
)

(define-public (finalize-report (report-id uint))
  (let (
    (report-info (unwrap! (map-get? quality-reports report-id) ERR_REPORT_NOT_FOUND))
    (is-verified (> (get votes-for report-info) (get votes-against report-info)))
  )
    (asserts! (>= (- stacks-block-height (get timestamp report-info)) VOTING_PERIOD) ERR_VOTING_CLOSED)
    (map-set quality-reports report-id {
      reporter: (get reporter report-info),
      location: (get location report-info), 
      ph-level: (get ph-level report-info),
      turbidity: (get turbidity report-info),
      chlorine: (get chlorine report-info),
      timestamp: (get timestamp report-info),
      verified: is-verified,
      votes-for: (get votes-for report-info),
      votes-against: (get votes-against report-info),
      total-stake: (get total-stake report-info)
    })
    (let ((badge-ok (unwrap-panic (update-reporter-badge (get reporter report-info) is-verified))))
      (if is-verified
        (let ((location-ok (unwrap-panic (update-location-quality report-info))))
          (ok is-verified)
        )
        (ok is-verified)
      )
    )
  )
)

(define-private (update-location-quality (report {reporter: principal, location: (string-ascii 50), ph-level: uint, turbidity: uint, chlorine: uint, timestamp: uint, verified: bool, votes-for: uint, votes-against: uint, total-stake: uint}))
  (let (
    (existing-quality (default-to {average-ph: u0, average-turbidity: u0, average-chlorine: u0, total-reports: u0, quality-score: u0}
                                  (map-get? location-quality (get location report))))
    (new-total (+ (get total-reports existing-quality) u1))
    (new-avg-ph (/ (+ (* (get average-ph existing-quality) (get total-reports existing-quality)) (get ph-level report)) new-total))
    (new-avg-turbidity (/ (+ (* (get average-turbidity existing-quality) (get total-reports existing-quality)) (get turbidity report)) new-total))
    (new-avg-chlorine (/ (+ (* (get average-chlorine existing-quality) (get total-reports existing-quality)) (get chlorine report)) new-total))
    (quality-score (calculate-quality-score new-avg-ph new-avg-turbidity new-avg-chlorine))
  )
    (map-set location-quality (get location report) {
      average-ph: new-avg-ph,
      average-turbidity: new-avg-turbidity,
      average-chlorine: new-avg-chlorine,
      total-reports: new-total,
      quality-score: quality-score
    })
    (ok true)
  )
)

(define-private (update-reporter-badge (reporter principal) (verified bool))
  (let (
    (existing-badge (default-to {bronze: false, silver: false, gold: false, reports-submitted: u0, verified-reports: u0}
                                (map-get? quality-badges reporter)))
    (new-submitted (+ (get reports-submitted existing-badge) u1))
    (new-verified (if verified (+ (get verified-reports existing-badge) u1) (get verified-reports existing-badge)))
  )
    (map-set quality-badges reporter {
      bronze: (or (get bronze existing-badge) (>= new-verified u5)),
      silver: (or (get silver existing-badge) (>= new-verified u15)),
      gold: (or (get gold existing-badge) (>= new-verified u30)),
      reports-submitted: new-submitted,
      verified-reports: new-verified
    })
    (ok true)
  )
)

(define-private (calculate-quality-score (ph uint) (turbidity uint) (chlorine uint))
  (let (
    (ph-score (if (and (>= ph u650) (<= ph u850)) u100 u50))
    (turbidity-score (if (<= turbidity u100) u100 u50))
    (chlorine-score (if (and (>= chlorine u20) (<= chlorine u400)) u100 u50))
  )
    (/ (+ ph-score turbidity-score chlorine-score) u3)
  )
)

(define-read-only (get-quality-report (report-id uint))
  (ok (map-get? quality-reports report-id))
)

(define-read-only (get-location-quality (location (string-ascii 50)))
  (ok (map-get? location-quality location))
)

(define-read-only (get-user-badge (user principal))
  (ok (map-get? quality-badges user))
)


(define-map insurance-policies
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

(define-map drought-declarations
  uint
  {
    declared-block: uint,
    severity-level: uint,
    affected-locations: (list 10 (string-ascii 50)),
    active: bool
  }
)

(define-data-var next-policy-id uint u1)
(define-data-var next-drought-id uint u1)
(define-data-var insurance-pool uint u50000)

(define-public (purchase-insurance (coverage-amount uint))
  (let (
    (policy-id (var-get next-policy-id))
    (premium-cost (/ (* coverage-amount PREMIUM_RATE) u100))
    (current-block stacks-block-height)
  )
    (asserts! (> coverage-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (>= (ft-get-balance water-token tx-sender) premium-cost) ERR_INSUFFICIENT_BALANCE)
    (try! (ft-transfer? water-token premium-cost tx-sender (as-contract tx-sender)))
    (var-set insurance-pool (+ (var-get insurance-pool) premium-cost))
    (map-set insurance-policies policy-id {
      holder: tx-sender,
      coverage-amount: coverage-amount,
      premium-paid: premium-cost,
      start-block: current-block,
      end-block: (+ current-block POLICY_DURATION),
      active: true,
      claimed: false
    })
    (var-set next-policy-id (+ policy-id u1))
    (ok policy-id)
  )
)

(define-public (declare-drought (severity-level uint) (locations (list 10 (string-ascii 50))))
  (let ((drought-id (var-get next-drought-id)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (and (>= severity-level u1) (<= severity-level u5)) ERR_INVALID_AMOUNT)
    (map-set drought-declarations drought-id {
      declared-block: stacks-block-height,
      severity-level: severity-level,
      affected-locations: locations,
      active: true
    })
    (var-set next-drought-id (+ drought-id u1))
    (ok drought-id)
  )
)

(define-public (claim-insurance (policy-id uint) (drought-id uint))
  (let (
    (policy-info (unwrap! (map-get? insurance-policies policy-id) ERR_POLICY_NOT_FOUND))
    (drought-info (unwrap! (map-get? drought-declarations drought-id) ERR_NO_DROUGHT_DECLARED))
    (payout-amount (/ (* (get coverage-amount policy-info) (get severity-level drought-info) PAYOUT_MULTIPLIER) u1000))
  )
    (asserts! (is-eq tx-sender (get holder policy-info)) ERR_UNAUTHORIZED)
    (asserts! (get active policy-info) ERR_POLICY_EXPIRED)
    (asserts! (not (get claimed policy-info)) ERR_CLAIM_ALREADY_MADE)
    (asserts! (get active drought-info) ERR_NO_DROUGHT_DECLARED)
    (asserts! (< stacks-block-height (get end-block policy-info)) ERR_POLICY_EXPIRED)
    (asserts! (>= (var-get insurance-pool) payout-amount) ERR_INSUFFICIENT_BALANCE)
    (try! (as-contract (ft-transfer? water-token payout-amount tx-sender (get holder policy-info))))
    (var-set insurance-pool (- (var-get insurance-pool) payout-amount))
    (map-set insurance-policies policy-id (merge policy-info {claimed: true}))
    (ok payout-amount)
  )
)

(define-read-only (get-insurance-policy (policy-id uint))
  (ok (map-get? insurance-policies policy-id))
)

(define-read-only (get-drought-status (drought-id uint))
  (ok (map-get? drought-declarations drought-id))
)

(define-read-only (get-insurance-pool-balance)
  (ok (var-get insurance-pool))
)

(define-read-only (calculate-premium (coverage-amount uint))
  (ok (/ (* coverage-amount PREMIUM_RATE) u100))
)


(define-map governance-proposals
  uint
  {
    proposer: principal,
    proposal-type: (string-ascii 20),
    target-token-id: uint,
    new-allocation: uint,
    new-owner: (optional principal),
    executed: bool,
    votes-for: uint,
    votes-against: uint,
    created-block: uint,
    expiry-block: uint
  }
)

(define-map proposal-votes
  {proposal-id: uint, voter: principal}
  bool
)

(define-map governors
  principal
  {voting-power: uint, active: bool}
)

(define-public (designate-governor (governor principal) (voting-power uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> voting-power u0) ERR_INVALID_AMOUNT)
    (map-set governors governor {voting-power: voting-power, active: true})
    (var-set total-voting-power (+ (var-get total-voting-power) voting-power))
    (ok true)
  )
)

(define-public (propose-allocation-change (token-id uint) (new-allocation uint))
  (let (
    (proposal-id (var-get next-proposal-id))
    (governor-info (unwrap! (map-get? governors tx-sender) ERR_NOT_GOVERNOR))
  )
    (asserts! (get active governor-info) ERR_NOT_GOVERNOR)
    (asserts! (is-some (map-get? water-rights token-id)) ERR_TOKEN_NOT_FOUND)
    (map-set governance-proposals proposal-id {
      proposer: tx-sender,
      proposal-type: "allocation",
      target-token-id: token-id,
      new-allocation: new-allocation,
      new-owner: none,
      executed: false,
      votes-for: u0,
      votes-against: u0,
      created-block: stacks-block-height,
      expiry-block: (+ stacks-block-height PROPOSAL_DURATION)
    })
    (var-set next-proposal-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

(define-public (vote-on-proposal (proposal-id uint) (support bool))
  (let (
    (proposal (unwrap! (map-get? governance-proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (governor-info (unwrap! (map-get? governors tx-sender) ERR_NOT_GOVERNOR))
    (vote-key {proposal-id: proposal-id, voter: tx-sender})
  )
    (asserts! (get active governor-info) ERR_NOT_GOVERNOR)
    (asserts! (< stacks-block-height (get expiry-block proposal)) ERR_PROPOSAL_EXPIRED)
    (asserts! (is-none (map-get? proposal-votes vote-key)) ERR_ALREADY_VOTED)
    (map-set proposal-votes vote-key support)
    (map-set governance-proposals proposal-id (merge proposal {
      votes-for: (if support (+ (get votes-for proposal) (get voting-power governor-info)) (get votes-for proposal)),
      votes-against: (if support (get votes-against proposal) (+ (get votes-against proposal) (get voting-power governor-info)))
    }))
    (ok true)
  )
)

(define-public (execute-proposal (proposal-id uint))
  (let (
    (proposal (unwrap! (map-get? governance-proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (token-info (unwrap! (map-get? water-rights (get target-token-id proposal)) ERR_TOKEN_NOT_FOUND))
    (required-votes (/ (* (var-get total-voting-power) u51) u100))
  )
    (asserts! (>= stacks-block-height (get expiry-block proposal)) ERR_PROPOSAL_EXPIRED)
    (asserts! (not (get executed proposal)) ERR_ALREADY_EXECUTED)
    (asserts! (>= (get votes-for proposal) required-votes) ERR_INSUFFICIENT_VOTES)
    (map-set water-rights (get target-token-id proposal) (merge token-info {allocation: (get new-allocation proposal)}))
    (map-set governance-proposals proposal-id (merge proposal {executed: true}))
    (ok true)
  )
)

(define-read-only (get-proposal (proposal-id uint))
  (ok (map-get? governance-proposals proposal-id))
)

(define-read-only (get-governor-info (governor principal))
  (ok (map-get? governors governor))
)


(define-map marketplace-orders
  uint
  {
    creator: principal,
    order-type: (string-ascii 4),
    amount: uint,
    price-per-token: uint,
    filled: uint,
    escrowed-stx: uint,
    escrowed-tokens: uint,
    active: bool,
    created-block: uint
  }
)

(define-map user-order-history
  principal
  {total-orders: uint, total-volume: uint}
)

(define-data-var next-order-id uint u1)
(define-data-var marketplace-fee-rate uint u2)
(define-data-var collected-fees uint u0)

(define-constant ERR_ORDER_NOT_FOUND (err u500))
(define-constant ERR_INVALID_ORDER_TYPE (err u501))
(define-constant ERR_ORDER_INACTIVE (err u502))
(define-constant ERR_INSUFFICIENT_LIQUIDITY (err u503))
(define-constant ERR_INVALID_FILL_AMOUNT (err u504))

(define-public (create-sell-order (amount uint) (price-per-token uint))
  (let ((order-id (var-get next-order-id)))
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> price-per-token u0) ERR_INVALID_AMOUNT)
    (asserts! (>= (ft-get-balance water-token tx-sender) amount) ERR_INSUFFICIENT_BALANCE)
    (try! (ft-transfer? water-token amount tx-sender (as-contract tx-sender)))
    (map-set marketplace-orders order-id {
      creator: tx-sender,
      order-type: "sell",
      amount: amount,
      price-per-token: price-per-token,
      filled: u0,
      escrowed-stx: u0,
      escrowed-tokens: amount,
      active: true,
      created-block: stacks-block-height
    })
    (var-set next-order-id (+ order-id u1))
    (ok order-id)
  )
)

(define-public (create-buy-order (amount uint) (price-per-token uint))
  (let (
    (order-id (var-get next-order-id))
    (total-stx (* amount price-per-token))
  )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> price-per-token u0) ERR_INVALID_AMOUNT)
    (try! (stx-transfer? total-stx tx-sender (as-contract tx-sender)))
    (map-set marketplace-orders order-id {
      creator: tx-sender,
      order-type: "buy",
      amount: amount,
      price-per-token: price-per-token,
      filled: u0,
      escrowed-stx: total-stx,
      escrowed-tokens: u0,
      active: true,
      created-block: stacks-block-height
    })
    (var-set next-order-id (+ order-id u1))
    (ok order-id)
  )
)

(define-public (fill-order (order-id uint) (fill-amount uint))
  (let ((order (unwrap! (map-get? marketplace-orders order-id) ERR_ORDER_NOT_FOUND)))
    (asserts! (get active order) ERR_ORDER_INACTIVE)
    (asserts! (> fill-amount u0) ERR_INVALID_FILL_AMOUNT)
    (asserts! (<= fill-amount (- (get amount order) (get filled order))) ERR_INVALID_FILL_AMOUNT)
    (ok (if (is-eq (get order-type order) "sell")
      (fill-sell-order order order-id fill-amount)
      (fill-buy-order order order-id fill-amount)
    ))
  )
)

(define-private (fill-sell-order (order {creator: principal, order-type: (string-ascii 4), amount: uint, price-per-token: uint, filled: uint, escrowed-stx: uint, escrowed-tokens: uint, active: bool, created-block: uint}) (order-id uint) (fill-amount uint))
  (begin
    (unwrap-panic (stx-transfer? (* fill-amount (get price-per-token order)) tx-sender (get creator order)))
    (unwrap-panic (as-contract (ft-transfer? water-token fill-amount tx-sender (get creator order))))
    (map-set marketplace-orders order-id (merge order {
      filled: (+ (get filled order) fill-amount),
      active: (< (+ (get filled order) fill-amount) (get amount order))
    }))
    true
  )
)

(define-private (fill-buy-order (order {creator: principal, order-type: (string-ascii 4), amount: uint, price-per-token: uint, filled: uint, escrowed-stx: uint, escrowed-tokens: uint, active: bool, created-block: uint}) (order-id uint) (fill-amount uint))
  (begin
    (unwrap-panic (ft-transfer? water-token fill-amount tx-sender (get creator order)))
    (unwrap-panic (as-contract (stx-transfer? (* fill-amount (get price-per-token order)) tx-sender (get creator order))))
    (map-set marketplace-orders order-id (merge order {
      filled: (+ (get filled order) fill-amount),
      active: (< (+ (get filled order) fill-amount) (get amount order))
    }))
    true
  )
)

(define-public (cancel-order (order-id uint))
  (let ((order (unwrap! (map-get? marketplace-orders order-id) ERR_ORDER_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get creator order)) ERR_UNAUTHORIZED)
    (asserts! (get active order) ERR_ORDER_INACTIVE)
    (if (is-eq (get order-type order) "sell")
      (try! (as-contract (ft-transfer? water-token (- (get escrowed-tokens order) (get filled order)) tx-sender (get creator order))))
      (try! (as-contract (stx-transfer? (- (get escrowed-stx order) (* (get filled order) (get price-per-token order))) tx-sender (get creator order))))
    )
    (map-set marketplace-orders order-id (merge order {active: false}))
    (ok true)
  )
)

(define-read-only (get-order (order-id uint))
  (ok (map-get? marketplace-orders order-id))
)

(define-read-only (get-order-remaining (order-id uint))
  (match (map-get? marketplace-orders order-id)
    order (ok (- (get amount order) (get filled order)))
    ERR_ORDER_NOT_FOUND
  )
)