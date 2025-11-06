;; VortexQuest Smart Contract
;; Dimensional portals where reality shifters traverse quantum anomalies and harvest crystalline STX fragments

;; ===========================================
;; VORTEX CONSTANTS
;; ===========================================

(define-constant prime-shifter tx-sender)
(define-constant err-shifter-only (err u100))
(define-constant err-portal-not-found (err u101))
(define-constant err-already-shifted (err u102))
(define-constant err-portal-expired (err u103))
(define-constant err-insufficient-quantum (err u104))
(define-constant err-portal-not-collapsed (err u105))
(define-constant err-invalid-portal (err u106))
(define-constant err-no-fragments-to-extract (err u107))
;; Constants for additional vortex errors
(define-constant err-invalid-anomaly (err u400))
(define-constant err-invalid-frequency (err u401))
(define-constant err-invalid-rift-time (err u402))
(define-constant err-empty-frequency (err u403))
(define-constant err-already-collapsed (err u404))
(define-constant err-frequency-already-analyzed (err u405))
(define-constant err-invalid-quantum-cost (err u406))
(define-constant err-insufficient-vortex-core (err u407))

;; ===========================================
;; VORTEXQUEST VARIABLES
;; ===========================================

(define-data-var next-portal-id uint u1)
(define-data-var quantum-cost uint u1000000) ;; 1 STX quantum cost in microSTX
(define-data-var vortex-core uint u0)

;; ===========================================
;; VORTEXQUEST MAPS
;; ===========================================

(define-map dimensional-portals 
  { portal-id: uint }
  {
    quantum-anomaly: (string-ascii 200),
    resonant-frequency: (string-ascii 100),
    portal-guardian: principal,
    opening-block: uint,
    collapse-block: uint,
    fragment-matrix: uint,
    active-shifters: uint,
    attuned-travelers: uint,
    is-collapsed: bool,
    is-stabilized: bool
  }
)

(define-map shifter-frequencies
  { portal-id: uint, shifter: principal }
  { 
    frequency-pattern: (string-ascii 100),
    shifted-at: uint,
    is-attuned: (optional bool),
    fragments-extracted: bool
  }
)

(define-map vortex-legends
  { portal-id: uint }
  { 
    travelers: (list 100 principal),
    fragments-per-traveler: uint
  }
)

(define-map reality-shifters
  { shifter: principal }
  {
    portals-attempted: uint,
    portals-attuned: uint,
    total-fragments: uint,
    resonance-chain: uint,
    maximum-resonance: uint
  }
)

;; ===========================================
;; VORTEXQUEST READ-ONLY FUNCTIONS
;; ===========================================

(define-read-only (get-dimensional-portal (portal-id uint))
  (map-get? dimensional-portals { portal-id: portal-id })
)

(define-read-only (get-portal-readings (portal-id uint))
  (match (get-dimensional-portal portal-id)
    portal-data (some {
      quantum-anomaly: (get quantum-anomaly portal-data),
      portal-guardian: (get portal-guardian portal-data),
      collapse-block: (get collapse-block portal-data),
      fragment-matrix: (get fragment-matrix portal-data),
      active-shifters: (get active-shifters portal-data),
      is-collapsed: (get is-collapsed portal-data)
    })
    none
  )
)

(define-read-only (get-shifter-frequency (portal-id uint) (shifter principal))
  (map-get? shifter-frequencies { portal-id: portal-id, shifter: shifter })
)

(define-read-only (get-vortex-legends (portal-id uint))
  (map-get? vortex-legends { portal-id: portal-id })
)

(define-read-only (get-reality-shifter (shifter principal))
  (default-to 
    { portals-attempted: u0, portals-attuned: u0, total-fragments: u0, resonance-chain: u0, maximum-resonance: u0 }
    (map-get? reality-shifters { shifter: shifter })
  )
)

(define-read-only (get-current-portal-id)
  (- (var-get next-portal-id) u1)
)

(define-read-only (get-next-portal-id)
  (var-get next-portal-id)
)

(define-read-only (get-quantum-cost)
  (var-get quantum-cost)
)

(define-read-only (get-vortex-core)
  (stx-get-balance (as-contract tx-sender))
)

(define-read-only (is-portal-active (portal-id uint))
  (match (get-dimensional-portal portal-id)
    portal-data (and 
      (>= block-height (get opening-block portal-data))
      (< block-height (get collapse-block portal-data))
      (not (get is-collapsed portal-data))
    )
    false
  )
)

