;; Campaign Performance Tracker Contract
;; Track marketing campaign performance across channels, measure ROI and conversion rates,
;; analyze audience engagement, optimize ad spending, and provide comprehensive analytics

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-CAMPAIGN-NOT-FOUND (err u101))
(define-constant ERR-INVALID-PARAMETERS (err u102))
(define-constant ERR-INSUFFICIENT-BUDGET (err u103))
(define-constant ERR-CAMPAIGN-INACTIVE (err u104))
(define-constant ERR-INVALID-CHANNEL (err u105))
(define-constant ERR-METRIC-NOT-FOUND (err u106))

;; Campaign status constants
(define-constant CAMPAIGN-STATUS-ACTIVE u1)
(define-constant CAMPAIGN-STATUS-PAUSED u2)
(define-constant CAMPAIGN-STATUS-COMPLETED u3)
(define-constant CAMPAIGN-STATUS-CANCELLED u4)

;; Data Maps

;; Campaign details mapping
(define-map campaigns
  { campaign-id: uint }
  {
    creator: principal,
    name: (string-ascii 100),
    description: (string-ascii 500),
    total-budget: uint,
    spent-budget: uint,
    start-block: uint,
    end-block: uint,
    status: uint,
    target-audience: (string-ascii 200),
    channels: (list 10 (string-ascii 50)),
    created-at: uint
  }
)

;; Campaign performance metrics mapping
(define-map campaign-metrics
  { campaign-id: uint, channel: (string-ascii 50) }
  {
    impressions: uint,
    clicks: uint,
    conversions: uint,
    cost-per-click: uint,
    cost-per-conversion: uint,
    engagement-rate: uint,
    reach: uint,
    frequency: uint,
    last-updated: uint
  }
)

;; Campaign ROI tracking
(define-map campaign-roi
  { campaign-id: uint }
  {
    total-revenue: uint,
    total-cost: uint,
    roi-percentage: uint,
    profit: uint,
    break-even-point: uint,
    last-calculated: uint
  }
)

;; Budget allocation per channel
(define-map budget-allocation
  { campaign-id: uint, channel: (string-ascii 50) }
  {
    allocated-budget: uint,
    spent-amount: uint,
    performance-score: uint,
    optimization-factor: uint,
    last-optimized: uint
  }
)

;; Campaign authorization mapping
(define-map campaign-permissions
  { campaign-id: uint, user: principal }
  { permission-level: uint }
)

;; Data Variables
(define-data-var campaign-counter uint u0)
(define-data-var total-campaigns-created uint u0)
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee

;; Private Functions

;; Calculate click-through rate
(define-private (calculate-ctr (impressions uint) (clicks uint))
  (if (> impressions u0)
    (/ (* clicks u10000) impressions) ;; Multiply by 10000 for precision (basis points)
    u0
  )
)

;; Calculate conversion rate
(define-private (calculate-conversion-rate (clicks uint) (conversions uint))
  (if (> clicks u0)
    (/ (* conversions u10000) clicks) ;; Multiply by 10000 for precision (basis points)
    u0
  )
)

;; Calculate ROI percentage
(define-private (calculate-roi-percentage (revenue uint) (cost uint))
  (if (> cost u0)
    (/ (* (- revenue cost) u10000) cost) ;; ROI as basis points
    u0
  )
)

;; Validate campaign parameters
(define-private (validate-campaign-params (name (string-ascii 100)) (budget uint) (start-block uint) (end-block uint))
  (and
    (> (len name) u0)
    (> budget u0)
    (> end-block start-block)
    (>= start-block stacks-block-height)
  )
)

;; Check campaign authorization
(define-private (is-campaign-authorized (campaign-id uint) (user principal))
  (or
    (is-eq user CONTRACT-OWNER)
    (match (get creator (map-get? campaigns {campaign-id: campaign-id}))
      creator (is-eq creator user)
      false
    )
    (match (map-get? campaign-permissions {campaign-id: campaign-id, user: user})
      permission (>= (get permission-level permission) u1)
      false
    )
  )
)

