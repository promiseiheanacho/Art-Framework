# Decentralized Art Crowdfunding Platform

A transparent blockchain-based smart contract system for funding public art installations through community contributions, built on the Stacks blockchain using Clarity.

## Overview

This smart contract enables artists and communities to propose, fund, and execute public art projects through a decentralized, transparent crowdfunding mechanism. The platform features milestone-based fund distribution, contributor-weighted voting, automated refund mechanisms, and comprehensive project lifecycle management.

## Core Features

### Project Management
- Create art project proposals with detailed descriptions, locations, and funding goals
- Administrative approval process before funding activation
- Project lifecycle tracking from proposal through completion
- Support for up to 100 milestones per project

### Funding Mechanism
- Transparent contribution tracking for all supporters
- Automatic status updates when funding goals are reached
- Configurable funding periods (default: approximately 30 days)
- Minimum funding threshold of 1 STX for project activation

### Milestone System
- Milestone-based fund distribution to project creators
- Progress tracking with target completion blocks
- Automated payout upon milestone completion
- Milestone verification before fund release

### Governance
- Contributor-weighted voting system
- Voting power proportional to contribution amount
- 7-day voting periods for governance decisions
- One vote per contributor per project

### Refund Protection
- Automatic refund eligibility for failed projects
- Refunds available when minimum threshold not met
- Administrative project cancellation capability
- Complete contribution history tracking

## Technical Specifications

### Constants

**Error Codes:**
- ERR-UNAUTHORIZED-ACCESS (100): Caller lacks required permissions
- ERR-PROJECT-NOT-FOUND (101): Project ID does not exist
- ERR-PROJECT-ID-EXISTS (102): Duplicate project or milestone ID
- ERR-DEADLINE-EXPIRED (103): Funding period has ended
- ERR-FUNDING-ACTIVE (104): Invalid operation during active funding
- ERR-INSUFFICIENT-BALANCE (105): Insufficient funds for operation
- ERR-FUNDING-INCOMPLETE (106): Project funding goal not met
- ERR-MILESTONE-COMPLETED (107): Milestone already marked complete
- ERR-INVALID-AMOUNT (108): Amount outside valid range
- ERR-REFUND-UNAVAILABLE (109): Refund conditions not met
- ERR-VOTING-ENDED (110): Voting period has concluded
- ERR-DUPLICATE-VOTE (111): Contributor has already voted
- ERR-THRESHOLD-NOT-MET (112): Required threshold not achieved
- ERR-INVALID-INPUT (113): Invalid parameter provided

**Platform Parameters:**
- Minimum funding threshold: 1,000,000 microSTX (1 STX)
- Funding period: 4,320 blocks (approximately 30 days)
- Voting period: 1,008 blocks (approximately 7 days)
- Maximum project ID: 1,000,000
- Maximum milestone ID: 1,000
- Maximum funding goal: 100,000,000,000,000 microSTX
- Maximum milestones per project: 100
- Maximum milestone payout: 10,000,000,000 microSTX

**Project Status Codes:**
- 0: Pending approval
- 1: Funding open
- 2: Fully funded
- 3: In progress
- 4: Completed
- 5: Cancelled

## Public Functions

### create-art-project
Creates a new art project proposal.

**Parameters:**
- title (string-ascii 100): Project title
- description (string-utf8 500): Detailed project description
- location (string-ascii 100): Physical installation location
- funding-goal (uint): Target funding amount in microSTX
- completion-deadline (uint): Expected completion block height
- milestone-count (uint): Number of project milestones

**Returns:** Project ID (uint)

**Authorization:** Any user

### activate-funding
Activates the funding period for an approved project.

**Parameters:**
- project-id (uint): Target project identifier

**Returns:** Boolean success indicator

**Authorization:** Project creator or platform admin

### contribute-to-project
Contributes funds to an active art project.

**Parameters:**
- project-id (uint): Target project identifier
- amount (uint): Contribution amount in microSTX

**Returns:** Contribution amount (uint)

**Authorization:** Any user with sufficient STX balance

### add-milestone
Creates a new milestone for project progress tracking.

**Parameters:**
- project-id (uint): Target project identifier
- milestone-id (uint): Unique milestone identifier
- description (string-utf8 200): Milestone description
- target-block (uint): Expected completion block height
- payout (uint): Funds released upon completion in microSTX

