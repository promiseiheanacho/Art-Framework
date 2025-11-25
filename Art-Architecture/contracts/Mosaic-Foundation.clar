;; Decentralized Art Crowdfunding Platform Smart Contract
;; A transparent blockchain-based system for funding public art installations through community contributions.
;; Features include milestone-based fund distribution, contributor-weighted voting, refund mechanisms,
;; and comprehensive project lifecycle management from proposal to completion.

;; Error constants for contract validation and security
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-PROJECT-NOT-FOUND (err u101))
(define-constant ERR-PROJECT-ID-EXISTS (err u102))
(define-constant ERR-DEADLINE-EXPIRED (err u103))
(define-constant ERR-FUNDING-ACTIVE (err u104))
(define-constant ERR-INSUFFICIENT-BALANCE (err u105))
(define-constant ERR-FUNDING-INCOMPLETE (err u106))
(define-constant ERR-MILESTONE-COMPLETED (err u107))
(define-constant ERR-INVALID-AMOUNT (err u108))
(define-constant ERR-REFUND-UNAVAILABLE (err u109))
(define-constant ERR-VOTING-ENDED (err u110))
(define-constant ERR-DUPLICATE-VOTE (err u111))
(define-constant ERR-THRESHOLD-NOT-MET (err u112))
(define-constant ERR-INVALID-INPUT (err u113))

;; Platform administrator who can manage critical operations
(define-constant platform-admin tx-sender)

;; Minimum funding threshold required for project activation (1 STX)
(define-constant min-funding-threshold u1000000)

;; Standard funding period in blocks (approximately 30 days at 10-minute blocks)
(define-constant funding-period-blocks u4320)

;; Voting period for community governance decisions (approximately 7 days)
(define-constant voting-period-blocks u1008)

;; Validation boundaries for input parameters
(define-constant max-project-id u1000000)
(define-constant max-milestone-id u1000)
(define-constant max-funding-goal u100000000000000)
(define-constant max-milestones-per-project u100)
(define-constant max-milestone-payout u10000000000)

;; Project status indicators throughout lifecycle
(define-constant status-pending-approval u0)
(define-constant status-funding-open u1)
(define-constant status-fully-funded u2)
(define-constant status-in-progress u3)
(define-constant status-completed u4)
(define-constant status-cancelled u5)

;; Primary storage for art project details and current state
(define-map art-projects
    { project-id: uint }
    {
        creator: principal,
        title: (string-ascii 100),
        description: (string-utf8 500),
        location: (string-ascii 100),
        funding-goal: uint,
        total-raised: uint,
        deadline-block: uint,
        status: uint,
        created-at-block: uint,
        expected-completion-block: uint,
        total-milestones: uint,
        completed-milestones: uint
    }
)

;; Tracks individual contributions per contributor per project
(define-map project-contributions
    { project-id: uint, contributor: principal }
    { amount: uint, contributed-at-block: uint }
)

;; Aggregates lifetime contribution statistics for each user
(define-map contributor-stats
    { contributor: principal }
    { total-contributed: uint, projects-supported: uint }
)

;; Stores milestone definitions and completion tracking
(define-map project-milestones
    { project-id: uint, milestone-id: uint }
    {
        description: (string-utf8 200),
        target-block: uint,
        completed-at-block: (optional uint),
        payout-amount: uint,
        is-complete: bool
    }
)

;; Records governance votes from contributors with their voting power
(define-map project-votes
    { project-id: uint, voter: principal }
    {
        vote-in-favor: bool,
        voting-power: uint,
        voted-at-block: uint
    }
)

;; Configurable platform settings for dynamic adjustment
(define-map platform-settings
    { setting-key: (string-ascii 50) }
    { setting-value: uint }
)

;; Platform-wide metrics for analytics and reporting
(define-data-var total-projects-created uint u0)
(define-data-var total-funds-raised uint u0)
(define-data-var total-projects-completed uint u0)
(define-data-var next-project-id uint u1)

