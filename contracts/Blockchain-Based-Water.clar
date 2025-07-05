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