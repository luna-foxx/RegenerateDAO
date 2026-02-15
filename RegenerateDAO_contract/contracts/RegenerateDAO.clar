;; title: RegenerateDAO
;; version: 1.0.0
;; summary: Regenerative governance protocol for ecological programs
;; description: This contract enables community voting on ecological programs and earth-friendly
;;              policies with tokenized incentives and impact verification oracles.

;; traits
;;

;; token definitions
;; Define the REGEN governance token
(define-fungible-token regen-token)

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-voted (err u102))
(define-constant err-proposal-closed (err u103))
(define-constant err-insufficient-balance (err u104))
(define-constant err-invalid-verifier (err u105))
(define-constant err-already-verified (err u106))
(define-constant err-unauthorized (err u107))
(define-constant err-proposal-active (err u108))
(define-constant err-invalid-amount (err u109))

;; Proposal status constants
(define-constant status-active u1)
(define-constant status-passed u2)
(define-constant status-rejected u3)
(define-constant status-executed u4)

;; Token constants
(define-constant token-decimals u6)
(define-constant initial-mint-amount u1000000000000) ;; 1 million tokens with 6 decimals

;; data vars
;;
(define-data-var proposal-count uint u0)
(define-data-var total-supply uint u0)
(define-data-var voting-period uint u1440) ;; ~10 days in blocks (assuming 10min blocks)

;; data maps
;;

;; Proposal structure
(define-map proposals
    { proposal-id: uint }
    {
        proposer: principal,
        title: (string-ascii 256),
        description: (string-utf8 1024),
        category: (string-ascii 64),
        votes-for: uint,
        votes-against: uint,
        start-block: uint,
        end-block: uint,
        status: uint,
        impact-verified: bool,
        reward-pool: uint
    }
)

;; Track user votes on proposals
(define-map votes
    { proposal-id: uint, voter: principal }
    { vote-amount: uint, vote-for: bool }
)

;; Track verified impact oracles/verifiers
(define-map verified-oracles
    { oracle: principal }
    { active: bool, verification-count: uint }
)

;; Track impact verifications for proposals
(define-map impact-verifications
    { proposal-id: uint, verifier: principal }
    { verified: bool, verification-timestamp: uint, impact-score: uint }
)

;; Track user token balances (for additional tracking beyond fungible token)
(define-map user-stats
    { user: principal }
    { proposals-created: uint, votes-cast: uint, rewards-earned: uint }
)

;; public functions
;;

;; Initialize the contract and mint initial tokens to contract owner
(define-public (initialize)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (try! (ft-mint? regen-token initial-mint-amount contract-owner))
        (var-set total-supply initial-mint-amount)
        (ok true)
    )
)

;; Transfer REGEN tokens
(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
    (begin
        (asserts! (is-eq tx-sender sender) err-unauthorized)
        (asserts! (> amount u0) err-invalid-amount)
        (try! (ft-transfer? regen-token amount sender recipient))
        (match memo to-print (print to-print) 0x)
        (ok true)
    )
)

;; Create a new ecological program proposal
(define-public (create-proposal
    (title (string-ascii 256))
    (description (string-utf8 1024))
    (category (string-ascii 64))
    (reward-pool uint))
    (let
        (
            (proposal-id (+ (var-get proposal-count) u1))
            (start-block stacks-block-height)
            (end-block (+ stacks-block-height (var-get voting-period)))
        )
        ;; Ensure proposer has minimum token balance (anti-spam)
        (asserts! (>= (ft-get-balance regen-token tx-sender) u1000000) err-insufficient-balance)

        ;; Create the proposal
        (map-set proposals
            { proposal-id: proposal-id }
            {
                proposer: tx-sender,
                title: title,
                description: description,
                category: category,
                votes-for: u0,
                votes-against: u0,
                start-block: start-block,
                end-block: end-block,
                status: status-active,
                impact-verified: false,
                reward-pool: reward-pool
            }
        )

        ;; Update proposal count
        (var-set proposal-count proposal-id)

        ;; Update user stats
        (update-user-stat tx-sender "proposals-created")

        ;; Print event
        (print {
            event: "proposal-created",
            proposal-id: proposal-id,
            proposer: tx-sender,
            title: title
        })

        (ok proposal-id)
    )
)

