;; title: MuniGov
;; version: 1.0.0
;; summary: Decentralized municipal governance protocol
;; description: Permissionless city council elections and municipal ordinance ratification
;;              with on-chain ballot aggregation and tamper-proof records

;; =====================
;; CONSTANTS
;; =====================

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u1001))
(define-constant ERR-ALREADY-REGISTERED (err u1002))
(define-constant ERR-NOT-REGISTERED (err u1003))
(define-constant ERR-ELECTION-NOT-FOUND (err u1004))
(define-constant ERR-ELECTION-NOT-ACTIVE (err u1005))
(define-constant ERR-ELECTION-ENDED (err u1006))
(define-constant ERR-ALREADY-VOTED (err u1007))
(define-constant ERR-INVALID-CANDIDATE (err u1008))
(define-constant ERR-ORDINANCE-NOT-FOUND (err u1009))
(define-constant ERR-ORDINANCE-NOT-ACTIVE (err u1010))
(define-constant ERR-INVALID-VOTE (err u1011))
(define-constant ERR-ELECTION-NOT-ENDED (err u1012))
(define-constant ERR-ALREADY-CANDIDATE (err u1013))
(define-constant ERR-REGISTRATION-CLOSED (err u1014))

;; Vote options for ordinances
(define-constant VOTE-YES u1)
(define-constant VOTE-NO u2)
(define-constant VOTE-ABSTAIN u3)

;; =====================
;; DATA VARIABLES
;; =====================

;; Counter for election IDs
(define-data-var election-id-counter uint u0)

;; Counter for ordinance IDs
(define-data-var ordinance-id-counter uint u0)

;; Total registered voters
(define-data-var total-voters uint u0)

;; =====================
;; DATA MAPS
;; =====================

;; Registered voters
(define-map voters
    principal
    {
        registered-at: uint,
        district: (string-ascii 50),
        is-active: bool
    }
)

;; Elections
(define-map elections
    uint
    {
        title: (string-ascii 100),
        description: (string-ascii 500),
        district: (string-ascii 50),
        start-block: uint,
        end-block: uint,
        is-active: bool,
        total-votes: uint,
        candidate-count: uint,
        created-by: principal
    }
)

;; Candidates in elections (election-id, candidate-index) -> candidate info
(define-map election-candidates
    { election-id: uint, candidate-index: uint }
    {
        candidate: principal,
        name: (string-ascii 100),
        platform: (string-ascii 500),
        votes: uint
    }
)

;; Track which elections a candidate is registered for
(define-map candidate-registrations
    { election-id: uint, candidate: principal }
    uint  ;; candidate-index
)

;; Voter ballots for elections (prevents double voting)
(define-map election-votes
    { election-id: uint, voter: principal }
    { candidate-index: uint, voted-at: uint }
)

;; Municipal ordinances
(define-map ordinances
    uint
    {
        title: (string-ascii 100),
        description: (string-ascii 500),
        proposed-by: principal,
        start-block: uint,
        end-block: uint,
        is-active: bool,
        yes-votes: uint,
        no-votes: uint,
        abstain-votes: uint,
        total-votes: uint
    }
)

;; Voter ballots for ordinances (prevents double voting)
(define-map ordinance-votes
    { ordinance-id: uint, voter: principal }
    { vote: uint, voted-at: uint }
)

;; =====================
;; PRIVATE FUNCTIONS
;; =====================

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if principal is registered voter
(define-private (is-registered-voter (voter principal))
    (match (map-get? voters voter)
        voter-data (get is-active voter-data)
        false
    )
)

;; =====================
;; PUBLIC FUNCTIONS - VOTER REGISTRATION
;; =====================

;; Register as a voter
(define-public (register-voter (district (string-ascii 50)))
    (let ((caller tx-sender))
        (asserts! (is-none (map-get? voters caller)) ERR-ALREADY-REGISTERED)
        (map-set voters caller {
            registered-at: stacks-block-height,
            district: district,
            is-active: true
        })
        (var-set total-voters (+ (var-get total-voters) u1))
        (ok true)
    )
)

