;; title: artlink-core
;; version: 1.0.0
;; summary: Blockchain Art Collaboration Suite - Shared NFT creation workflow
;; description: ArtLink enables artists to collaboratively create and manage NFT artworks
;;              with contribution tracking, revenue distribution, and shared ownership

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-params (err u104))
(define-constant err-project-not-active (err u105))
(define-constant err-project-finalized (err u106))
(define-constant err-insufficient-balance (err u107))
(define-constant err-transfer-failed (err u108))
(define-constant err-invalid-percentage (err u109))
(define-constant err-not-collaborator (err u110))
(define-constant err-contribution-not-found (err u111))
(define-constant err-already-approved (err u112))
(define-constant err-nft-already-minted (err u113))

;; Project status constants
(define-constant status-draft u1)
(define-constant status-active u2)
(define-constant status-completed u3)
(define-constant status-finalized u4)
(define-constant status-cancelled u5)

;; Data Variables
(define-data-var project-nonce uint u0)
(define-data-var contribution-nonce uint u0)
(define-data-var nft-nonce uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% fee (250 basis points)

;; Data Maps

;; Art project registry
(define-map projects
  { project-id: uint }
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-utf8 500),
    artwork-uri: (string-ascii 256),
    status: uint,
    created-at: uint,
    finalized-at: (optional uint),
    total-collaborators: uint,
    approval-count: uint,
    required-approvals: uint,
    nft-minted: bool,
    nft-id: (optional uint)
  }
)

;; Collaborator registry per project
(define-map collaborators
  { project-id: uint, collaborator: principal }
  {
    contribution-percentage: uint,
    joined-at: uint,
    has-approved: bool,
    total-contributions: uint,
    earnings: uint
  }
)

;; Contribution tracking
(define-map contributions
  { contribution-id: uint }
  {
    project-id: uint,
    contributor: principal,
    contribution-type: (string-ascii 50),
    description: (string-utf8 300),
    submitted-at: uint,
    approved: bool,
    approved-by: (optional principal),
    approved-at: (optional uint)
  }
)

;; NFT ownership tracking
(define-map nft-ownership
  { nft-id: uint }
  {
    project-id: uint,
    owner: principal,
    minted-at: uint,
    sale-price: uint,
    revenue-distributed: bool
  }
)

;; Project collaborator list (for iteration)
(define-map project-collaborator-list
  { project-id: uint, index: uint }
  { collaborator: principal }
)

;; Contribution list per project
(define-map project-contributions
  { project-id: uint, contribution-index: uint }
  { contribution-id: uint }
)

;; Revenue tracking
(define-map revenue-pools
  { project-id: uint }
  {
    total-revenue: uint,
    distributed-amount: uint,
    pending-distribution: uint
  }
)

;; Public Functions

;; Create a new collaborative art project
(define-public (create-project (title (string-ascii 100)) (description (string-utf8 500)) (artwork-uri (string-ascii 256)))
  (let
    (
      (project-id (+ (var-get project-nonce) u1))
      (current-height stacks-block-height)
    )
    (asserts! (> (len title) u0) err-invalid-params)
    (asserts! (> (len description) u0) err-invalid-params)
    
    ;; Create project
    (map-set projects
      { project-id: project-id }
      {
        creator: tx-sender,
        title: title,
        description: description,
        artwork-uri: artwork-uri,
        status: status-draft,
        created-at: current-height,
        finalized-at: none,
        total-collaborators: u1,
        approval-count: u0,
        required-approvals: u1,
        nft-minted: false,
        nft-id: none
      }
    )
    
    ;; Add creator as first collaborator with 100% initially
    (map-set collaborators
      { project-id: project-id, collaborator: tx-sender }
      {
        contribution-percentage: u10000, ;; 100% in basis points
        joined-at: current-height,
        has-approved: false,
        total-contributions: u0,
        earnings: u0
      }
    )
    
    ;; Add to collaborator list
    (map-set project-collaborator-list
      { project-id: project-id, index: u0 }
      { collaborator: tx-sender }
    )
    
    ;; Initialize revenue pool
    (map-set revenue-pools
      { project-id: project-id }
      {
        total-revenue: u0,
        distributed-amount: u0,
        pending-distribution: u0
      }
    )
    
    (var-set project-nonce project-id)
    (ok project-id)
  )
)