;; Vote on a proposal
(define-public (vote (proposal-id uint) (vote-for bool) (vote-amount uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
            (voter-balance (ft-get-balance regen-token tx-sender))
        )
        ;; Validate voting conditions
        (asserts! (is-eq (get status proposal) status-active) err-proposal-closed)
        (asserts! (<= stacks-block-height (get end-block proposal)) err-proposal-closed)
        (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: tx-sender })) err-already-voted)
        (asserts! (<= vote-amount voter-balance) err-insufficient-balance)
        (asserts! (> vote-amount u0) err-invalid-amount)

        ;; Record the vote
        (map-set votes
            { proposal-id: proposal-id, voter: tx-sender }
            { vote-amount: vote-amount, vote-for: vote-for }
        )

        ;; Update proposal vote counts
        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal {
                votes-for: (if vote-for
                    (+ (get votes-for proposal) vote-amount)
                    (get votes-for proposal)),
                votes-against: (if (not vote-for)
                    (+ (get votes-against proposal) vote-amount)
                    (get votes-against proposal))
            })
        )

        ;; Update user stats
        (update-user-stat tx-sender "votes-cast")

        ;; Print event
        (print {
            event: "vote-cast",
            proposal-id: proposal-id,
            voter: tx-sender,
            vote-for: vote-for,
            vote-amount: vote-amount
        })

        (ok true)
    )
)

;; Finalize a proposal after voting period ends
(define-public (finalize-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
        )
        ;; Ensure voting period has ended
        (asserts! (> stacks-block-height (get end-block proposal)) err-proposal-active)
        (asserts! (is-eq (get status proposal) status-active) err-proposal-closed)

        ;; Determine if proposal passed
        (let
            (
                (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
                (passed (> (get votes-for proposal) (get votes-against proposal)))
                (new-status (if passed status-passed status-rejected))
            )

            ;; Update proposal status
            (map-set proposals
                { proposal-id: proposal-id }
                (merge proposal { status: new-status })
            )

            ;; Print event
            (print {
                event: "proposal-finalized",
                proposal-id: proposal-id,
                status: new-status,
                votes-for: (get votes-for proposal),
                votes-against: (get votes-against proposal)
            })

            (ok passed)
        )
    )
)

;; Add a verified impact oracle
(define-public (add-oracle (oracle principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set verified-oracles
            { oracle: oracle }
            { active: true, verification-count: u0 }
        )
        (print { event: "oracle-added", oracle: oracle })
        (ok true)
    )
)

;; Remove an oracle
(define-public (remove-oracle (oracle principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set verified-oracles
            { oracle: oracle }
            { active: false, verification-count: u0 }
        )
        (print { event: "oracle-removed", oracle: oracle })
        (ok true)
    )
)

;; Verify impact for a proposal (oracle function)
(define-public (verify-impact (proposal-id uint) (impact-score uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
            (oracle-data (unwrap! (map-get? verified-oracles { oracle: tx-sender }) err-invalid-verifier))
        )
        ;; Validate verifier
        (asserts! (get active oracle-data) err-invalid-verifier)
        (asserts! (is-none (map-get? impact-verifications
            { proposal-id: proposal-id, verifier: tx-sender })) err-already-verified)

        ;; Record verification
        (map-set impact-verifications
            { proposal-id: proposal-id, verifier: tx-sender }
            {
                verified: true,
                verification-timestamp: stacks-block-height,
                impact-score: impact-score
            }
        )

        ;; Update oracle stats
        (map-set verified-oracles
            { oracle: tx-sender }
            (merge oracle-data {
                verification-count: (+ (get verification-count oracle-data) u1)
            })
        )

        ;; Mark proposal as verified
        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal { impact-verified: true })
        )

        ;; Print event
        (print {
            event: "impact-verified",
            proposal-id: proposal-id,
            verifier: tx-sender,
            impact-score: impact-score
        })

        (ok true)
    )
)

