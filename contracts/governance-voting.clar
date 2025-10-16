;; Governance Voting Contract
;; DAO-Based eSports Governance - Community voting and DAO decisions

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_NOT_FOUND (err u201))
(define-constant ERR_INVALID_PROPOSAL (err u202))
(define-constant ERR_VOTING_ENDED (err u203))
(define-constant ERR_ALREADY_VOTED (err u204))
(define-constant ERR_INSUFFICIENT_TOKENS (err u205))
(define-constant ERR_PROPOSAL_NOT_PASSED (err u206))
(define-constant ERR_PROPOSAL_ALREADY_EXECUTED (err u207))
(define-constant ERR_INVALID_VOTE (err u208))
(define-constant ERR_VOTING_NOT_STARTED (err u209))
(define-constant ERR_STAKING_LOCKED (err u210))

;; Governance Parameters
(define-constant MIN_PROPOSAL_TOKENS u1000000)   ;; 1M tokens to create proposal
(define-constant MIN_VOTING_PERIOD u1440)        ;; Minimum 10 days voting
(define-constant MAX_VOTING_PERIOD u4320)        ;; Maximum 30 days voting
(define-constant QUORUM_THRESHOLD u10)           ;; 10% of total supply for quorum
(define-constant MAJORITY_THRESHOLD u51)         ;; 51% to pass proposal
(define-constant STAKE_LOCK_PERIOD u10080)       ;; 70 days lock period for staking

;; Token Economics
(define-constant TOTAL_SUPPLY u100000000)        ;; 100M ESPORT tokens
(define-constant GOVERNANCE_TREASURY u30000000)  ;; 30M tokens in treasury

;; Data Variables
(define-data-var proposal-counter uint u0)
(define-data-var total-staked uint u0)
(define-data-var governance-admin principal CONTRACT_OWNER)
(define-data-var treasury-balance uint GOVERNANCE_TREASURY)

;; Data Maps
;; Governance proposals
(define-map proposals
    uint
    {
        id: uint,
        proposer: principal,
        title: (string-utf8 100),
        description: (string-utf8 500),
        proposal-type: (string-ascii 30),
        target-value: uint,
        votes-for: uint,
        votes-against: uint,
        total-votes: uint,
        created-at: uint,
        voting-starts: uint,
        voting-ends: uint,
        executed: bool,
        passed: bool,
        quorum-reached: bool
    }
)

;; User votes on proposals
(define-map proposal-votes
    {proposal-id: uint, voter: principal}
    {
        vote-for: bool,
        voting-power: uint,
        voted-at: uint
    }
)

;; User token balances for governance
(define-map governance-tokens
    principal
    uint
)

;; User staking information
(define-map user-stakes
    principal
    {
        staked-amount: uint,
        staked-at: uint,
        unlock-height: uint,
        voting-power-multiplier: uint
    }
)

;; Validator/moderator registry
(define-map validators
    principal
    {
        approved: bool,
        stake-required: uint,
        reputation: uint,
        total-votes: uint,
        accurate-votes: uint
    }
)

;; DAO member information
(define-map dao-members
    principal
    {
        member: bool,
        joined-at: uint,
        participation-score: uint,
        proposals-created: uint,
        votes-cast: uint
    }
)

;; Community treasury proposals
(define-map treasury-proposals
    uint
    {
        proposal-id: uint,
        recipient: principal,
        amount: uint,
        purpose: (string-utf8 200),
        approved: bool
    }
)

;; Proposal execution queue
(define-map execution-queue
    uint
    {
        proposal-id: uint,
        execution-height: uint,
        executed: bool
    }
)

;; Private Functions

;; Calculate voting power based on tokens and staking
(define-private (calculate-voting-power (user principal))
    (let 
        (
            (base-tokens (default-to u0 (map-get? governance-tokens user)))
            (stake-info (map-get? user-stakes user))
        )
        (match stake-info
            stake-data 
                (+ base-tokens 
                   (* (get staked-amount stake-data) (get voting-power-multiplier stake-data))
                )
            base-tokens
        )
    )
)

;; Check if proposal has reached quorum
(define-private (has-quorum (total-votes uint))
    (>= total-votes (/ (* TOTAL_SUPPLY QUORUM_THRESHOLD) u100))
)

;; Check if proposal has passed (majority + quorum)
(define-private (has-proposal-passed (votes-for uint) (total-votes uint))
    (and 
        (has-quorum total-votes)
        (>= (/ (* votes-for u100) total-votes) MAJORITY_THRESHOLD)
    )
)

;; Update DAO member participation
(define-private (update-member-participation (member principal) (action (string-ascii 20)))
    (let 
        (
            (current-info (default-to 
                {member: true, joined-at: stacks-block-height, participation-score: u0, proposals-created: u0, votes-cast: u0}
                (map-get? dao-members member)
            ))
        )
        (if (is-eq action "vote")
            (map-set dao-members member 
                (merge current-info 
                    {
                        votes-cast: (+ (get votes-cast current-info) u1),
                        participation-score: (+ (get participation-score current-info) u1)
                    }
                )
            )
            (if (is-eq action "propose")
                (map-set dao-members member 
                    (merge current-info 
                        {
                            proposals-created: (+ (get proposals-created current-info) u1),
                            participation-score: (+ (get participation-score current-info) u5)
                        }
                    )
                )
                true
            )
        )
    )
)