;; Calculate performance score based on multiple metrics
(define-private (calculate-performance-score (metrics {impressions: uint, clicks: uint, conversions: uint, cost-per-click: uint, engagement-rate: uint}))
  (let (
    (ctr (calculate-ctr (get impressions metrics) (get clicks metrics)))
    (conversion-rate (calculate-conversion-rate (get clicks metrics) (get conversions metrics)))
    (engagement-score (get engagement-rate metrics))
  )
    ;; Weighted performance score (out of 10000 basis points)
    (+ (* ctr u3) (* conversion-rate u4) (* engagement-score u3))
  )
)

;; Public Functions

;; Create a new marketing campaign
(define-public (create-campaign 
  (name (string-ascii 100))
  (description (string-ascii 500))
  (budget uint)
  (start-block uint)
  (end-block uint)
  (target-audience (string-ascii 200))
  (channels (list 10 (string-ascii 50)))
)
  (let (
    (campaign-id (+ (var-get campaign-counter) u1))
  )
    (asserts! (validate-campaign-params name budget start-block end-block) ERR-INVALID-PARAMETERS)
    (asserts! (> (len channels) u0) ERR-INVALID-PARAMETERS)
    
    ;; Create campaign
    (map-set campaigns
      {campaign-id: campaign-id}
      {
        creator: tx-sender,
        name: name,
        description: description,
        total-budget: budget,
        spent-budget: u0,
        start-block: start-block,
        end-block: end-block,
        status: CAMPAIGN-STATUS-ACTIVE,
        target-audience: target-audience,
        channels: channels,
        created-at: stacks-block-height
      }
    )
    
    ;; Initialize ROI tracking
    (map-set campaign-roi
      {campaign-id: campaign-id}
      {
        total-revenue: u0,
        total-cost: u0,
        roi-percentage: u0,
        profit: u0,
        break-even-point: u0,
        last-calculated: stacks-block-height
      }
    )
    
    ;; Update counters
    (var-set campaign-counter campaign-id)
    (var-set total-campaigns-created (+ (var-get total-campaigns-created) u1))
    
    (print {event: "campaign-created", campaign-id: campaign-id, creator: tx-sender})
    (ok campaign-id)
  )
)

;; Update campaign performance metrics
(define-public (update-performance-metrics
  (campaign-id uint)
  (channel (string-ascii 50))
  (impressions uint)
  (clicks uint)
  (conversions uint)
  (cost-per-click uint)
  (engagement-rate uint)
  (reach uint)
  (frequency uint)
)
  (let (
    (campaign (unwrap! (map-get? campaigns {campaign-id: campaign-id}) ERR-CAMPAIGN-NOT-FOUND))
    (cost-per-conversion (if (> conversions u0) (/ (* clicks cost-per-click) conversions) u0))
  )
    (asserts! (is-campaign-authorized campaign-id tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status campaign) CAMPAIGN-STATUS-ACTIVE) ERR-CAMPAIGN-INACTIVE)
    
    ;; Update metrics
    (map-set campaign-metrics
      {campaign-id: campaign-id, channel: channel}
      {
        impressions: impressions,
        clicks: clicks,
        conversions: conversions,
        cost-per-click: cost-per-click,
        cost-per-conversion: cost-per-conversion,
        engagement-rate: engagement-rate,
        reach: reach,
        frequency: frequency,
        last-updated: stacks-block-height
      }
    )
    
    (print {event: "metrics-updated", campaign-id: campaign-id, channel: channel})
    (ok true)
  )
)

;; Calculate and update ROI for a campaign
(define-public (calculate-roi (campaign-id uint) (revenue uint))
  (let (
    (campaign (unwrap! (map-get? campaigns {campaign-id: campaign-id}) ERR-CAMPAIGN-NOT-FOUND))
    (total-cost (get spent-budget campaign))
    (profit (if (>= revenue total-cost) (- revenue total-cost) u0))
    (roi-percentage (calculate-roi-percentage revenue total-cost))
  )
    (asserts! (is-campaign-authorized campaign-id tx-sender) ERR-UNAUTHORIZED)
    
    ;; Update ROI data
    (map-set campaign-roi
      {campaign-id: campaign-id}
      {
        total-revenue: revenue,
        total-cost: total-cost,
        roi-percentage: roi-percentage,
        profit: profit,
        break-even-point: total-cost,
        last-calculated: stacks-block-height
      }
    )
    
    (print {event: "roi-calculated", campaign-id: campaign-id, roi-percentage: roi-percentage})
    (ok roi-percentage)
  )
)

