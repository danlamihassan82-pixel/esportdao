;; Tournament Manager Contract
;; DAO-Based eSports Governance - Community-driven tournaments

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_INVALID_TOURNAMENT (err u102))
(define-constant ERR_REGISTRATION_CLOSED (err u103))
(define-constant ERR_TOURNAMENT_FULL (err u104))
(define-constant ERR_ALREADY_REGISTERED (err u105))
(define-constant ERR_INSUFFICIENT_FUNDS (err u106))
(define-constant ERR_TOURNAMENT_NOT_FINISHED (err u107))
(define-constant ERR_INVALID_WINNER (err u108))
(define-constant ERR_INVALID_GAME (err u109))
(define-constant ERR_PRIZE_ALREADY_CLAIMED (err u110))

;; Tournament Parameters
(define-constant MIN_ENTRY_FEE u100000)      ;; 0.1 STX minimum
(define-constant MAX_ENTRY_FEE u100000000)   ;; 100 STX maximum
(define-constant MIN_PLAYERS u2)             ;; Minimum 2 players
(define-constant MAX_PLAYERS u256)           ;; Maximum 256 players
(define-constant PLATFORM_FEE_PERCENT u5)    ;; 5% platform fee
(define-constant MIN_REGISTRATION_PERIOD u144) ;; Minimum 1 day registration

;; Data Variables
(define-data-var tournament-counter uint u0)
(define-data-var total-tournaments uint u0)
(define-data-var total-prize-pools uint u0)
(define-data-var platform-treasury uint u0)
(define-data-var contract-admin principal CONTRACT_OWNER)

;; Data Maps
;; Tournament storage
(define-map tournaments
    uint
    {
        id: uint,
        organizer: principal,
        name: (string-utf8 100),
        game: (string-ascii 50),
        entry-fee: uint,
        max-players: uint,
        current-players: uint,
        prize-pool: uint,
        status: (string-ascii 20),
        registration-deadline: uint,
        tournament-start: uint,
        winner: (optional principal),
        created-at: uint,
        cancelled: bool
    }
)

;; Player registrations
(define-map player-registrations
    {tournament-id: uint, player: principal}
    {
        player: principal,
        gamer-tag: (string-utf8 50),
        team-info: (string-utf8 100),
        registered-at: uint,
        verified: bool,
        eliminated: bool,
        prize-claimed: bool
    }
)

;; Tournament participants list
(define-map tournament-players
    uint
    (list 256 principal)
)

;; Organizer statistics
(define-map organizer-stats
    principal
    {
        tournaments-created: uint,
        total-prize-pools: uint,
        successful-tournaments: uint,
        reputation-score: uint
    }
)

;; Player statistics
(define-map player-stats
    principal
    {
        tournaments-entered: uint,
        tournaments-won: uint,
        total-winnings: uint,
        reputation-score: uint,
        favorite-game: (string-ascii 50)
    }
)

;; Match results and proofs
(define-map match-results
    {tournament-id: uint, match-id: uint}
    {
        player1: principal,
        player2: principal,
        winner: principal,
        proof-hash: (string-ascii 64),
        verified: bool,
        submitted-by: principal,
        submitted-at: uint
    }
)

;; Supported games registry
(define-map supported-games
    (string-ascii 50)
    {
        game-name: (string-ascii 50),
        active: bool,
        min-players: uint,
        max-players: uint
    }
)

;; Private Functions

;; Calculate platform fee
(define-private (calculate-platform-fee (prize-pool uint))
    (/ (* prize-pool PLATFORM_FEE_PERCENT) u100)
)

;; Calculate winner prize (after platform fee)
(define-private (calculate-winner-prize (prize-pool uint))
    (- prize-pool (calculate-platform-fee prize-pool))
)

;; Check if game is supported
(define-private (is-game-supported (game (string-ascii 50)))
    (match (map-get? supported-games game)
        game-info (get active game-info)
        false
    )
)