;; Add collaborator to existing project
(define-public (add-collaborator (project-id uint) (collaborator principal) (percentage uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (caller-collab (unwrap! (map-get? collaborators { project-id: project-id, collaborator: tx-sender }) err-unauthorized))
      (current-height stacks-block-height)
    )
    ;; Verify caller is project creator
    (asserts! (is-eq tx-sender (get creator project)) err-unauthorized)
    ;; Verify project is not finalized
    (asserts! (< (get status project) status-finalized) err-project-finalized)
    ;; Verify percentage is valid (1-10000 basis points)
    (asserts! (and (> percentage u0) (<= percentage u10000)) err-invalid-percentage)
    ;; Verify collaborator doesn't already exist
    (asserts! (is-none (map-get? collaborators { project-id: project-id, collaborator: collaborator })) err-already-exists)
    
    ;; Add new collaborator
    (map-set collaborators
      { project-id: project-id, collaborator: collaborator }
      {
        contribution-percentage: percentage,
        joined-at: current-height,
        has-approved: false,
        total-contributions: u0,
        earnings: u0
      }
    )
    
    ;; Add to collaborator list
    (map-set project-collaborator-list
      { project-id: project-id, index: (get total-collaborators project) }
      { collaborator: collaborator }
    )
    
    ;; Update project
    (map-set projects
      { project-id: project-id }
      (merge project {
        total-collaborators: (+ (get total-collaborators project) u1),
        required-approvals: (+ (get required-approvals project) u1)
      })
    )
    
    (ok true)
  )
)

;; Submit contribution to project
(define-public (submit-contribution 
    (project-id uint) 
    (contribution-type (string-ascii 50)) 
    (description (string-utf8 300))
  )
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (collaborator-data (unwrap! (map-get? collaborators { project-id: project-id, collaborator: tx-sender }) err-not-collaborator))
      (contribution-id (+ (var-get contribution-nonce) u1))
      (current-height stacks-block-height)
    )
    ;; Verify project is active or draft
    (asserts! (or (is-eq (get status project) status-draft) (is-eq (get status project) status-active)) err-project-not-active)
    ;; Verify contribution type and description are valid
    (asserts! (> (len contribution-type) u0) err-invalid-params)
    (asserts! (> (len description) u0) err-invalid-params)
    
    ;; Create contribution record
    (map-set contributions
      { contribution-id: contribution-id }
      {
        project-id: project-id,
        contributor: tx-sender,
        contribution-type: contribution-type,
        description: description,
        submitted-at: current-height,
        approved: false,
        approved-by: none,
        approved-at: none
      }
    )
    
    ;; Add to project contributions list
    (map-set project-contributions
      { project-id: project-id, contribution-index: (get total-contributions collaborator-data) }
      { contribution-id: contribution-id }
    )
    
    ;; Update collaborator contribution count
    (map-set collaborators
      { project-id: project-id, collaborator: tx-sender }
      (merge collaborator-data {
        total-contributions: (+ (get total-contributions collaborator-data) u1)
      })
    )
    
    (var-set contribution-nonce contribution-id)
    (ok contribution-id)
  )
)

;; Approve contribution (by project creator or other collaborators)
(define-public (approve-contribution (contribution-id uint))
  (let
    (
      (contribution (unwrap! (map-get? contributions { contribution-id: contribution-id }) err-contribution-not-found))
      (project-id (get project-id contribution))
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (approver-collab (unwrap! (map-get? collaborators { project-id: project-id, collaborator: tx-sender }) err-not-collaborator))
      (current-height stacks-block-height)
    )
    ;; Verify contribution not already approved
    (asserts! (not (get approved contribution)) err-already-approved)
    ;; Verify approver is project creator
    (asserts! (is-eq tx-sender (get creator project)) err-unauthorized)
    
    ;; Mark contribution as approved
    (map-set contributions
      { contribution-id: contribution-id }
      (merge contribution {
        approved: true,
        approved-by: (some tx-sender),
        approved-at: (some current-height)
      })
    )
    
    (ok true)
  )
)

