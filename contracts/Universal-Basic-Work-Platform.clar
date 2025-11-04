(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_TASK_NOT_FOUND (err u101))
(define-constant ERR_TASK_ALREADY_COMPLETED (err u102))
(define-constant ERR_TASK_NOT_COMPLETED (err u103))
(define-constant ERR_INSUFFICIENT_FUNDS (err u104))
(define-constant ERR_INVALID_AMOUNT (err u105))
(define-constant ERR_TASK_EXPIRED (err u106))
(define-constant ERR_ALREADY_VERIFIED (err u107))
(define-constant ERR_NOT_TASK_CREATOR (err u108))
(define-constant ERR_TEMPLATE_NOT_FOUND (err u109))
(define-constant ERR_TEMPLATE_ALREADY_EXISTS (err u110))

(define-constant ERR_DISPUTE_NOT_FOUND (err u111))
(define-constant ERR_DISPUTE_ALREADY_EXISTS (err u112))
(define-constant ERR_DISPUTE_ALREADY_RESOLVED (err u113))
(define-constant ERR_NOT_DISPUTE_CREATOR (err u114))
(define-constant ERR_ALREADY_VOTED (err u115))

(define-constant ERR_BADGE_NOT_FOUND (err u116))
(define-constant ERR_BADGE_ALREADY_OWNED (err u117))

(define-constant ERR_REFERRAL_EXISTS (err u118))
(define-constant ERR_CANNOT_REFER_SELF (err u119))
(define-constant ERR_NO_REFERRAL_BONUS (err u120))

(define-data-var referral-bonus-percent uint u5)

(define-data-var next-badge-id uint u1)

(define-data-var next-dispute-id uint u1)
(define-data-var dispute-voting-period uint u144)

(define-data-var next-template-id uint u1)

(define-fungible-token ubi-token)

(define-data-var next-task-id uint u1)
(define-data-var total-ubi-issued uint u0)
(define-data-var verification-threshold uint u3)

(define-map tasks
  uint
  {
    creator: principal,
    worker: (optional principal),
    title: (string-ascii 100),
    description: (string-ascii 500),
    reward: uint,
    created-at: uint,
    expires-at: uint,
    completed: bool,
    verified: bool,
    verification-count: uint
  }
)

(define-map task-verifications
  { task-id: uint, verifier: principal }
  bool
)

(define-map user-stats
  principal
  {
    tasks-completed: uint,
    tasks-created: uint,
    total-earned: uint,
    reputation-score: uint
  }
)

(define-map authorized-verifiers principal bool)

(define-private (get-user-stats-or-default (user principal))
  (default-to
    { tasks-completed: u0, tasks-created: u0, total-earned: u0, reputation-score: u0 }
    (map-get? user-stats user)
  )
)

(define-private (update-user-stats (user principal) (stats { tasks-completed: uint, tasks-created: uint, total-earned: uint, reputation-score: uint }))
  (map-set user-stats user stats)
)

(define-public (initialize-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (try! (ft-mint? ubi-token u1000000 CONTRACT_OWNER))
    (map-set authorized-verifiers CONTRACT_OWNER true)
    (ok true)
  )
)

(define-public (add-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (map-set authorized-verifiers verifier true)
    (ok true)
  )
)

(define-public (remove-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (map-delete authorized-verifiers verifier)
    (ok true)
  )
)

(define-public (create-task (title (string-ascii 100)) (description (string-ascii 500)) (reward uint) (duration uint))
  (let
    (
      (task-id (var-get next-task-id))
      (current-block stacks-block-height)
      (creator-stats (get-user-stats-or-default tx-sender))
    )
    (asserts! (> reward u0) ERR_INVALID_AMOUNT)
    (try! (ft-transfer? ubi-token reward tx-sender (as-contract tx-sender)))
    (map-set tasks task-id
      {
        creator: tx-sender,
        worker: none,
        title: title,
        description: description,
        reward: reward,
        created-at: current-block,
        expires-at: (+ current-block duration),
        completed: false,
        verified: false,
        verification-count: u0
      }
    )
    (update-user-stats tx-sender
      (merge creator-stats { tasks-created: (+ (get tasks-created creator-stats) u1) })
    )
    (var-set next-task-id (+ task-id u1))
    (ok task-id)
  )
)