**Returns:** Boolean success indicator

**Authorization:** Project creator

### complete-milestone
Marks a milestone as complete and releases associated funds.

**Parameters:**
- project-id (uint): Target project identifier
- milestone-id (uint): Milestone to complete

**Returns:** Boolean success indicator

**Authorization:** Project creator

### submit-vote
Records a contributor's weighted vote on project decisions.

**Parameters:**
- project-id (uint): Target project identifier
- approve (bool): Vote decision (true for approval)

**Returns:** Boolean success indicator

**Authorization:** Project contributors only

### request-refund
Processes a refund for eligible contributors.

**Parameters:**
- project-id (uint): Target project identifier

**Returns:** Refunded amount (uint)

**Authorization:** Project contributors (when eligible)

**Eligibility Conditions:**
- Project is cancelled, OR
- Funding deadline passed and minimum threshold not met

### cancel-project
Cancels a project and enables refunds for all contributors.

**Parameters:**
- project-id (uint): Target project identifier

**Returns:** Boolean success indicator

**Authorization:** Platform admin only

### update-platform-setting
Updates platform configuration settings.

**Parameters:**
- key (string-ascii 50): Setting identifier
- value (uint): New setting value

**Returns:** Boolean success indicator

**Authorization:** Platform admin only

## Read-Only Functions

### get-project-details
Retrieves complete information for a specific project.

**Parameters:**
- project-id (uint): Target project identifier

**Returns:** Project data map or none

### get-contribution-info
Retrieves a contributor's investment details for a project.

**Parameters:**
- project-id (uint): Target project identifier
- contributor (principal): Contributor's wallet address

**Returns:** Contribution data map or none

### get-contributor-stats
Retrieves aggregate statistics for a contributor.

**Parameters:**
- contributor (principal): Contributor's wallet address

**Returns:** Statistics map or none

### get-milestone-details
Retrieves information about a specific milestone.

**Parameters:**
- project-id (uint): Target project identifier
- milestone-id (uint): Target milestone identifier

**Returns:** Milestone data map or none

### get-vote-info
Retrieves voting record for a contributor.

**Parameters:**
- project-id (uint): Target project identifier
- voter (principal): Voter's wallet address

**Returns:** Vote data map or none

### get-platform-stats
Retrieves comprehensive platform statistics.

**Returns:** Statistics map containing:
- total-projects: Total projects created
- total-raised: Total funds raised across all projects
- completed-projects: Number of completed projects
- next-id: Next available project ID

### is-funding-active
Checks if a project is currently accepting contributions.

**Parameters:**
- project-id (uint): Target project identifier

**Returns:** Boolean indicating funding status

### get-funding-percentage
Calculates the percentage of funding goal achieved.

**Parameters:**
- project-id (uint): Target project identifier

**Returns:** Percentage value (0-100+)

## Data Storage

### Maps

**art-projects:** Core project information and status
**project-contributions:** Individual contribution records
**contributor-stats:** Lifetime contribution statistics
**project-milestones:** Milestone definitions and completion tracking
**project-votes:** Governance vote records
**platform-settings:** Configurable platform parameters

### Data Variables

**total-projects-created:** Counter for all projects
**total-funds-raised:** Aggregate funding across platform
**total-projects-completed:** Successfully finished projects
**next-project-id:** Auto-incrementing project identifier

## Usage Examples

### Creating a Project

```clarity
(contract-call? .art-crowdfunding create-art-project
    "Community Mural"
    u"A vibrant mural celebrating local culture and history"
    "Downtown Square"
    u50000000  ;; 50 STX
    u10000     ;; Completion deadline
    u5         ;; 5 milestones
)
```

### Contributing to a Project

```clarity
(contract-call? .art-crowdfunding contribute-to-project
    u1         ;; Project ID
    u5000000   ;; 5 STX
)
```

### Completing a Milestone

```clarity
(contract-call? .art-crowdfunding complete-milestone
    u1  ;; Project ID
    u1  ;; Milestone ID
)
```

### Requesting a Refund

```clarity
(contract-call? .art-crowdfunding request-refund
    u1  ;; Project ID
)
```