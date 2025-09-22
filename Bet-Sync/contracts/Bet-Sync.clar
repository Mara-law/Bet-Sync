;; Bet Sync - Social Betting with Friend Leagues
;; A decentralized betting platform with reputation system on Stacks

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-bet (err u105))
(define-constant err-bet-closed (err u106))
(define-constant err-bet-not-resolved (err u107))

;; Data Variables
(define-data-var next-bet-id uint u1)
(define-data-var next-league-id uint u1)
(define-data-var platform-fee-rate uint u25) ;; 2.5% in basis points (25/1000)

;; Data Maps

;; User profiles and reputation
(define-map users 
  principal 
  {
    username: (string-ascii 50),
    total-bets: uint,
    won-bets: uint,
    reputation-score: uint,
    total-wagered: uint,
    total-won: uint,
    join-date: uint
  }
)

;; Friend leagues
(define-map leagues
  uint
  {
    name: (string-ascii 100),
    description: (string-ascii 500),
    creator: principal,
    created-at: uint,
    member-count: uint,
    is-active: bool
  }
)

;; League memberships
(define-map league-members
  {league-id: uint, member: principal}
  {joined-at: uint, is-admin: bool}
)

;; Betting markets/events
(define-map bets
  uint
  {
    title: (string-ascii 200),
    description: (string-ascii 1000),
    creator: principal,
    league-id: uint,
    outcome-a: (string-ascii 100),
    outcome-b: (string-ascii 100),
    total-pool: uint,
    outcome-a-pool: uint,
    outcome-b-pool: uint,
    resolution-deadline: uint,
    betting-deadline: uint,
    resolved: bool,
    winning-outcome: (optional bool), ;; true for A, false for B
    created-at: uint
  }
)

;; User positions on bets
(define-map user-positions
  {bet-id: uint, user: principal}
  {
    outcome: bool, ;; true for A, false for B
    amount: uint,
    claimed: bool
  }
)

;; Public Functions

;; User Registration
(define-public (register-user (username (string-ascii 50)))
  (let ((user tx-sender))
    (asserts! (is-none (map-get? users user)) err-already-exists)
    (map-set users user {
      username: username,
      total-bets: u0,
      won-bets: u0,
      reputation-score: u1000, ;; Starting reputation
      total-wagered: u0,
      total-won: u0,
      join-date: stacks-block-height
    })
    (ok true)
  )
)

;; Create Friend League
(define-public (create-league (name (string-ascii 100)) (description (string-ascii 500)))
  (let ((league-id (var-get next-league-id))
        (creator tx-sender))
    (asserts! (is-some (map-get? users creator)) err-not-found)
    
    ;; Create league
    (map-set leagues league-id {
      name: name,
      description: description,
      creator: creator,
      created-at: stacks-block-height,
      member-count: u1,
      is-active: true
    })
    
    ;; Add creator as admin member
    (map-set league-members {league-id: league-id, member: creator} {
      joined-at: stacks-block-height,
      is-admin: true
    })
    
    (var-set next-league-id (+ league-id u1))
    (ok league-id)
  )
)

;; Join League
(define-public (join-league (league-id uint))
  (let ((user tx-sender)
        (league (unwrap! (map-get? leagues league-id) err-not-found)))
    
    (asserts! (is-some (map-get? users user)) err-not-found)
    (asserts! (get is-active league) err-not-found)
    (asserts! (is-none (map-get? league-members {league-id: league-id, member: user})) err-already-exists)
    
    ;; Add member
    (map-set league-members {league-id: league-id, member: user} {
      joined-at: stacks-block-height,
      is-admin: false
    })
    
    ;; Update member count
    (map-set leagues league-id (merge league {
      member-count: (+ (get member-count league) u1)
    }))
    
    (ok true)
  )
)