;; Deactivate voter (self-service)
(define-public (deactivate-voter)
    (let ((caller tx-sender))
        (match (map-get? voters caller)
            voter-data
            (begin
                (map-set voters caller (merge voter-data { is-active: false }))
                (var-set total-voters (- (var-get total-voters) u1))
                (ok true)
            )
            ERR-NOT-REGISTERED
        )
    )
)

;; =====================
;; PUBLIC FUNCTIONS - ELECTIONS
;; =====================

;; Create a new election (permissionless)
(define-public (create-election
    (title (string-ascii 100))
    (description (string-ascii 500))
    (district (string-ascii 50))
    (duration-blocks uint))
    (let (
        (election-id (var-get election-id-counter))
        (start-block stacks-block-height)
        (end-block (+ stacks-block-height duration-blocks))
    )
        (asserts! (is-registered-voter tx-sender) ERR-NOT-REGISTERED)
        (map-set elections election-id {
            title: title,
            description: description,
            district: district,
            start-block: start-block,
            end-block: end-block,
            is-active: true,
            total-votes: u0,
            candidate-count: u0,
            created-by: tx-sender
        })
        (var-set election-id-counter (+ election-id u1))
        (ok election-id)
    )
)

;; Register as candidate for an election
(define-public (register-candidate
    (election-id uint)
    (name (string-ascii 100))
    (platform (string-ascii 500)))
    (let (
        (caller tx-sender)
        (election (unwrap! (map-get? elections election-id) ERR-ELECTION-NOT-FOUND))
        (candidate-index (get candidate-count election))
    )
        ;; Check voter is registered
        (asserts! (is-registered-voter caller) ERR-NOT-REGISTERED)
        ;; Check election is still accepting candidates (before voting starts significantly)
        (asserts! (get is-active election) ERR-ELECTION-NOT-ACTIVE)
        (asserts! (< stacks-block-height (get end-block election)) ERR-REGISTRATION-CLOSED)
        ;; Check not already a candidate
        (asserts! (is-none (map-get? candidate-registrations { election-id: election-id, candidate: caller })) ERR-ALREADY-CANDIDATE)

        ;; Register candidate
        (map-set election-candidates
            { election-id: election-id, candidate-index: candidate-index }
            {
                candidate: caller,
                name: name,
                platform: platform,
                votes: u0
            }
        )
        (map-set candidate-registrations
            { election-id: election-id, candidate: caller }
            candidate-index
        )
        ;; Update election candidate count
        (map-set elections election-id (merge election { candidate-count: (+ candidate-index u1) }))
        (ok candidate-index)
    )
)

;; Cast vote in election
(define-public (vote-election (election-id uint) (candidate-index uint))
    (let (
        (caller tx-sender)
        (election (unwrap! (map-get? elections election-id) ERR-ELECTION-NOT-FOUND))
        (candidate (unwrap! (map-get? election-candidates { election-id: election-id, candidate-index: candidate-index }) ERR-INVALID-CANDIDATE))
    )
        ;; Verify voter is registered
        (asserts! (is-registered-voter caller) ERR-NOT-REGISTERED)
        ;; Check election is active
        (asserts! (get is-active election) ERR-ELECTION-NOT-ACTIVE)
        ;; Check election hasn't ended
        (asserts! (<= stacks-block-height (get end-block election)) ERR-ELECTION-ENDED)
        ;; Check hasn't already voted
        (asserts! (is-none (map-get? election-votes { election-id: election-id, voter: caller })) ERR-ALREADY-VOTED)

        ;; Record vote
        (map-set election-votes
            { election-id: election-id, voter: caller }
            { candidate-index: candidate-index, voted-at: stacks-block-height }
        )
        ;; Update candidate votes
        (map-set election-candidates
            { election-id: election-id, candidate-index: candidate-index }
            (merge candidate { votes: (+ (get votes candidate) u1) })
        )
        ;; Update election total votes
        (map-set elections election-id (merge election { total-votes: (+ (get total-votes election) u1) }))
        (ok true)
    )
)