;; Validates that project ID is within acceptable range and non-zero
(define-private (validate-project-id (project-id uint))
    (and (> project-id u0) (<= project-id max-project-id))
)

;; Validates that milestone ID is within acceptable range and non-zero
(define-private (validate-milestone-id (milestone-id uint))
    (and (> milestone-id u0) (<= milestone-id max-milestone-id))
)

;; Checks that ASCII string contains actual content
(define-private (validate-ascii-string (text (string-ascii 100)))
    (> (len text) u0)
)

;; Checks that UTF-8 string contains actual content
(define-private (validate-utf8-string (text (string-utf8 500)))
    (> (len text) u0)
)

;; Validates funding amount is positive and within platform limits
(define-private (validate-funding-amount (amount uint))
    (and (> amount u0) (<= amount max-funding-goal))
)

;; Validates milestone count is reasonable for project management
(define-private (validate-milestone-count (count uint))
    (and (> count u0) (<= count max-milestones-per-project))
)

;; Validates milestone payout doesn't exceed reasonable bounds
(define-private (validate-milestone-payout (amount uint))
    (and (> amount u0) (<= amount max-milestone-payout))
)

;; Retrieves complete information for a specific art project
(define-read-only (get-project-details (project-id uint))
    (map-get? art-projects { project-id: project-id })
)

;; Retrieves a contributor's investment details for a specific project
(define-read-only (get-contribution-info (project-id uint) (contributor principal))
    (map-get? project-contributions { project-id: project-id, contributor: contributor })
)

;; Retrieves aggregate statistics for a contributor across all projects
(define-read-only (get-contributor-stats (contributor principal))
    (map-get? contributor-stats { contributor: contributor })
)

;; Retrieves detailed information about a specific project milestone
(define-read-only (get-milestone-details (project-id uint) (milestone-id uint))
    (map-get? project-milestones { project-id: project-id, milestone-id: milestone-id })
)

;; Retrieves voting record for a contributor on a specific project
(define-read-only (get-vote-info (project-id uint) (voter principal))
    (map-get? project-votes { project-id: project-id, voter: voter })
)

;; Retrieves comprehensive platform statistics and metrics
(define-read-only (get-platform-stats)
    {
        total-projects: (var-get total-projects-created),
        total-raised: (var-get total-funds-raised),
        completed-projects: (var-get total-projects-completed),
        next-id: (var-get next-project-id)
    }
)

;; Checks if a project is currently in its active funding period
(define-read-only (is-funding-active (project-id uint))
    (match (map-get? art-projects { project-id: project-id })
        project-data
        (and 
            (is-eq (get status project-data) status-funding-open)
            (<= block-height (get deadline-block project-data))
        )
        false
    )
)

;; Calculates the percentage of funding goal achieved for a project
(define-read-only (get-funding-percentage (project-id uint))
    (match (map-get? art-projects { project-id: project-id })
        project-data
        (let ((goal (get funding-goal project-data))
              (raised (get total-raised project-data)))
            (if (> goal u0)
                (/ (* raised u100) goal)
                u0
            )
        )
        u0
    )
)