;; Optimize budget allocation based on performance
(define-public (optimize-budget-allocation (campaign-id uint))
  (let (
    (campaign (unwrap! (map-get? campaigns {campaign-id: campaign-id}) ERR-CAMPAIGN-NOT-FOUND))
    (remaining-budget (- (get total-budget campaign) (get spent-budget campaign)))
  )
    (asserts! (is-campaign-authorized campaign-id tx-sender) ERR-UNAUTHORIZED)
    (asserts! (> remaining-budget u0) ERR-INSUFFICIENT-BUDGET)
    
    ;; This would iterate through channels and reallocate budget based on performance
    ;; Simplified version - in practice would analyze all channel performance
    
    (print {event: "budget-optimized", campaign-id: campaign-id})
    (ok remaining-budget)
  )
)

;; Update campaign status
(define-public (update-campaign-status (campaign-id uint) (new-status uint))
  (let (
    (campaign (unwrap! (map-get? campaigns {campaign-id: campaign-id}) ERR-CAMPAIGN-NOT-FOUND))
  )
    (asserts! (is-campaign-authorized campaign-id tx-sender) ERR-UNAUTHORIZED)
    (asserts! (<= new-status u4) ERR-INVALID-PARAMETERS)
    
    ;; Update campaign status
    (map-set campaigns
      {campaign-id: campaign-id}
      (merge campaign {status: new-status})
    )
    
    (print {event: "status-updated", campaign-id: campaign-id, new-status: new-status})
    (ok true)
  )
)

;; Grant campaign access to another user
(define-public (grant-campaign-access (campaign-id uint) (user principal) (permission-level uint))
  (let (
    (campaign (unwrap! (map-get? campaigns {campaign-id: campaign-id}) ERR-CAMPAIGN-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get creator campaign)) ERR-UNAUTHORIZED)
    (asserts! (<= permission-level u3) ERR-INVALID-PARAMETERS)
    
    (map-set campaign-permissions
      {campaign-id: campaign-id, user: user}
      {permission-level: permission-level}
    )
    
    (print {event: "access-granted", campaign-id: campaign-id, user: user})
    (ok true)
  )
)

;; Read-only functions

;; Get campaign details
(define-read-only (get-campaign (campaign-id uint))
  (map-get? campaigns {campaign-id: campaign-id})
)

;; Get campaign metrics for specific channel
(define-read-only (get-campaign-metrics (campaign-id uint) (channel (string-ascii 50)))
  (map-get? campaign-metrics {campaign-id: campaign-id, channel: channel})
)

;; Get campaign ROI data
(define-read-only (get-campaign-roi (campaign-id uint))
  (map-get? campaign-roi {campaign-id: campaign-id})
)

;; Get total number of campaigns
(define-read-only (get-total-campaigns)
  (var-get total-campaigns-created)
)

;; Get current campaign counter
(define-read-only (get-campaign-counter)
  (var-get campaign-counter)
)

;; Calculate campaign performance score
(define-read-only (get-performance-score (campaign-id uint) (channel (string-ascii 50)))
  (match (map-get? campaign-metrics {campaign-id: campaign-id, channel: channel})
    metrics (let (
      (simplified-metrics {
        impressions: (get impressions metrics),
        clicks: (get clicks metrics),
        conversions: (get conversions metrics),
        cost-per-click: (get cost-per-click metrics),
        engagement-rate: (get engagement-rate metrics)
      })
    )
      (ok (calculate-performance-score simplified-metrics))
    )
    ERR-METRIC-NOT-FOUND
  )
)