;; Public Functions

;; Create a governance proposal
(define-public (create-proposal 
    (title (string-utf8 100)) 
    (description (string-utf8 500)) 
    (proposal-type (string-ascii 30))
    (target-value uint)
    (voting-period-hours uint)
)
    (let 
        (
            (proposal-id (+ (var-get proposal-counter) u1))
            (user-tokens (default-to u0 (map-get? governance-tokens tx-sender)))
            (voting-period-blocks (* voting-period-hours u6)) ;; Approx 6 blocks per hour
            (voting-starts (+ stacks-block-height u144)) ;; Start voting 1 day after proposal
            (voting-ends (+ voting-starts voting-period-blocks))
        )
        ;; Validation
        (asserts! (>= user-tokens MIN_PROPOSAL_TOKENS) ERR_INSUFFICIENT_TOKENS)
        (asserts! (> (len title) u0) ERR_INVALID_PROPOSAL)
        (asserts! (> (len description) u0) ERR_INVALID_PROPOSAL)
        (asserts! (and (>= voting-period-blocks MIN_VOTING_PERIOD) (<= voting-period-blocks MAX_VOTING_PERIOD)) ERR_INVALID_PROPOSAL)
        
        ;; Store proposal
        (map-set proposals proposal-id 
            {
                id: proposal-id,
                proposer: tx-sender,
                title: title,
                description: description,
                proposal-type: proposal-type,
                target-value: target-value,
                votes-for: u0,
                votes-against: u0,
                total-votes: u0,
                created-at: stacks-block-height,
                voting-starts: voting-starts,
                voting-ends: voting-ends,
                executed: false,
                passed: false,
                quorum-reached: false
            }
        )
        
        ;; Update counters and member participation
        (var-set proposal-counter proposal-id)
        (update-member-participation tx-sender "propose")
        
        (ok proposal-id)
    )
)

;; Vote on a proposal
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
    (let 
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR_NOT_FOUND))
            (voting-power (calculate-voting-power tx-sender))
            (current-height stacks-block-height)
        )
        ;; Validation
        (asserts! (> voting-power u0) ERR_INSUFFICIENT_TOKENS)
        (asserts! (>= current-height (get voting-starts proposal)) ERR_VOTING_NOT_STARTED)
        (asserts! (< current-height (get voting-ends proposal)) ERR_VOTING_ENDED)
        (asserts! (is-none (map-get? proposal-votes {proposal-id: proposal-id, voter: tx-sender})) ERR_ALREADY_VOTED)
        
        ;; Store vote
        (map-set proposal-votes 
            {proposal-id: proposal-id, voter: tx-sender}
            {
                vote-for: vote-for,
                voting-power: voting-power,
                voted-at: current-height
            }
        )
        
        ;; Update proposal vote counts
        (let 
            (
                (new-votes-for (if vote-for (+ (get votes-for proposal) voting-power) (get votes-for proposal)))
                (new-votes-against (if vote-for (get votes-against proposal) (+ (get votes-against proposal) voting-power)))
                (new-total-votes (+ (get total-votes proposal) voting-power))
                (quorum-reached (has-quorum new-total-votes))
            )
            (map-set proposals proposal-id 
                (merge proposal 
                    {
                        votes-for: new-votes-for,
                        votes-against: new-votes-against,
                        total-votes: new-total-votes,
                        quorum-reached: quorum-reached,
                        passed: (has-proposal-passed new-votes-for new-total-votes)
                    }
                )
            )
        )
        
        ;; Update member participation
        (update-member-participation tx-sender "vote")
        
        (ok true)
    )
)

;; Execute a passed proposal
(define-public (execute-proposal (proposal-id uint))
    (let 
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR_NOT_FOUND))
        )
        ;; Validation
        (asserts! (>= stacks-block-height (get voting-ends proposal)) ERR_VOTING_NOT_STARTED)
        (asserts! (get passed proposal) ERR_PROPOSAL_NOT_PASSED)
        (asserts! (not (get executed proposal)) ERR_PROPOSAL_ALREADY_EXECUTED)
        
        ;; Execute based on proposal type
        (if (is-eq (get proposal-type proposal) "treasury-allocation")
            (begin
                ;; Handle treasury allocation
                (var-set treasury-balance 
                    (- (var-get treasury-balance) (get target-value proposal))
                )
                true
            )
            true ;; Other proposal types can be implemented here
        )
        
        ;; Mark as executed
        (map-set proposals proposal-id 
            (merge proposal {executed: true})
        )
        
        (ok true)
    )
)