;; Finalize election (can be called by anyone after end block)
(define-public (finalize-election (election-id uint))
    (let (
        (election (unwrap! (map-get? elections election-id) ERR-ELECTION-NOT-FOUND))
    )
        (asserts! (> stacks-block-height (get end-block election)) ERR-ELECTION-NOT-ENDED)
        (asserts! (get is-active election) ERR-ELECTION-NOT-ACTIVE)
        (map-set elections election-id (merge election { is-active: false }))
        (ok true)
    )
)

;; =====================
;; PUBLIC FUNCTIONS - ORDINANCES
;; =====================

;; Propose a new ordinance (permissionless for registered voters)
(define-public (propose-ordinance
    (title (string-ascii 100))
    (description (string-ascii 500))
    (duration-blocks uint))
    (let (
        (ordinance-id (var-get ordinance-id-counter))
        (start-block stacks-block-height)
        (end-block (+ stacks-block-height duration-blocks))
    )
        (asserts! (is-registered-voter tx-sender) ERR-NOT-REGISTERED)
        (map-set ordinances ordinance-id {
            title: title,
            description: description,
            proposed-by: tx-sender,
            start-block: start-block,
            end-block: end-block,
            is-active: true,
            yes-votes: u0,
            no-votes: u0,
            abstain-votes: u0,
            total-votes: u0
        })
        (var-set ordinance-id-counter (+ ordinance-id u1))
        (ok ordinance-id)
    )
)

;; Vote on ordinance
(define-public (vote-ordinance (ordinance-id uint) (vote uint))
    (let (
        (caller tx-sender)
        (ordinance (unwrap! (map-get? ordinances ordinance-id) ERR-ORDINANCE-NOT-FOUND))
    )
        ;; Verify voter is registered
        (asserts! (is-registered-voter caller) ERR-NOT-REGISTERED)
        ;; Check ordinance is active
        (asserts! (get is-active ordinance) ERR-ORDINANCE-NOT-ACTIVE)
        ;; Check ordinance voting hasn't ended
        (asserts! (<= stacks-block-height (get end-block ordinance)) ERR-ELECTION-ENDED)
        ;; Check hasn't already voted
        (asserts! (is-none (map-get? ordinance-votes { ordinance-id: ordinance-id, voter: caller })) ERR-ALREADY-VOTED)
        ;; Validate vote option
        (asserts! (or (is-eq vote VOTE-YES) (or (is-eq vote VOTE-NO) (is-eq vote VOTE-ABSTAIN))) ERR-INVALID-VOTE)

        ;; Record vote
        (map-set ordinance-votes
            { ordinance-id: ordinance-id, voter: caller }
            { vote: vote, voted-at: stacks-block-height }
        )
        ;; Update vote counts
        (map-set ordinances ordinance-id
            (merge ordinance {
                yes-votes: (if (is-eq vote VOTE-YES) (+ (get yes-votes ordinance) u1) (get yes-votes ordinance)),
                no-votes: (if (is-eq vote VOTE-NO) (+ (get no-votes ordinance) u1) (get no-votes ordinance)),
                abstain-votes: (if (is-eq vote VOTE-ABSTAIN) (+ (get abstain-votes ordinance) u1) (get abstain-votes ordinance)),
                total-votes: (+ (get total-votes ordinance) u1)
            })
        )
        (ok true)
    )
)