;; Claim rewards for voting on verified proposals
(define-public (claim-voting-rewards (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
            (user-vote (unwrap! (map-get? votes { proposal-id: proposal-id, voter: tx-sender }) err-not-found))
            (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
        )
        ;; Validate claim conditions
        (asserts! (get impact-verified proposal) err-not-found)
        (asserts! (> (get reward-pool proposal) u0) err-invalid-amount)

        ;; Calculate reward based on vote weight
        (let
            (
                (vote-weight (get vote-amount user-vote))
                (reward-amount (/ (* (get reward-pool proposal) vote-weight) total-votes))
            )
            ;; Transfer reward
            (try! (as-contract (ft-transfer? regen-token reward-amount tx-sender tx-sender)))

            ;; Update user stats
            (update-user-rewards tx-sender reward-amount)

            ;; Print event
            (print {
                event: "rewards-claimed",
                proposal-id: proposal-id,
                voter: tx-sender,
                reward-amount: reward-amount
            })

            (ok reward-amount)
        )
    )
)

;; Mint new tokens (owner only, for rewards distribution)
(define-public (mint-tokens (amount uint) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (try! (ft-mint? regen-token amount recipient))
        (var-set total-supply (+ (var-get total-supply) amount))
        (ok true)
    )
)

;; read only functions
;;

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals { proposal-id: proposal-id })
)

;; Get vote details
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get oracle status
(define-read-only (get-oracle (oracle principal))
    (map-get? verified-oracles { oracle: oracle })
)

;; Get impact verification
(define-read-only (get-impact-verification (proposal-id uint) (verifier principal))
    (map-get? impact-verifications { proposal-id: proposal-id, verifier: verifier })
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
    (map-get? user-stats { user: user })
)

;; Get token balance
(define-read-only (get-balance (account principal))
    (ok (ft-get-balance regen-token account))
)

;; Get total token supply
(define-read-only (get-total-supply)
    (ok (var-get total-supply))
)

;; Get current proposal count
(define-read-only (get-proposal-count)
    (ok (var-get proposal-count))
)

;; Get voting period
(define-read-only (get-voting-period)
    (ok (var-get voting-period))
)

;; Check if proposal is active
(define-read-only (is-proposal-active (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal (ok (and
            (is-eq (get status proposal) status-active)
            (<= stacks-block-height (get end-block proposal))
        ))
        (ok false)
    )
)

;; private functions
;;

;; Update user statistics
(define-private (update-user-stat (user principal) (stat-type (string-ascii 32)))
    (let
        (
            (current-stats (default-to
                { proposals-created: u0, votes-cast: u0, rewards-earned: u0 }
                (map-get? user-stats { user: user })
            ))
        )
        (map-set user-stats
            { user: user }
            (if (is-eq stat-type "proposals-created")
                (merge current-stats { proposals-created: (+ (get proposals-created current-stats) u1) })
                (if (is-eq stat-type "votes-cast")
                    (merge current-stats { votes-cast: (+ (get votes-cast current-stats) u1) })
                    current-stats
                )
            )
        )
    )
)

;; Update user rewards
(define-private (update-user-rewards (user principal) (reward-amount uint))
    (let
        (
            (current-stats (default-to
                { proposals-created: u0, votes-cast: u0, rewards-earned: u0 }
                (map-get? user-stats { user: user })
            ))
        )
        (map-set user-stats
            { user: user }
            (merge current-stats { rewards-earned: (+ (get rewards-earned current-stats) reward-amount) })
        )
    )
)