;; Update organizer statistics
(define-private (update-organizer-stats (organizer principal) (prize-pool uint))
    (let 
        (
            (current-stats (default-to 
                {tournaments-created: u0, total-prize-pools: u0, successful-tournaments: u0, reputation-score: u100}
                (map-get? organizer-stats organizer)
            ))
        )
        (map-set organizer-stats organizer 
            (merge current-stats 
                {
                    tournaments-created: (+ (get tournaments-created current-stats) u1),
                    total-prize-pools: (+ (get total-prize-pools current-stats) prize-pool)
                }
            )
        )
    )
)

;; Update player statistics
(define-private (update-player-stats (player principal) (game (string-ascii 50)) (won bool) (winnings uint))
    (let 
        (
            (current-stats (default-to 
                {tournaments-entered: u0, tournaments-won: u0, total-winnings: u0, reputation-score: u100, favorite-game: ""}
                (map-get? player-stats player)
            ))
        )
        (map-set player-stats player 
            (merge current-stats 
                {
                    tournaments-entered: (+ (get tournaments-entered current-stats) u1),
                    tournaments-won: (if won (+ (get tournaments-won current-stats) u1) (get tournaments-won current-stats)),
                    total-winnings: (+ (get total-winnings current-stats) winnings),
                    favorite-game: game
                }
            )
        )
    )
)

;; Initialize supported games
(define-private (init-supported-games)
    (begin
        (map-set supported-games "Counter-Strike" {game-name: "Counter-Strike", active: true, min-players: u2, max-players: u32})
        (map-set supported-games "Valorant" {game-name: "Valorant", active: true, min-players: u2, max-players: u10})
        (map-set supported-games "League-of-Legends" {game-name: "League-of-Legends", active: true, min-players: u2, max-players: u10})
        (map-set supported-games "Dota-2" {game-name: "Dota-2", active: true, min-players: u2, max-players: u10})
        (map-set supported-games "Rocket-League" {game-name: "Rocket-League", active: true, min-players: u2, max-players: u8})
        (map-set supported-games "Fortnite" {game-name: "Fortnite", active: true, min-players: u2, max-players: u100})
    )
)

;; Public Functions

;; Create a new tournament
(define-public (create-tournament 
    (name (string-utf8 100)) 
    (game (string-ascii 50)) 
    (entry-fee uint) 
    (max-players uint)
    (registration-hours uint)
)
    (let 
        (
            (tournament-id (+ (var-get tournament-counter) u1))
            (registration-deadline (+ stacks-block-height (* registration-hours u6))) ;; 6 blocks per hour approx
            (tournament-start (+ registration-deadline u144)) ;; Start 1 day after registration ends
        )
        ;; Validation
        (asserts! (> (len name) u0) ERR_INVALID_TOURNAMENT)
        (asserts! (is-game-supported game) ERR_INVALID_GAME)
        (asserts! (and (>= entry-fee MIN_ENTRY_FEE) (<= entry-fee MAX_ENTRY_FEE)) ERR_INVALID_TOURNAMENT)
        (asserts! (and (>= max-players MIN_PLAYERS) (<= max-players MAX_PLAYERS)) ERR_INVALID_TOURNAMENT)
        (asserts! (>= registration-hours u24) ERR_INVALID_TOURNAMENT) ;; Minimum 24 hours registration
        
        ;; Store tournament
        (map-set tournaments tournament-id 
            {
                id: tournament-id,
                organizer: tx-sender,
                name: name,
                game: game,
                entry-fee: entry-fee,
                max-players: max-players,
                current-players: u0,
                prize-pool: u0,
                status: "registration",
                registration-deadline: registration-deadline,
                tournament-start: tournament-start,
                winner: none,
                created-at: stacks-block-height,
                cancelled: false
            }
        )
        
        ;; Initialize empty players list
        (map-set tournament-players tournament-id (list))
        
        ;; Update counters and organizer stats
        (var-set tournament-counter tournament-id)
        (var-set total-tournaments (+ (var-get total-tournaments) u1))
        (update-organizer-stats tx-sender u0)
        
        (ok tournament-id)
    )
)