;; Stake tokens for enhanced voting power
(define-public (stake-tokens (amount uint))
    (let 
        (
            (user-tokens (default-to u0 (map-get? governance-tokens tx-sender)))
            (unlock-height (+ stacks-block-height STAKE_LOCK_PERIOD))
        )
        ;; Validation
        (asserts! (>= user-tokens amount) ERR_INSUFFICIENT_TOKENS)
        (asserts! (> amount u0) ERR_INVALID_PROPOSAL)
        
        ;; Update user stake
        (map-set user-stakes tx-sender 
            {
                staked-amount: amount,
                staked-at: stacks-block-height,
                unlock-height: unlock-height,
                voting-power-multiplier: u2 ;; 2x voting power for staked tokens
            }
        )
        
        ;; Deduct tokens from available balance
        (map-set governance-tokens tx-sender (- user-tokens amount))
        
        ;; Update global staking stats
        (var-set total-staked (+ (var-get total-staked) amount))
        
        (ok amount)
    )
)

;; Unstake tokens (after lock period)
(define-public (unstake-tokens)
    (let 
        (
            (stake-info (unwrap! (map-get? user-stakes tx-sender) ERR_NOT_FOUND))
            (current-tokens (default-to u0 (map-get? governance-tokens tx-sender)))
        )
        ;; Validation
        (asserts! (>= stacks-block-height (get unlock-height stake-info)) ERR_STAKING_LOCKED)
        
        ;; Return staked tokens to available balance
        (map-set governance-tokens tx-sender 
            (+ current-tokens (get staked-amount stake-info))
        )
        
        ;; Update global staking stats
        (var-set total-staked (- (var-get total-staked) (get staked-amount stake-info)))
        
        ;; Remove stake info
        (map-delete user-stakes tx-sender)
        
        (ok (get staked-amount stake-info))
    )
)

;; Distribute governance tokens (admin function)
(define-public (distribute-tokens (recipient principal) (amount uint))
    (let 
        (
            (current-balance (default-to u0 (map-get? governance-tokens recipient)))
        )
        ;; Only admin can distribute
        (asserts! (is-eq tx-sender (var-get governance-admin)) ERR_UNAUTHORIZED)
        
        ;; Add tokens to recipient
        (map-set governance-tokens recipient (+ current-balance amount))
        
        ;; Initialize as DAO member if not already
        (if (is-none (map-get? dao-members recipient))
            (map-set dao-members recipient 
                {
                    member: true,
                    joined-at: stacks-block-height,
                    participation-score: u0,
                    proposals-created: u0,
                    votes-cast: u0
                }
            )
            true
        )
        
        (ok amount)
    )
)

;; Register as validator
(define-public (register-validator (stake-amount uint))
    (let 
        (
            (user-tokens (default-to u0 (map-get? governance-tokens tx-sender)))
        )
        ;; Validation
        (asserts! (>= user-tokens stake-amount) ERR_INSUFFICIENT_TOKENS)
        (asserts! (>= stake-amount u5000000) ERR_INSUFFICIENT_TOKENS) ;; Minimum 5M tokens
        
        ;; Register as validator
        (map-set validators tx-sender 
            {
                approved: false, ;; Needs governance approval
                stake-required: stake-amount,
                reputation: u100,
                total-votes: u0,
                accurate-votes: u0
            }
        )
        
        (ok true)
    )
)

;; Read-only Functions

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Get user's vote on proposal
(define-read-only (get-user-vote (proposal-id uint) (voter principal))
    (map-get? proposal-votes {proposal-id: proposal-id, voter: voter})
)

;; Get user's governance token balance
(define-read-only (get-token-balance (user principal))
    (default-to u0 (map-get? governance-tokens user))
)

;; Get user's voting power
(define-read-only (get-voting-power (user principal))
    (calculate-voting-power user)
)

;; Get user's stake information
(define-read-only (get-user-stake (user principal))
    (map-get? user-stakes user)
)

;; Check if proposal passed
(define-read-only (is-proposal-passed (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal (get passed proposal)
        false
    )
)

;; Get DAO member information
(define-read-only (get-dao-member (member principal))
    (default-to 
        {member: false, joined-at: u0, participation-score: u0, proposals-created: u0, votes-cast: u0}
        (map-get? dao-members member)
    )
)

;; Get validator information
(define-read-only (get-validator (validator principal))
    (map-get? validators validator)
)

;; Get governance statistics
(define-read-only (get-governance-stats)
    {
        total-proposals: (var-get proposal-counter),
        total-staked: (var-get total-staked),
        treasury-balance: (var-get treasury-balance),
        total-supply: TOTAL_SUPPLY
    }
)

;; Get current voting status of proposal
(define-read-only (get-voting-status (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal 
            {
                voting-active: (and 
                    (>= stacks-block-height (get voting-starts proposal))
                    (< stacks-block-height (get voting-ends proposal))
                ),
                quorum-reached: (get quorum-reached proposal),
                passed: (get passed proposal),
                executed: (get executed proposal)
            }
        {voting-active: false, quorum-reached: false, passed: false, executed: false}
    )
)

;; Get proposal count
(define-read-only (get-proposal-count)
    (var-get proposal-counter)
)

;; title: governance-voting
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