(define-read-only (can-extract-fragments (portal-id uint) (shifter principal))
  (match (get-shifter-frequency portal-id shifter)
    frequency-data (and
      (is-some (get is-attuned frequency-data))
      (is-eq (unwrap-panic (get is-attuned frequency-data)) true)
      (not (get fragments-extracted frequency-data))
    )
    false
  )
)

;; ===========================================
;; VORTEXQUEST PRIVATE FUNCTIONS
;; ===========================================

(define-private (update-reality-shifter (shifter principal) (attuned bool) (fragments uint))
  (let ((current-record (get-reality-shifter shifter)))
    (let ((new-chain (if attuned (+ (get resonance-chain current-record) u1) u0)))
      (map-set reality-shifters
        { shifter: shifter }
        {
          portals-attempted: (+ (get portals-attempted current-record) u1),
          portals-attuned: (if attuned (+ (get portals-attuned current-record) u1) (get portals-attuned current-record)),
          total-fragments: (+ (get total-fragments current-record) fragments),
          resonance-chain: new-chain,
          maximum-resonance: (if (> new-chain (get maximum-resonance current-record)) 
                         new-chain 
                         (get maximum-resonance current-record))
        }
      )
    )
  )
)

(define-private (calculate-vortex-legends (portal-id uint))
  (match (get-dimensional-portal portal-id)
    portal-data (begin
      (map-set dimensional-portals
        { portal-id: portal-id }
        (merge portal-data { is-stabilized: true })
      )
      true
    )
    false
  )
)

(define-private (frequency-matches (freq1 (string-ascii 100)) (freq2 (string-ascii 100)))
  (is-eq freq1 freq2)
)

;; ===========================================
;; VORTEXQUEST PUBLIC FUNCTIONS
;; ===========================================

(define-public (open-dimensional-portal (quantum-anomaly (string-ascii 200)) (resonant-frequency (string-ascii 100)) (rift-duration-blocks uint))
  (let ((portal-id (var-get next-portal-id)))
    (asserts! (> rift-duration-blocks u0) err-invalid-rift-time)
    (asserts! (> (len quantum-anomaly) u0) err-invalid-anomaly)
    (asserts! (> (len resonant-frequency) u0) err-invalid-frequency)
    
    ;; Portal guardian pays initial quantum
    (try! (stx-transfer? (var-get quantum-cost) tx-sender (as-contract tx-sender)))
    
    ;; Open the dimensional portal
    (map-set dimensional-portals
      { portal-id: portal-id }
      {
        quantum-anomaly: quantum-anomaly,
        resonant-frequency: resonant-frequency,
        portal-guardian: tx-sender,
        opening-block: block-height,
        collapse-block: (+ block-height rift-duration-blocks),
        fragment-matrix: (var-get quantum-cost),
        active-shifters: u0,
        attuned-travelers: u0,
        is-collapsed: false,
        is-stabilized: false
      }
    )
    
    ;; Increment portal counter
    (var-set next-portal-id (+ portal-id u1))
    
    (ok portal-id)
  )
)

(define-public (traverse-vortex-rift (portal-id uint) (frequency-pattern (string-ascii 100)))
  (let ((portal-data (unwrap! (get-dimensional-portal portal-id) err-portal-not-found)))
    ;; Validate portal is active
    (asserts! (is-portal-active portal-id) err-portal-expired)
    (asserts! (is-none (get-shifter-frequency portal-id tx-sender)) err-already-shifted)
    (asserts! (> (len frequency-pattern) u0) err-empty-frequency)
    
    ;; Shifter pays quantum cost
    (try! (stx-transfer? (var-get quantum-cost) tx-sender (as-contract tx-sender)))
    
    ;; Update portal fragment matrix and shifter count
    (map-set dimensional-portals
      { portal-id: portal-id }
      (merge portal-data { 
        fragment-matrix: (+ (get fragment-matrix portal-data) (var-get quantum-cost)),
        active-shifters: (+ (get active-shifters portal-data) u1)
      })
    )
    
    ;; Record shifter's frequency
    (map-set shifter-frequencies
      { portal-id: portal-id, shifter: tx-sender }
      { 
        frequency-pattern: frequency-pattern, 
        shifted-at: block-height,
        is-attuned: none,
        fragments-extracted: false
      }
    )
    
    (ok true)
  )
)

(define-public (collapse-dimensional-portal (portal-id uint))
  (let ((portal-data (unwrap! (get-dimensional-portal portal-id) err-portal-not-found)))
    (asserts! (>= block-height (get collapse-block portal-data)) err-portal-not-collapsed)
    (asserts! (not (get is-collapsed portal-data)) err-portal-expired)
    
    ;; Mark dimensional portal as collapsed
    (map-set dimensional-portals
      { portal-id: portal-id }
      (merge portal-data { is-collapsed: true })
    )
    
    ;; Calculate vortex legends
    (calculate-vortex-legends portal-id)
    
    (ok true)
  )
)