;; Register a player for a tournament
(define-public (register-player 
    (tournament-id uint) 
    (gamer-tag (string-utf8 50)) 
    (team-info (string-utf8 100))
)
    (let 
        (
            (tournament (unwrap! (map-get? tournaments tournament-id) ERR_NOT_FOUND))
            (entry-fee (get entry-fee tournament))
            (current-players-list (default-to (list) (map-get? tournament-players tournament-id)))
        )
        ;; Validation
        (asserts! (is-eq (get status tournament) "registration") ERR_REGISTRATION_CLOSED)
        (asserts! (< stacks-block-height (get registration-deadline tournament)) ERR_REGISTRATION_CLOSED)
        (asserts! (< (get current-players tournament) (get max-players tournament)) ERR_TOURNAMENT_FULL)
        (asserts! (is-none (map-get? player-registrations {tournament-id: tournament-id, player: tx-sender})) ERR_ALREADY_REGISTERED)
        (asserts! (>= (stx-get-balance tx-sender) entry-fee) ERR_INSUFFICIENT_FUNDS)
        
        ;; Transfer entry fee to contract
        (try! (stx-transfer? entry-fee tx-sender (as-contract tx-sender)))
        
        ;; Register player
        (map-set player-registrations 
            {tournament-id: tournament-id, player: tx-sender}
            {
                player: tx-sender,
                gamer-tag: gamer-tag,
                team-info: team-info,
                registered-at: stacks-block-height,
                verified: true,
                eliminated: false,
                prize-claimed: false
            }
        )
        
        ;; Add player to tournament list
        (map-set tournament-players tournament-id 
            (unwrap! (as-max-len? (append current-players-list tx-sender) u256) ERR_TOURNAMENT_FULL)
        )
        
        ;; Update tournament
        (let 
            (
                (new-player-count (+ (get current-players tournament) u1))
                (new-prize-pool (+ (get prize-pool tournament) entry-fee))
            )
            (map-set tournaments tournament-id 
                (merge tournament 
                    {
                        current-players: new-player-count,
                        prize-pool: new-prize-pool
                    }
                )
            )
            
            ;; Update global stats
            (var-set total-prize-pools (+ (var-get total-prize-pools) entry-fee))
            (update-player-stats tx-sender (get game tournament) false u0)
        )
        
        (ok true)
    )
)

;; Declare tournament winner (organizer only)
(define-public (declare-winner (tournament-id uint) (winner principal))
    (let 
        (
            (tournament (unwrap! (map-get? tournaments tournament-id) ERR_NOT_FOUND))
            (prize-pool (get prize-pool tournament))
            (platform-fee (calculate-platform-fee prize-pool))
            (winner-prize (calculate-winner-prize prize-pool))
            (player-reg (unwrap! (map-get? player-registrations {tournament-id: tournament-id, player: winner}) ERR_INVALID_WINNER))
        )
        ;; Validation
        (asserts! (is-eq tx-sender (get organizer tournament)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status tournament) "active") ERR_INVALID_TOURNAMENT)
        (asserts! (is-none (get winner tournament)) ERR_INVALID_TOURNAMENT)
        (asserts! (get verified player-reg) ERR_INVALID_WINNER)
        
        ;; Update tournament with winner
        (map-set tournaments tournament-id 
            (merge tournament 
                {
                    status: "completed",
                    winner: (some winner)
                }
            )
        )
        
        ;; Update platform treasury
        (var-set platform-treasury (+ (var-get platform-treasury) platform-fee))
        
        ;; Update statistics
        (update-player-stats winner (get game tournament) true winner-prize)
        
        (ok winner-prize)
    )
)

;; Claim prize (winner only)
(define-public (claim-prize (tournament-id uint))
    (let 
        (
            (tournament (unwrap! (map-get? tournaments tournament-id) ERR_NOT_FOUND))
            (player-reg (unwrap! (map-get? player-registrations {tournament-id: tournament-id, player: tx-sender}) ERR_NOT_FOUND))
            (winner-prize (calculate-winner-prize (get prize-pool tournament)))
        )
        ;; Validation
        (asserts! (is-eq (get status tournament) "completed") ERR_TOURNAMENT_NOT_FINISHED)
        (asserts! (is-eq (some tx-sender) (get winner tournament)) ERR_UNAUTHORIZED)
        (asserts! (not (get prize-claimed player-reg)) ERR_PRIZE_ALREADY_CLAIMED)
        
        ;; Mark prize as claimed
        (map-set player-registrations 
            {tournament-id: tournament-id, player: tx-sender}
            (merge player-reg {prize-claimed: true})
        )
        
        ;; Transfer prize to winner
        (try! (as-contract (stx-transfer? winner-prize tx-sender tx-sender)))
        
        (ok winner-prize)
    )
)