;; Creates a new art project proposal with all required details
(define-public (create-art-project 
    (title (string-ascii 100))
    (description (string-utf8 500))
    (location (string-ascii 100))
    (funding-goal uint)
    (completion-deadline uint)
    (milestone-count uint)
)
    (let ((new-id (var-get next-project-id))
          (funding-deadline (+ block-height funding-period-blocks)))
        
        ;; Validate all input parameters meet platform requirements
        (asserts! (validate-ascii-string title) ERR-INVALID-INPUT)
        (asserts! (validate-utf8-string description) ERR-INVALID-INPUT)
        (asserts! (validate-ascii-string location) ERR-INVALID-INPUT)
        (asserts! (validate-funding-amount funding-goal) ERR-INVALID-AMOUNT)
        (asserts! (> completion-deadline block-height) ERR-INVALID-AMOUNT)
        (asserts! (validate-milestone-count milestone-count) ERR-INVALID-AMOUNT)
        
        ;; Ensure project ID is not already in use
        (asserts! (is-none (map-get? art-projects { project-id: new-id })) ERR-PROJECT-ID-EXISTS)
        
        ;; Store new project with initial state
        (map-set art-projects
            { project-id: new-id }
            {
                creator: tx-sender,
                title: title,
                description: description,
                location: location,
                funding-goal: funding-goal,
                total-raised: u0,
                deadline-block: funding-deadline,
                status: status-pending-approval,
                created-at-block: block-height,
                expected-completion-block: completion-deadline,
                total-milestones: milestone-count,
                completed-milestones: u0
            }
        )
        
        ;; Update platform-wide counters
        (var-set total-projects-created (+ (var-get total-projects-created) u1))
        (var-set next-project-id (+ new-id u1))
        
        (ok new-id)
    )
)

;; Activates a project's funding period after administrative approval
(define-public (activate-funding (project-id uint))
    (begin
        ;; Ensure project ID is valid
        (asserts! (validate-project-id project-id) ERR-INVALID-INPUT)
        
        (match (map-get? art-projects { project-id: project-id })
            project-data
            (begin
                ;; Verify caller is authorized (creator or admin)
                (asserts! (or 
                    (is-eq tx-sender (get creator project-data))
                    (is-eq tx-sender platform-admin)
                ) ERR-UNAUTHORIZED-ACCESS)
                
                ;; Ensure project is in pending approval state
                (asserts! (is-eq (get status project-data) status-pending-approval) ERR-FUNDING-ACTIVE)
                
                ;; Update project status to accept contributions
                (map-set art-projects
                    { project-id: project-id }
                    (merge project-data { status: status-funding-open })
                )
                
                (ok true)
            )
            ERR-PROJECT-NOT-FOUND
        )
    )
)