(define-public (accept-task (task-id uint))
  (let
    (
      (task (unwrap! (map-get? tasks task-id) ERR_TASK_NOT_FOUND))
    )
    (asserts! (is-none (get worker task)) ERR_TASK_ALREADY_COMPLETED)
    (asserts! (< stacks-block-height (get expires-at task)) ERR_TASK_EXPIRED)
    (map-set tasks task-id
      (merge task { worker: (some tx-sender) })
    )
    (ok true)
  )
)

(define-public (complete-task (task-id uint))
  (let
    (
      (task (unwrap! (map-get? tasks task-id) ERR_TASK_NOT_FOUND))
      (worker (unwrap! (get worker task) ERR_NOT_AUTHORIZED))
    )
    (asserts! (is-eq tx-sender worker) ERR_NOT_AUTHORIZED)
    (asserts! (not (get completed task)) ERR_TASK_ALREADY_COMPLETED)
    (asserts! (< stacks-block-height (get expires-at task)) ERR_TASK_EXPIRED)
    (map-set tasks task-id
      (merge task { completed: true })
    )
    (ok true)
  )
)

(define-public (verify-task (task-id uint))
  (let
    (
      (task (unwrap! (map-get? tasks task-id) ERR_TASK_NOT_FOUND))
      (verification-key { task-id: task-id, verifier: tx-sender })
      (current-verifications (get verification-count task))
      (threshold (var-get verification-threshold))
    )
    (asserts! (default-to false (map-get? authorized-verifiers tx-sender)) ERR_NOT_AUTHORIZED)
    (asserts! (get completed task) ERR_TASK_NOT_COMPLETED)
    (asserts! (not (get verified task)) ERR_ALREADY_VERIFIED)
    (asserts! (is-none (map-get? task-verifications verification-key)) ERR_ALREADY_VERIFIED)
    (map-set task-verifications verification-key true)
    (let
      (
        (new-verification-count (+ current-verifications u1))
        (should-verify (>= new-verification-count threshold))
      )
      (if should-verify
        (begin
          (map-set tasks task-id
            (merge task { verified: true, verification-count: new-verification-count })
          )
          (try! (distribute-reward task-id))
          (ok true)
        )
        (begin
          (map-set tasks task-id
            (merge task { verification-count: new-verification-count })
          )
          (ok true)
        )
      )
    )
  )
)

(define-private (distribute-reward (task-id uint))
  (let
    (
      (task (unwrap! (map-get? tasks task-id) ERR_TASK_NOT_FOUND))
      (worker (unwrap! (get worker task) ERR_NOT_AUTHORIZED))
      (reward (get reward task))
      (worker-stats (get-user-stats-or-default worker))
    )
    (try! (as-contract (ft-transfer? ubi-token reward tx-sender worker)))
    (update-user-stats worker
      (merge worker-stats 
        { 
          tasks-completed: (+ (get tasks-completed worker-stats) u1),
          total-earned: (+ (get total-earned worker-stats) reward),
          reputation-score: (+ (get reputation-score worker-stats) u10)
        }
      )
    )
    (var-set total-ubi-issued (+ (var-get total-ubi-issued) reward))
    (ok true)
  )
)

(define-public (cancel-task (task-id uint))
  (let
    (
      (task (unwrap! (map-get? tasks task-id) ERR_TASK_NOT_FOUND))
      (reward (get reward task))
    )
    (asserts! (is-eq tx-sender (get creator task)) ERR_NOT_TASK_CREATOR)
    (asserts! (not (get completed task)) ERR_TASK_ALREADY_COMPLETED)
    (try! (as-contract (ft-transfer? ubi-token reward tx-sender (get creator task))))
    (map-delete tasks task-id)
    (ok true)
  )
)