;; Create Bet
(define-public (create-bet 
  (title (string-ascii 200))
  (description (string-ascii 1000))
  (league-id uint)
  (outcome-a (string-ascii 100))
  (outcome-b (string-ascii 100))
  (betting-deadline uint)
  (resolution-deadline uint))
  
  (let ((bet-id (var-get next-bet-id))
        (creator tx-sender))
    
    (asserts! (is-some (map-get? users creator)) err-not-found)
    (asserts! (is-some (map-get? leagues league-id)) err-not-found)
    (asserts! (is-some (map-get? league-members {league-id: league-id, member: creator})) err-unauthorized)
    (asserts! (> betting-deadline stacks-block-height) err-invalid-bet)
    (asserts! (> resolution-deadline betting-deadline) err-invalid-bet)
    
    (map-set bets bet-id {
      title: title,
      description: description,
      creator: creator,
      league-id: league-id,
      outcome-a: outcome-a,
      outcome-b: outcome-b,
      total-pool: u0,
      outcome-a-pool: u0,
      outcome-b-pool: u0,
      resolution-deadline: resolution-deadline,
      betting-deadline: betting-deadline,
      resolved: false,
      winning-outcome: none,
      created-at: stacks-block-height
    })
    
    (var-set next-bet-id (+ bet-id u1))
    (ok bet-id)
  )
)

;; Place Bet
(define-public (place-bet (bet-id uint) (outcome bool) (amount uint))
  (let ((user tx-sender)
        (bet (unwrap! (map-get? bets bet-id) err-not-found))
        (existing-position (map-get? user-positions {bet-id: bet-id, user: user})))
    
    (asserts! (is-some (map-get? users user)) err-not-found)
    (asserts! (<= stacks-block-height (get betting-deadline bet)) err-bet-closed)
    (asserts! (not (get resolved bet)) err-bet-closed)
    (asserts! (> amount u0) err-invalid-bet)
    (asserts! (is-none existing-position) err-already-exists)
    (asserts! (is-some (map-get? league-members {league-id: (get league-id bet), member: user})) err-unauthorized)
    
    ;; Transfer STX from user to contract
    (try! (stx-transfer? amount user (as-contract tx-sender)))
    
    ;; Update bet pools
    (map-set bets bet-id (merge bet {
      total-pool: (+ (get total-pool bet) amount),
      outcome-a-pool: (if outcome 
        (+ (get outcome-a-pool bet) amount) 
        (get outcome-a-pool bet)),
      outcome-b-pool: (if (not outcome) 
        (+ (get outcome-b-pool bet) amount) 
        (get outcome-b-pool bet))
    }))
    
    ;; Record user position
    (map-set user-positions {bet-id: bet-id, user: user} {
      outcome: outcome,
      amount: amount,
      claimed: false
    })
    
    ;; Update user stats
    (let ((user-data (unwrap! (map-get? users user) err-not-found)))
      (map-set users user (merge user-data {
        total-bets: (+ (get total-bets user-data) u1),
        total-wagered: (+ (get total-wagered user-data) amount)
      }))
    )
    
    (ok true)
  )
)

;; Resolve Bet (only creator can resolve)
(define-public (resolve-bet (bet-id uint) (winning-outcome bool))
  (let ((bet (unwrap! (map-get? bets bet-id) err-not-found))
        (resolver tx-sender))
    
    (asserts! (is-eq resolver (get creator bet)) err-unauthorized)
    (asserts! (>= stacks-block-height (get resolution-deadline bet)) err-invalid-bet)
    (asserts! (not (get resolved bet)) err-already-exists)
    
    (map-set bets bet-id (merge bet {
      resolved: true,
      winning-outcome: (some winning-outcome)
    }))
    
    (ok true)
  )
)