;; Approve project for finalization (by collaborator)
(define-public (approve-project (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (collaborator-data (unwrap! (map-get? collaborators { project-id: project-id, collaborator: tx-sender }) err-not-collaborator))
    )
    ;; Verify project is active
    (asserts! (is-eq (get status project) status-active) err-project-not-active)
    ;; Verify collaborator hasn't already approved
    (asserts! (not (get has-approved collaborator-data)) err-already-approved)
    
    ;; Mark collaborator as approved
    (map-set collaborators
      { project-id: project-id, collaborator: tx-sender }
      (merge collaborator-data { has-approved: true })
    )
    
    ;; Update project approval count
    (map-set projects
      { project-id: project-id }
      (merge project {
        approval-count: (+ (get approval-count project) u1)
      })
    )
    
    (ok true)
  )
)

;; Activate project (move from draft to active)
(define-public (activate-project (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    ;; Verify caller is project creator
    (asserts! (is-eq tx-sender (get creator project)) err-unauthorized)
    ;; Verify project is in draft status
    (asserts! (is-eq (get status project) status-draft) err-invalid-params)
    
    ;; Update project status
    (map-set projects
      { project-id: project-id }
      (merge project { status: status-active })
    )
    
    (ok true)
  )
)

;; Finalize project (mark as completed)
(define-public (finalize-project (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (current-height stacks-block-height)
    )
    ;; Verify caller is project creator
    (asserts! (is-eq tx-sender (get creator project)) err-unauthorized)
    ;; Verify project is active
    (asserts! (is-eq (get status project) status-active) err-project-not-active)
    ;; Verify all collaborators have approved
    (asserts! (is-eq (get approval-count project) (get required-approvals project)) err-unauthorized)
    
    ;; Update project status
    (map-set projects
      { project-id: project-id }
      (merge project {
        status: status-finalized,
        finalized-at: (some current-height)
      })
    )
    
    (ok true)
  )
)

;; Mint collaborative NFT
(define-public (mint-collaborative-nft (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (nft-id (+ (var-get nft-nonce) u1))
      (current-height stacks-block-height)
    )
    ;; Verify caller is project creator
    (asserts! (is-eq tx-sender (get creator project)) err-unauthorized)
    ;; Verify project is finalized
    (asserts! (is-eq (get status project) status-finalized) err-project-not-active)
    ;; Verify NFT not already minted
    (asserts! (not (get nft-minted project)) err-nft-already-minted)
    
    ;; Create NFT record
    (map-set nft-ownership
      { nft-id: nft-id }
      {
        project-id: project-id,
        owner: (get creator project),
        minted-at: current-height,
        sale-price: u0,
        revenue-distributed: false
      }
    )
    
    ;; Update project
    (map-set projects
      { project-id: project-id }
      (merge project {
        nft-minted: true,
        nft-id: (some nft-id)
      })
    )
    
    (var-set nft-nonce nft-id)
    (ok nft-id)
  )
)

;; Record NFT sale and add to revenue pool
(define-public (record-sale (nft-id uint) (sale-price uint))
  (let
    (
      (nft (unwrap! (map-get? nft-ownership { nft-id: nft-id }) err-not-found))
      (project-id (get project-id nft))
      (revenue-pool (unwrap! (map-get? revenue-pools { project-id: project-id }) err-not-found))
    )
    ;; Verify caller is NFT owner
    (asserts! (is-eq tx-sender (get owner nft)) err-unauthorized)
    ;; Verify sale price is positive
    (asserts! (> sale-price u0) err-invalid-params)
    
    ;; Update NFT record
    (map-set nft-ownership
      { nft-id: nft-id }
      (merge nft { sale-price: sale-price })
    )
    
    ;; Update revenue pool
    (map-set revenue-pools
      { project-id: project-id }
      {
        total-revenue: (+ (get total-revenue revenue-pool) sale-price),
        distributed-amount: (get distributed-amount revenue-pool),
        pending-distribution: (+ (get pending-distribution revenue-pool) sale-price)
      }
    )
    
    (ok true)
  )
)

;; Distribute revenue to collaborators
(define-public (distribute-revenue (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (revenue-pool (unwrap! (map-get? revenue-pools { project-id: project-id }) err-not-found))
      (pending-amount (get pending-distribution revenue-pool))
    )
    ;; Verify project is finalized
    (asserts! (is-eq (get status project) status-finalized) err-project-not-active)
    ;; Verify there's revenue to distribute
    (asserts! (> pending-amount u0) err-insufficient-balance)
    
    ;; Calculate platform fee
    (let
      (
        (platform-fee (/ (* pending-amount (var-get platform-fee-percentage)) u10000))
        (distributable-amount (- pending-amount platform-fee))
      )
      ;; Update revenue pool
      (map-set revenue-pools
        { project-id: project-id }
        {
          total-revenue: (get total-revenue revenue-pool),
          distributed-amount: (+ (get distributed-amount revenue-pool) pending-amount),
          pending-distribution: u0
        }
      )
      
      (ok distributable-amount)
    )
  )
)

;; Withdraw earnings (collaborator claims their share)
(define-public (withdraw-earnings (project-id uint) (amount uint))
  (let
    (
      (collaborator-data (unwrap! (map-get? collaborators { project-id: project-id, collaborator: tx-sender }) err-not-collaborator))
    )
    ;; Verify collaborator has earnings
    (asserts! (>= (get earnings collaborator-data) amount) err-insufficient-balance)
    ;; Verify amount is positive
    (asserts! (> amount u0) err-invalid-params)
    
    ;; Update collaborator earnings
    (map-set collaborators
      { project-id: project-id, collaborator: tx-sender }
      (merge collaborator-data {
        earnings: (- (get earnings collaborator-data) amount)
      })
    )
    
    ;; Transfer STX to collaborator
    (match (stx-transfer? amount (as-contract tx-sender) tx-sender)
      success (ok true)
      error err-transfer-failed
    )
  )
)

;; Update project metadata
(define-public (update-project-metadata 
    (project-id uint) 
    (title (string-ascii 100)) 
    (description (string-utf8 500)) 
    (artwork-uri (string-ascii 256))
  )
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    ;; Verify caller is project creator
    (asserts! (is-eq tx-sender (get creator project)) err-unauthorized)
    ;; Verify project is not finalized
    (asserts! (< (get status project) status-finalized) err-project-finalized)
    
    ;; Update project
    (map-set projects
      { project-id: project-id }
      (merge project {
        title: title,
        description: description,
        artwork-uri: artwork-uri
      })
    )
    
    (ok true)
  )
)