;; Processes a financial contribution to an active art project
(define-public (contribute-to-project (project-id uint) (amount uint))
    (begin
        ;; Validate contribution parameters
        (asserts! (validate-project-id project-id) ERR-INVALID-INPUT)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        
        (match (map-get? art-projects { project-id: project-id })
            project-data
            (begin
                ;; Verify project is accepting contributions
                (asserts! (is-funding-active project-id) ERR-DEADLINE-EXPIRED)
                
                ;; Transfer funds from contributor to contract
                (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
                
                ;; Update project's total raised amount
                (let ((new-total (+ (get total-raised project-data) amount)))
                    (map-set art-projects
                        { project-id: project-id }
                        (merge project-data { total-raised: new-total })
                    )
                    
                    ;; Record or update contributor's investment
                    (match (map-get? project-contributions { project-id: project-id, contributor: tx-sender })
                        existing-contribution
                        ;; Add to existing contribution
                        (map-set project-contributions
                            { project-id: project-id, contributor: tx-sender }
                            {
                                amount: (+ (get amount existing-contribution) amount),
                                contributed-at-block: (get contributed-at-block existing-contribution)
                            }
                        )
                        ;; Create new contribution record
                        (map-set project-contributions
                            { project-id: project-id, contributor: tx-sender }
                            {
                                amount: amount,
                                contributed-at-block: block-height
                            }
                        )
                    )
                    
                    ;; Update contributor's lifetime statistics
                    (match (map-get? contributor-stats { contributor: tx-sender })
                        existing-stats
                        ;; Update existing stats
                        (map-set contributor-stats
                            { contributor: tx-sender }
                            {
                                total-contributed: (+ (get total-contributed existing-stats) amount),
                                projects-supported: (get projects-supported existing-stats)
                            }
                        )
                        ;; Initialize new contributor stats
                        (map-set contributor-stats
                            { contributor: tx-sender }
                            {
                                total-contributed: amount,
                                projects-supported: u1
                            }
                        )
                    )
                    
                    ;; Update platform's total funds raised
                    (var-set total-funds-raised (+ (var-get total-funds-raised) amount))
                    
                    ;; Mark project as fully funded if goal reached
                    (if (>= new-total (get funding-goal project-data))
                        (map-set art-projects
                            { project-id: project-id }
                            (merge project-data { 
                                total-raised: new-total,
                                status: status-fully-funded 
                            })
                        )
                        true
                    )
                    
                    (ok amount)
                )
            )
            ERR-PROJECT-NOT-FOUND
        )
    )
)

;; Creates a new milestone for tracking project progress
(define-public (add-milestone 
    (project-id uint)
    (milestone-id uint)
    (description (string-utf8 200))
    (target-block uint)
    (payout uint)
)
    (begin
        ;; Validate all milestone parameters
        (asserts! (validate-project-id project-id) ERR-INVALID-INPUT)
        (asserts! (validate-milestone-id milestone-id) ERR-INVALID-INPUT)
        (asserts! (validate-utf8-string description) ERR-INVALID-INPUT)
        (asserts! (> target-block block-height) ERR-INVALID-INPUT)
        (asserts! (validate-milestone-payout payout) ERR-INVALID-INPUT)
        
        (match (map-get? art-projects { project-id: project-id })
            project-data
            (begin
                ;; Verify caller is project creator
                (asserts! (is-eq tx-sender (get creator project-data)) ERR-UNAUTHORIZED-ACCESS)
                
                ;; Ensure milestone ID is unique for this project
                (asserts! (is-none (map-get? project-milestones { project-id: project-id, milestone-id: milestone-id })) ERR-PROJECT-ID-EXISTS)
                
                ;; Store milestone details
                (map-set project-milestones
                    { project-id: project-id, milestone-id: milestone-id }
                    {
                        description: description,
                        target-block: target-block,
                        completed-at-block: none,
                        payout-amount: payout,
                        is-complete: false
                    }
                )
                
                (ok true)
            )
            ERR-PROJECT-NOT-FOUND
        )
    )
)

;; Marks a milestone as complete and releases funds to project creator
(define-public (complete-milestone (project-id uint) (milestone-id uint))
    (begin
        ;; Validate identifiers
        (asserts! (validate-project-id project-id) ERR-INVALID-INPUT)
        (asserts! (validate-milestone-id milestone-id) ERR-INVALID-INPUT)
        
        (match (map-get? art-projects { project-id: project-id })
            project-data
            (match (map-get? project-milestones { project-id: project-id, milestone-id: milestone-id })
                milestone-data
                (begin
                    ;; Verify caller is project creator
                    (asserts! (is-eq tx-sender (get creator project-data)) ERR-UNAUTHORIZED-ACCESS)
                    
                    ;; Ensure project has adequate funding
                    (asserts! (is-eq (get status project-data) status-fully-funded) ERR-FUNDING-INCOMPLETE)
                    
                    ;; Verify milestone is not already complete
                    (asserts! (not (get is-complete milestone-data)) ERR-MILESTONE-COMPLETED)
                    
                    ;; Update milestone status
                    (map-set project-milestones
                        { project-id: project-id, milestone-id: milestone-id }
                        (merge milestone-data {
                            completed-at-block: (some block-height),
                            is-complete: true
                        })
                    )
                    
                    ;; Transfer milestone payout to creator
                    (try! (as-contract (stx-transfer? (get payout-amount milestone-data) tx-sender (get creator project-data))))
                    
                    ;; Update project completion tracking
                    (let ((new-completed-count (+ (get completed-milestones project-data) u1)))
                        (map-set art-projects
                            { project-id: project-id }
                            (merge project-data { 
                                completed-milestones: new-completed-count,
                                status: (if (is-eq new-completed-count (get total-milestones project-data))
                                    status-completed
                                    status-in-progress
                                )
                            })
                        )
                        
                        ;; Increment platform completion counter if fully finished
                        (if (is-eq new-completed-count (get total-milestones project-data))
                            (var-set total-projects-completed (+ (var-get total-projects-completed) u1))
                            true
                        )
                    )
                    
                    (ok true)
                )
                ERR-PROJECT-NOT-FOUND
            )
            ERR-PROJECT-NOT-FOUND
        )
    )
)

;; Records a contributor's weighted vote on project decisions
(define-public (submit-vote (project-id uint) (approve bool))
    (begin
        ;; Validate project ID
        (asserts! (validate-project-id project-id) ERR-INVALID-INPUT)
        
        (match (map-get? art-projects { project-id: project-id })
            project-data
            (match (map-get? project-contributions { project-id: project-id, contributor: tx-sender })
                contribution-data
                (begin
                    ;; Ensure voter hasn't already voted
                    (asserts! (is-none (map-get? project-votes { project-id: project-id, voter: tx-sender })) ERR-DUPLICATE-VOTE)
                    
                    ;; Record vote with weight proportional to contribution
                    (map-set project-votes
                        { project-id: project-id, voter: tx-sender }
                        {
                            vote-in-favor: approve,
                            voting-power: (get amount contribution-data),
                            voted-at-block: block-height
                        }
                    )
                    
                    (ok true)
                )
                ERR-UNAUTHORIZED-ACCESS
            )
            ERR-PROJECT-NOT-FOUND
        )
    )
)

;; Processes refund request for eligible contributors
(define-public (request-refund (project-id uint))
    (begin
        ;; Validate project ID
        (asserts! (validate-project-id project-id) ERR-INVALID-INPUT)
        
        (match (map-get? art-projects { project-id: project-id })
            project-data
            (match (map-get? project-contributions { project-id: project-id, contributor: tx-sender })
                contribution-data
                (begin
                    ;; Verify refund eligibility conditions
                    (asserts! (or
                        (is-eq (get status project-data) status-cancelled)
                        (and
                            (> block-height (get deadline-block project-data))
                            (< (get total-raised project-data) min-funding-threshold)
                        )
                    ) ERR-REFUND-UNAVAILABLE)
                    
                    ;; Execute refund transfer
                    (try! (as-contract (stx-transfer? (get amount contribution-data) tx-sender tx-sender)))
                    
                    ;; Remove contribution record after successful refund
                    (map-delete project-contributions { project-id: project-id, contributor: tx-sender })
                    
                    (ok (get amount contribution-data))
                )
                ERR-INSUFFICIENT-BALANCE
            )
            ERR-PROJECT-NOT-FOUND
        )
    )
)

;; Cancels a project and enables refunds for all contributors
(define-public (cancel-project (project-id uint))
    (begin
        ;; Validate project ID
        (asserts! (validate-project-id project-id) ERR-INVALID-INPUT)
        
        (match (map-get? art-projects { project-id: project-id })
            project-data
            (begin
                ;; Verify caller is platform administrator
                (asserts! (is-eq tx-sender platform-admin) ERR-UNAUTHORIZED-ACCESS)
                
                ;; Update project status to cancelled
                (map-set art-projects
                    { project-id: project-id }
                    (merge project-data { status: status-cancelled })
                )
                
                (ok true)
            )
            ERR-PROJECT-NOT-FOUND
        )
    )
)

;; Updates platform configuration settings
(define-public (update-platform-setting (key (string-ascii 50)) (value uint))
    (begin
        ;; Validate setting parameters
        (asserts! (validate-ascii-string key) ERR-INVALID-INPUT)
        (asserts! (> value u0) ERR-INVALID-INPUT)
        
        ;; Verify caller is platform administrator
        (asserts! (is-eq tx-sender platform-admin) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Apply configuration update
        (map-set platform-settings
            { setting-key: key }
            { setting-value: value }
        )
        
        (ok true)
    )
)