(define-public (fund-contract (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (try! (ft-mint? ubi-token amount CONTRACT_OWNER))
    (ok true)
  )
)

(define-read-only (get-task (task-id uint))
  (map-get? tasks task-id)
)

(define-read-only (get-user-profile (user principal))
  (get-user-stats-or-default user)
)

(define-read-only (get-contract-stats)
  {
    total-tasks: (- (var-get next-task-id) u1),
    total-ubi-issued: (var-get total-ubi-issued),
    verification-threshold: (var-get verification-threshold)
  }
)

(define-read-only (get-token-balance (user principal))
  (ft-get-balance ubi-token user)
)

(define-read-only (is-verifier (user principal))
  (default-to false (map-get? authorized-verifiers user))
)

(define-read-only (has-verified-task (task-id uint) (verifier principal))
  (default-to false (map-get? task-verifications { task-id: task-id, verifier: verifier }))
)


(define-map task-templates
  uint
  {
    creator: principal,
    name: (string-ascii 50),
    title: (string-ascii 100),
    description: (string-ascii 500),
    default-reward: uint,
    default-duration: uint,
    created-at: uint,
    usage-count: uint
  }
)

(define-map user-templates
  { creator: principal, name: (string-ascii 50) }
  uint
)

(define-public (create-template (name (string-ascii 50)) (title (string-ascii 100)) (description (string-ascii 500)) (default-reward uint) (default-duration uint))
  (let
    (
      (template-id (var-get next-template-id))
      (template-key { creator: tx-sender, name: name })
    )
    (asserts! (> default-reward u0) ERR_INVALID_AMOUNT)
    (asserts! (> default-duration u0) ERR_INVALID_AMOUNT)
    (asserts! (is-none (map-get? user-templates template-key)) ERR_TEMPLATE_ALREADY_EXISTS)
    (map-set task-templates template-id
      {
        creator: tx-sender,
        name: name,
        title: title,
        description: description,
        default-reward: default-reward,
        default-duration: default-duration,
        created-at: stacks-block-height,
        usage-count: u0
      }
    )
    (map-set user-templates template-key template-id)
    (var-set next-template-id (+ template-id u1))
    (ok template-id)
  )
)

(define-public (create-task-from-template (template-id uint))
  (let
    (
      (template (unwrap! (map-get? task-templates template-id) ERR_TEMPLATE_NOT_FOUND))
      (title (get title template))
      (description (get description template))
      (reward (get default-reward template))
      (duration (get default-duration template))
    )
    (map-set task-templates template-id
      (merge template { usage-count: (+ (get usage-count template) u1) })
    )
    (create-task title description reward duration)
  )
)

(define-read-only (get-template (template-id uint))
  (map-get? task-templates template-id)
)

(define-read-only (get-user-template-id (creator principal) (name (string-ascii 50)))
  (map-get? user-templates { creator: creator, name: name })
)

(define-read-only (get-template-stats)
  {
    total-templates: (- (var-get next-template-id) u1)
  }
)


(define-map task-disputes
  uint
  {
    task-id: uint,
    worker: principal,
    reason: (string-ascii 200),
    created-at: uint,
    expires-at: uint,
    resolved: bool,
    votes-for: uint,
    votes-against: uint,
    outcome: (optional bool)
  }
)

(define-map dispute-votes
  { dispute-id: uint, voter: principal }
  bool
)

(define-map task-dispute-lookup
  uint
  uint
)

(define-public (file-dispute (task-id uint) (reason (string-ascii 200)))
  (let
    (
      (task (unwrap! (map-get? tasks task-id) ERR_TASK_NOT_FOUND))
      (worker (unwrap! (get worker task) ERR_NOT_AUTHORIZED))
      (dispute-id (var-get next-dispute-id))
      (current-block stacks-block-height)
      (voting-period (var-get dispute-voting-period))
    )
    (asserts! (is-eq tx-sender worker) ERR_NOT_AUTHORIZED)
    (asserts! (get completed task) ERR_TASK_NOT_COMPLETED)
    (asserts! (not (get verified task)) ERR_ALREADY_VERIFIED)
    (asserts! (is-none (map-get? task-dispute-lookup task-id)) ERR_DISPUTE_ALREADY_EXISTS)
    (map-set task-disputes dispute-id
      {
        task-id: task-id,
        worker: tx-sender,
        reason: reason,
        created-at: current-block,
        expires-at: (+ current-block voting-period),
        resolved: false,
        votes-for: u0,
        votes-against: u0,
        outcome: none
      }
    )
    (map-set task-dispute-lookup task-id dispute-id)
    (var-set next-dispute-id (+ dispute-id u1))
    (ok dispute-id)
  )
)

(define-public (vote-on-dispute (dispute-id uint) (vote-for bool))
  (let
    (
      (dispute (unwrap! (map-get? task-disputes dispute-id) ERR_DISPUTE_NOT_FOUND))
      (vote-key { dispute-id: dispute-id, voter: tx-sender })
      (current-block stacks-block-height)
    )
    (asserts! (default-to false (map-get? authorized-verifiers tx-sender)) ERR_NOT_AUTHORIZED)
    (asserts! (not (get resolved dispute)) ERR_DISPUTE_ALREADY_RESOLVED)
    (asserts! (< current-block (get expires-at dispute)) ERR_TASK_EXPIRED)
    (asserts! (is-none (map-get? dispute-votes vote-key)) ERR_ALREADY_VOTED)
    (map-set dispute-votes vote-key true)
    (if vote-for
      (map-set task-disputes dispute-id
        (merge dispute { votes-for: (+ (get votes-for dispute) u1) })
      )
      (map-set task-disputes dispute-id
        (merge dispute { votes-against: (+ (get votes-against dispute) u1) })
      )
    )
    (try! (resolve-dispute-if-ready dispute-id))
    (ok true)
  )
)

(define-private (resolve-dispute-if-ready (dispute-id uint))
  (let
    (
      (dispute (unwrap! (map-get? task-disputes dispute-id) ERR_DISPUTE_NOT_FOUND))
      (total-votes (+ (get votes-for dispute) (get votes-against dispute)))
      (votes-for (get votes-for dispute))
      (votes-against (get votes-against dispute))
      (current-block stacks-block-height)
    )
    (if (or (>= total-votes u5) (>= current-block (get expires-at dispute)))
      (begin
        (let
          (
            (worker-wins (> votes-for votes-against))
            (task-id (get task-id dispute))
          )
          (map-set task-disputes dispute-id
            (merge dispute { resolved: true, outcome: (some worker-wins) })
          )
          (if worker-wins
            (as-contract (verify-task task-id))
            (ok true)
          )
        )
      )
      (ok true)
    )
  )
)

(define-read-only (get-dispute (dispute-id uint))
  (map-get? task-disputes dispute-id)
)

(define-read-only (get-task-dispute (task-id uint))
  (let
    (
      (dispute-id-opt (map-get? task-dispute-lookup task-id))
    )
    (match dispute-id-opt
      dispute-id (map-get? task-disputes dispute-id)
      none
    )
  )
)

(define-read-only (has-voted-on-dispute (dispute-id uint) (voter principal))
  (default-to false (map-get? dispute-votes { dispute-id: dispute-id, voter: voter }))
)

(define-map task-performance
  uint
  {
    completion-time: uint,
    efficiency-score: uint,
    complexity-rating: uint,
    reward-per-block: uint
  }
)

(define-map user-performance-analytics
  principal
  {
    avg-efficiency-score: uint,
    total-completion-time: uint,
    fastest-completion: uint,
    preferred-reward-range: uint,
    completion-streak: uint,
    analytics-updated-at: uint
  }
)

(define-map platform-performance-metrics
  (string-ascii 20)
  uint
)

(define-private (calculate-efficiency-score (completion-time uint) (task-duration uint) (reward uint))
  (let
    (
      (duration-factor (if (> task-duration u0) (/ (* u100 task-duration) (+ task-duration completion-time)) u50))
      (reward-factor (if (<= (/ reward u10) u50) (/ reward u10) u50))
      (base-score (+ duration-factor reward-factor))
    )
    (if (<= base-score u100) base-score u100)
  )
)

(define-private (update-performance-metrics (task-id uint) (worker principal) (completion-time uint) (reward uint) (task-duration uint))
  (let
    (
      (efficiency-score (calculate-efficiency-score completion-time task-duration reward))
      (complexity-rating (if (<= (+ (/ reward u20) (/ task-duration u10)) u100) (+ (/ reward u20) (/ task-duration u10)) u100))
      (reward-per-block (if (> completion-time u0) (/ reward completion-time) u0))
      (current-analytics (default-to 
        { avg-efficiency-score: u0, total-completion-time: u0, fastest-completion: u999999, preferred-reward-range: u0, completion-streak: u0, analytics-updated-at: u0 }
        (map-get? user-performance-analytics worker)
      ))
      (task-count (get tasks-completed (get-user-stats-or-default worker)))
      (new-avg-efficiency (if (> task-count u0) (/ (+ (* (get avg-efficiency-score current-analytics) (- task-count u1)) efficiency-score) task-count) efficiency-score))
      (new-total-time (+ (get total-completion-time current-analytics) completion-time))
      (new-fastest (if (<= (get fastest-completion current-analytics) completion-time) (get fastest-completion current-analytics) completion-time))
      (new-streak (if (>= efficiency-score u70) (+ (get completion-streak current-analytics) u1) u0))
    )
    (map-set task-performance task-id
      {
        completion-time: completion-time,
        efficiency-score: efficiency-score,
        complexity-rating: complexity-rating,
        reward-per-block: reward-per-block
      }
    )
    (map-set user-performance-analytics worker
      (merge current-analytics
        {
          avg-efficiency-score: new-avg-efficiency,
          total-completion-time: new-total-time,
          fastest-completion: new-fastest,
          preferred-reward-range: reward,
          completion-streak: new-streak,
          analytics-updated-at: stacks-block-height
        }
      )
    )
    (map-set platform-performance-metrics "total-tasks-analyzed" 
      (+ (default-to u0 (map-get? platform-performance-metrics "total-tasks-analyzed")) u1)
    )
    (ok true)
  )
)

(define-read-only (get-task-performance (task-id uint))
  (map-get? task-performance task-id)
)

(define-read-only (get-user-analytics (user principal))
  (map-get? user-performance-analytics user)
)

(define-read-only (get-platform-analytics)
  {
    total-analyzed: (default-to u0 (map-get? platform-performance-metrics "total-tasks-analyzed")),
    avg-platform-efficiency: (default-to u0 (map-get? platform-performance-metrics "avg-efficiency"))
  }
)

(define-map skill-badges
  uint
  {
    category: (string-ascii 30),
    level: uint,
    min-tasks: uint,
    min-reputation: uint,
    badge-name: (string-ascii 50)
  }
)

(define-map user-badges
  { user: principal, badge-id: uint }
  { earned-at: uint, tasks-at-earning: uint }
)

(define-map user-category-stats
  { user: principal, category: (string-ascii 30) }
  { tasks-completed: uint, category-reputation: uint }
)

(define-public (create-skill-badge (category (string-ascii 30)) (level uint) (min-tasks uint) (min-reputation uint) (badge-name (string-ascii 50)))
  (let
    (
      (badge-id (var-get next-badge-id))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (map-set skill-badges badge-id
      {
        category: category,
        level: level,
        min-tasks: min-tasks,
        min-reputation: min-reputation,
        badge-name: badge-name
      }
    )
    (var-set next-badge-id (+ badge-id u1))
    (ok badge-id)
  )
)

(define-public (award-badge-to-user (user principal) (badge-id uint))
  (let
    (
      (badge (unwrap! (map-get? skill-badges badge-id) ERR_BADGE_NOT_FOUND))
      (badge-user-stats (get-user-stats-or-default user))
      (badge-key { user: user, badge-id: badge-id })
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (is-none (map-get? user-badges badge-key)) ERR_BADGE_ALREADY_OWNED)
    (map-set user-badges badge-key
      {
        earned-at: stacks-block-height,
        tasks-at-earning: (get tasks-completed badge-user-stats)
      }
    )
    (ok true)
  )
)

(define-public (record-task-category (task-id uint) (category (string-ascii 30)))
  (let
    (
      (task (unwrap! (map-get? tasks task-id) ERR_TASK_NOT_FOUND))
      (worker (unwrap! (get worker task) ERR_NOT_AUTHORIZED))
      (category-key { user: worker, category: category })
      (current-stats (default-to { tasks-completed: u0, category-reputation: u0 } (map-get? user-category-stats category-key)))
    )
    (asserts! (is-eq tx-sender worker) ERR_NOT_AUTHORIZED)
    (asserts! (get completed task) ERR_TASK_NOT_COMPLETED)
    (map-set user-category-stats category-key
      {
        tasks-completed: (+ (get tasks-completed current-stats) u1),
        category-reputation: (+ (get category-reputation current-stats) u5)
      }
    )
    (ok true)
  )
)

(define-read-only (get-badge-details (badge-id uint))
  (map-get? skill-badges badge-id)
)

(define-read-only (has-user-badge (user principal) (badge-id uint))
  (map-get? user-badges { user: user, badge-id: badge-id })
)

(define-read-only (get-user-category-stats (user principal) (category (string-ascii 30)))
  (map-get? user-category-stats { user: user, category: category })
)

(define-map worker-referrals
  principal
  { referrer: principal, joined-at: uint, bonus-earned: uint }
)

(define-map referrer-earnings
  principal
  { total-referrals: uint, total-bonus: uint, active-referrals: uint }
)

(define-map referral-bonuses-pending
  principal
  uint
)

(define-public (register-referral (new-worker principal) (referrer principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (not (is-eq new-worker referrer)) ERR_CANNOT_REFER_SELF)
    (asserts! (is-none (map-get? worker-referrals new-worker)) ERR_REFERRAL_EXISTS)
    (map-set worker-referrals new-worker
      { referrer: referrer, joined-at: stacks-block-height, bonus-earned: u0 }
    )
    (let
      ((referrer-stats (default-to 
         { total-referrals: u0, total-bonus: u0, active-referrals: u0 }
         (map-get? referrer-earnings referrer))))
      (map-set referrer-earnings referrer
        (merge referrer-stats 
          { total-referrals: (+ (get total-referrals referrer-stats) u1),
            active-referrals: (+ (get active-referrals referrer-stats) u1) }))
    )
    (ok true)
  )
)

(define-public (claim-referral-bonus)
  (let
    ((pending-bonus (default-to u0 (map-get? referral-bonuses-pending tx-sender))))
    (asserts! (> pending-bonus u0) ERR_NO_REFERRAL_BONUS)
    (try! (as-contract (ft-transfer? ubi-token pending-bonus tx-sender tx-sender)))
    (map-delete referral-bonuses-pending tx-sender)
    (ok pending-bonus)
  )
)

(define-public (set-referral-bonus-percent (new-percent uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (var-set referral-bonus-percent new-percent)
    (ok true)
  )
)

(define-read-only (get-worker-referral-info (worker principal))
  (map-get? worker-referrals worker)
)

(define-read-only (get-referrer-stats (referrer principal))
  (map-get? referrer-earnings referrer)
)

(define-read-only (get-pending-referral-bonus (referrer principal))
  (default-to u0 (map-get? referral-bonuses-pending referrer))
)