;; Claim Winnings
(define-public (claim-winnings (bet-id uint))
  (let ((user tx-sender)
        (bet (unwrap! (map-get? bets bet-id) err-not-found))
        (position (unwrap! (map-get? user-positions {bet-id: bet-id, user: user}) err-not-found))
        (winning-outcome (unwrap! (get winning-outcome bet) err-bet-not-resolved)))
    
    (asserts! (get resolved bet) err-bet-not-resolved)
    (asserts! (not (get claimed position)) err-already-exists)
    (asserts! (is-eq (get outcome position) winning-outcome) err-unauthorized)
    
    (let ((user-bet-amount (get amount position))
          (total-pool (get total-pool bet))
          (winning-pool (if winning-outcome (get outcome-a-pool bet) (get outcome-b-pool bet)))
          (platform-fee (/ (* total-pool (var-get platform-fee-rate)) u1000))
          (payout-pool (- total-pool platform-fee))
          (user-payout (/ (* user-bet-amount payout-pool) winning-pool)))
      
      ;; Mark as claimed
      (map-set user-positions {bet-id: bet-id, user: user} (merge position {claimed: true}))
      
      ;; Transfer winnings
      (try! (as-contract (stx-transfer? user-payout tx-sender user)))
      
      ;; Update user reputation and stats
      (let ((user-data (unwrap! (map-get? users user) err-not-found))
            (reputation-boost (if (> user-payout user-bet-amount) u10 u5)))
        (map-set users user (merge user-data {
          won-bets: (+ (get won-bets user-data) u1),
          total-won: (+ (get total-won user-data) user-payout),
          reputation-score: (+ (get reputation-score user-data) reputation-boost)
        }))
      )
      
      (ok user-payout)
    )
  )
)

;; Read-only Functions

;; Get user profile
(define-read-only (get-user (user principal))
  (map-get? users user)
)

;; Get league info
(define-read-only (get-league (league-id uint))
  (map-get? leagues league-id)
)

;; Get bet info
(define-read-only (get-bet (bet-id uint))
  (map-get? bets bet-id)
)

;; Get user position on bet
(define-read-only (get-user-position (bet-id uint) (user principal))
  (map-get? user-positions {bet-id: bet-id, user: user})
)

;; Check if user is league member
(define-read-only (is-league-member (league-id uint) (user principal))
  (is-some (map-get? league-members {league-id: league-id, member: user}))
)

;; Calculate potential payout
(define-read-only (calculate-potential-payout (bet-id uint) (outcome bool) (amount uint))
  (match (map-get? bets bet-id)
    bet (let ((total-pool (+ (get total-pool bet) amount))
              (winning-pool (+ (if outcome (get outcome-a-pool bet) (get outcome-b-pool bet)) amount))
              (platform-fee (/ (* total-pool (var-get platform-fee-rate)) u1000))
              (payout-pool (- total-pool platform-fee)))
          (if (> winning-pool u0)
            (some (/ (* amount payout-pool) winning-pool))
            none))
    none)
)

;; Get user reputation rank (simplified)
(define-read-only (get-reputation-rank (user principal))
  (match (map-get? users user)
    user-data (let ((rep-score (get reputation-score user-data))
                    (total-bets (get total-bets user-data))
                    (win-rate (if (> total-bets u0) 
                                (/ (* (get won-bets user-data) u100) total-bets) 
                                u0)))
                (some {
                  reputation-score: rep-score,
                  win-rate: win-rate,
                  rank: (if (>= rep-score u2000) "Legend"
                         (if (>= rep-score u1500) "Expert" 
                         (if (>= rep-score u1200) "Advanced"
                         (if (>= rep-score u800) "Intermediate"
                         "Beginner"))))
                }))
    none)
)

;; Admin Functions

;; Update platform fee (owner only)
(define-public (set-platform-fee (new-fee-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee-rate u100) err-invalid-bet) ;; Max 10%
    (var-set platform-fee-rate new-fee-rate)
    (ok true)
  )
)

;; Withdraw platform fees (owner only)
(define-public (withdraw-fees (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (ok true)
  )
)