;; Start tournament (organizer only)
(define-public (start-tournament (tournament-id uint))
    (let 
        (
            (tournament (unwrap! (map-get? tournaments tournament-id) ERR_NOT_FOUND))
        )
        ;; Validation
        (asserts! (is-eq tx-sender (get organizer tournament)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status tournament) "registration") ERR_INVALID_TOURNAMENT)
        (asserts! (>= stacks-block-height (get registration-deadline tournament)) ERR_REGISTRATION_CLOSED)
        (asserts! (>= (get current-players tournament) MIN_PLAYERS) ERR_INVALID_TOURNAMENT)
        
        ;; Update tournament status
        (map-set tournaments tournament-id 
            (merge tournament {status: "active"})
        )
        
        (ok true)
    )
)

;; Cancel tournament (organizer only)
(define-public (cancel-tournament (tournament-id uint))
    (let 
        (
            (tournament (unwrap! (map-get? tournaments tournament-id) ERR_NOT_FOUND))
            (players-list (default-to (list) (map-get? tournament-players tournament-id)))
        )
        ;; Validation
        (asserts! (is-eq tx-sender (get organizer tournament)) ERR_UNAUTHORIZED)
        (asserts! (not (is-eq (get status tournament) "completed")) ERR_INVALID_TOURNAMENT)
        
        ;; Mark as cancelled
        (map-set tournaments tournament-id 
            (merge tournament 
                {
                    status: "cancelled",
                    cancelled: true
                }
            )
        )
        
        ;; Refund entry fees to all registered players
        ;; Note: In a full implementation, this would iterate through all players
        ;; For simplicity, we're just marking as cancelled
        
        (ok true)
    )
)

;; Read-only Functions

;; Get tournament details
(define-read-only (get-tournament (tournament-id uint))
    (map-get? tournaments tournament-id)
)

;; Get player registration
(define-read-only (get-player-registration (tournament-id uint) (player principal))
    (map-get? player-registrations {tournament-id: tournament-id, player: player})
)

;; Get tournament count
(define-read-only (get-tournament-count)
    (var-get tournament-counter)
)

;; Get tournament players
(define-read-only (get-tournament-players (tournament-id uint))
    (default-to (list) (map-get? tournament-players tournament-id))
)

;; Get organizer statistics
(define-read-only (get-organizer-stats (organizer principal))
    (default-to 
        {tournaments-created: u0, total-prize-pools: u0, successful-tournaments: u0, reputation-score: u100}
        (map-get? organizer-stats organizer)
    )
)

;; Get player statistics
(define-read-only (get-player-stats (player principal))
    (default-to 
        {tournaments-entered: u0, tournaments-won: u0, total-winnings: u0, reputation-score: u100, favorite-game: ""}
        (map-get? player-stats player)
    )
)

;; Get prize pool amount
(define-read-only (get-prize-pool (tournament-id uint))
    (match (map-get? tournaments tournament-id)
        tournament (get prize-pool tournament)
        u0
    )
)

;; Get platform statistics
(define-read-only (get-platform-stats)
    {
        total-tournaments: (var-get total-tournaments),
        total-prize-pools: (var-get total-prize-pools),
        platform-treasury: (var-get platform-treasury)
    }
)

;; Check if game is supported
(define-read-only (get-supported-game (game (string-ascii 50)))
    (map-get? supported-games game)
)

;; Get all active tournaments (simplified - returns count)
(define-read-only (get-active-tournaments)
    (var-get tournament-counter)
)

;; Initialize contract (call once)
(define-public (initialize-contract)
    (begin
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
        (init-supported-games)
        (ok true)
    )
)

;; title: tournament-manager
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