(define-public (stabilize-dimensional-portal (portal-id uint))
  (let ((portal-data (unwrap! (get-dimensional-portal portal-id) err-portal-not-found)))
    (asserts! (get is-collapsed portal-data) err-portal-not-collapsed)
    (asserts! (not (get is-stabilized portal-data)) err-already-collapsed)
    
    (map-set dimensional-portals
      { portal-id: portal-id }
      (merge portal-data { is-stabilized: true })
    )
    
    (ok true)
  )
)

(define-public (analyze-resonance (portal-id uint) (shifter principal))
  (let (
    (portal-data (unwrap! (get-dimensional-portal portal-id) err-portal-not-found))
    (frequency-data (unwrap! (get-shifter-frequency portal-id shifter) err-portal-not-found))
  )
    (asserts! (get is-collapsed portal-data) err-portal-not-collapsed)
    (asserts! (is-none (get is-attuned frequency-data)) err-frequency-already-analyzed)
    
    ;; Analyze if frequency is attuned
    (let ((is-attuned (frequency-matches (get frequency-pattern frequency-data) (get resonant-frequency portal-data))))
      ;; Update frequency record with attunement status
      (map-set shifter-frequencies
        { portal-id: portal-id, shifter: shifter }
        (merge frequency-data { is-attuned: (some is-attuned) })
      )
      
      ;; Update reality shifter record
      (update-reality-shifter shifter is-attuned u0)
      
      (ok is-attuned)
    )
  )
)

(define-public (extract-quantum-fragments (portal-id uint))
  (let (
    (portal-data (unwrap! (get-dimensional-portal portal-id) err-portal-not-found))
    (frequency-data (unwrap! (get-shifter-frequency portal-id tx-sender) err-portal-not-found))
  )
    (asserts! (get is-stabilized portal-data) err-portal-not-collapsed)
    (asserts! (can-extract-fragments portal-id tx-sender) err-no-fragments-to-extract)
    
    ;; Calculate fragment amount
    (let (
      (total-fragments (get fragment-matrix portal-data))
      (shifters (get active-shifters portal-data))
      (fragment-amount (if (> shifters u0) (/ total-fragments u2) u0))
    )
      
      ;; Transfer fragments to attuned traveler
      (try! (as-contract (stx-transfer? fragment-amount tx-sender tx-sender)))
      
      ;; Mark fragments as extracted
      (map-set shifter-frequencies
        { portal-id: portal-id, shifter: tx-sender }
        (merge frequency-data { fragments-extracted: true })
      )
      
      ;; Update reality shifter record with fragments
      (let ((current-record (get-reality-shifter tx-sender)))
        (map-set reality-shifters
          { shifter: tx-sender }
          (merge current-record { 
            total-fragments: (+ (get total-fragments current-record) fragment-amount) 
          })
        )
      )
      
      (ok fragment-amount)
    )
  )
)

;; ===========================================
;; VORTEXQUEST SHIFTER FUNCTIONS
;; ===========================================

(define-public (set-vortex-quantum-cost (new-cost uint))
  (begin
    (asserts! (is-eq tx-sender prime-shifter) err-shifter-only)
    (asserts! (> new-cost u0) err-invalid-quantum-cost)
    (var-set quantum-cost new-cost)
    (ok true)
  )
)

(define-public (emergency-collapse-portal (portal-id uint))
  (begin
    (asserts! (is-eq tx-sender prime-shifter) err-shifter-only)
    (asserts! (> portal-id u0) err-invalid-portal)
    (asserts! (< portal-id (var-get next-portal-id)) err-portal-not-found)
    (let ((portal-data (unwrap! (get-dimensional-portal portal-id) err-portal-not-found)))
      (begin
        (map-set dimensional-portals
          { portal-id: portal-id }
          (merge portal-data { is-collapsed: true, is-stabilized: true })
        )
        (ok true)
      )
    )
  )
)

(define-public (withdraw-vortex-core (amount uint))
  (begin
    (asserts! (is-eq tx-sender prime-shifter) err-shifter-only)
    (let ((current-core (stx-get-balance (as-contract tx-sender))))
      (asserts! (<= amount current-core) err-insufficient-vortex-core)
      (try! (as-contract (stx-transfer? amount tx-sender prime-shifter)))
      (ok amount)
    )
  )
)