;; Read-Only Functions

;; Get project details
(define-read-only (get-project-details (project-id uint))
  (map-get? projects { project-id: project-id })
)

;; Get collaborator details
(define-read-only (get-collaborator-info (project-id uint) (collaborator principal))
  (map-get? collaborators { project-id: project-id, collaborator: collaborator })
)

;; Check if address is collaborator
(define-read-only (is-collaborator (project-id uint) (address principal))
  (is-some (map-get? collaborators { project-id: project-id, collaborator: address }))
)

;; Get contribution details
(define-read-only (get-contribution (contribution-id uint))
  (map-get? contributions { contribution-id: contribution-id })
)

;; Get NFT details
(define-read-only (get-nft-info (nft-id uint))
  (map-get? nft-ownership { nft-id: nft-id })
)

;; Get revenue pool info
(define-read-only (get-revenue-pool (project-id uint))
  (map-get? revenue-pools { project-id: project-id })
)

;; Calculate collaborator share
(define-read-only (calculate-share (project-id uint) (collaborator principal) (total-amount uint))
  (match (map-get? collaborators { project-id: project-id, collaborator: collaborator })
    collab-data (ok (/ (* total-amount (get contribution-percentage collab-data)) u10000))
    err-not-found
  )
)

;; Get project status
(define-read-only (get-project-status (project-id uint))
  (match (map-get? projects { project-id: project-id })
    project (ok (get status project))
    err-not-found
  )
)

;; Get total projects created
(define-read-only (get-total-projects)
  (ok (var-get project-nonce))
)

;; Get total contributions
(define-read-only (get-total-contributions)
  (ok (var-get contribution-nonce))
)

;; Get total NFTs minted
(define-read-only (get-total-nfts)
  (ok (var-get nft-nonce))
)

;; Get platform fee percentage
(define-read-only (get-platform-fee)
  (ok (var-get platform-fee-percentage))
)

;; Get collaborator from list
(define-read-only (get-project-collaborator (project-id uint) (index uint))
  (map-get? project-collaborator-list { project-id: project-id, index: index })
)