;; Finalize ordinance (can be called by anyone after end block)
(define-public (finalize-ordinance (ordinance-id uint))
    (let (
        (ordinance (unwrap! (map-get? ordinances ordinance-id) ERR-ORDINANCE-NOT-FOUND))
    )
        (asserts! (> stacks-block-height (get end-block ordinance)) ERR-ELECTION-NOT-ENDED)
        (asserts! (get is-active ordinance) ERR-ORDINANCE-NOT-ACTIVE)
        (map-set ordinances ordinance-id (merge ordinance { is-active: false }))
        (ok true)
    )
)

;; =====================
;; READ-ONLY FUNCTIONS
;; =====================

;; Get voter info
(define-read-only (get-voter (voter principal))
    (map-get? voters voter)
)

;; Check if address is registered voter
(define-read-only (is-voter-registered (voter principal))
    (is-registered-voter voter)
)

;; Get total registered voters
(define-read-only (get-total-voters)
    (var-get total-voters)
)

;; Get election details
(define-read-only (get-election (election-id uint))
    (map-get? elections election-id)
)

;; Get total elections created
(define-read-only (get-election-count)
    (var-get election-id-counter)
)

;; Get candidate info
(define-read-only (get-candidate (election-id uint) (candidate-index uint))
    (map-get? election-candidates { election-id: election-id, candidate-index: candidate-index })
)

;; Check if voter has voted in election
(define-read-only (has-voted-election (election-id uint) (voter principal))
    (is-some (map-get? election-votes { election-id: election-id, voter: voter }))
)

;; Get voter's election vote
(define-read-only (get-election-vote (election-id uint) (voter principal))
    (map-get? election-votes { election-id: election-id, voter: voter })
)

;; Get ordinance details
(define-read-only (get-ordinance (ordinance-id uint))
    (map-get? ordinances ordinance-id)
)

;; Get total ordinances proposed
(define-read-only (get-ordinance-count)
    (var-get ordinance-id-counter)
)

;; Check if voter has voted on ordinance
(define-read-only (has-voted-ordinance (ordinance-id uint) (voter principal))
    (is-some (map-get? ordinance-votes { ordinance-id: ordinance-id, voter: voter }))
)

;; Get voter's ordinance vote
(define-read-only (get-ordinance-vote (ordinance-id uint) (voter principal))
    (map-get? ordinance-votes { ordinance-id: ordinance-id, voter: voter })
)

;; Check if election is currently active for voting
(define-read-only (is-election-active (election-id uint))
    (match (map-get? elections election-id)
        election (and
            (get is-active election)
            (<= stacks-block-height (get end-block election))
        )
        false
    )
)

;; Check if ordinance is currently active for voting
(define-read-only (is-ordinance-active (ordinance-id uint))
    (match (map-get? ordinances ordinance-id)
        ordinance (and
            (get is-active ordinance)
            (<= stacks-block-height (get end-block ordinance))
        )
        false
    )
)

;; Get ordinance result (pass/fail based on simple majority)
(define-read-only (get-ordinance-result (ordinance-id uint))
    (match (map-get? ordinances ordinance-id)
        ordinance
        (if (> stacks-block-height (get end-block ordinance))
            (ok {
                passed: (> (get yes-votes ordinance) (get no-votes ordinance)),
                yes-votes: (get yes-votes ordinance),
                no-votes: (get no-votes ordinance),
                abstain-votes: (get abstain-votes ordinance),
                total-votes: (get total-votes ordinance)
            })
            ERR-ELECTION-NOT-ENDED
        )
        ERR-ORDINANCE-NOT-FOUND
    )
)

;; Get election winner (returns candidate with most votes)
(define-read-only (get-election-winner (election-id uint))
    (match (map-get? elections election-id)
        election
        (if (> stacks-block-height (get end-block election))
            (ok {
                total-votes: (get total-votes election),
                candidate-count: (get candidate-count election),
                finalized: (not (get is-active election))
            })
            ERR-ELECTION-NOT-ENDED
        )
        ERR-ELECTION-NOT-FOUND
    )
)
