(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-SCHOLARSHIP-EXISTS (err u101))
(define-constant ERR-SCHOLARSHIP-NOT-FOUND (err u102))
(define-constant ERR-MILESTONE-NOT-FOUND (err u103))
(define-constant ERR-MILESTONE-ALREADY-COMPLETED (err u104))
(define-constant ERR-INSUFFICIENT-FUNDS (err u105))
(define-constant ERR-INVALID-MILESTONE (err u106))
(define-constant ERR-TIME-LOCKED (err u107))
(define-constant ERR-NOT-STUDENT (err u108))

(define-data-var scholarship-counter uint u0)

(define-map scholarships
  uint
  {
    student: principal,
    provider: principal,
    total-amount: uint,
    disbursed-amount: uint,
    created-block: uint,
    active: bool
  }
)

(define-map milestones
  { scholarship-id: uint, milestone-id: uint }
  {
    description: (string-ascii 100),
    required-amount: uint,
    time-lock-blocks: uint,
    completed: bool,
    completed-block: uint,
    verified: bool,
    disbursed: bool
  }
)

(define-map scholarship-funds uint uint)

(define-public (create-scholarship 
  (student principal)
  (total-amount uint)
  (milestone-descriptions (list 10 (string-ascii 100)))
  (milestone-amounts (list 10 uint))
  (time-locks (list 10 uint))
)
  (let
    (
      (scholarship-id (+ (var-get scholarship-counter) u1))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> total-amount u0) ERR-INSUFFICIENT-FUNDS)
    (asserts! (is-eq (len milestone-descriptions) (len milestone-amounts)) ERR-INVALID-MILESTONE)
    (asserts! (is-eq (len milestone-amounts) (len time-locks)) ERR-INVALID-MILESTONE)
    
    (try! (stx-transfer? total-amount tx-sender (as-contract tx-sender)))
    
    (map-set scholarships scholarship-id
      {
        student: student,
        provider: tx-sender,
        total-amount: total-amount,
        disbursed-amount: u0,
        created-block: current-block,
        active: true
      }
    )
    
    (map-set scholarship-funds scholarship-id total-amount)
    (var-set scholarship-counter scholarship-id)
    
    (fold create-milestone-helper 
      (map create-milestone-data milestone-descriptions milestone-amounts time-locks)
      { scholarship-id: scholarship-id, milestone-counter: u0 }
    )
    
    (ok scholarship-id)
  )
)

(define-private (create-milestone-data 
  (desc (string-ascii 100))
  (amount uint)
  (time-lock uint)
)
  { description: desc, amount: amount, time-lock: time-lock }
)

(define-private (create-milestone-helper
  (milestone-data { description: (string-ascii 100), amount: uint, time-lock: uint })
  (acc { scholarship-id: uint, milestone-counter: uint })
)
  (let
    (
      (milestone-id (+ (get milestone-counter acc) u1))
      (scholarship-id (get scholarship-id acc))
    )
    (map-set milestones 
      { scholarship-id: scholarship-id, milestone-id: milestone-id }
      {
        description: (get description milestone-data),
        required-amount: (get amount milestone-data),
        time-lock-blocks: (get time-lock milestone-data),
        completed: false,
        completed-block: u0,
        verified: false,
        disbursed: false
      }
    )
    { scholarship-id: scholarship-id, milestone-counter: milestone-id }
  )
)

(define-public (submit-milestone-completion
  (scholarship-id uint)
  (milestone-id uint)
)
  (let
    (
      (scholarship (unwrap! (map-get? scholarships scholarship-id) ERR-SCHOLARSHIP-NOT-FOUND))
      (milestone (unwrap! (map-get? milestones { scholarship-id: scholarship-id, milestone-id: milestone-id }) ERR-MILESTONE-NOT-FOUND))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq tx-sender (get student scholarship)) ERR-NOT-STUDENT)
    (asserts! (get active scholarship) ERR-SCHOLARSHIP-NOT-FOUND)
    (asserts! (not (get completed milestone)) ERR-MILESTONE-ALREADY-COMPLETED)
    
    (map-set milestones 
      { scholarship-id: scholarship-id, milestone-id: milestone-id }
      (merge milestone {
        completed: true,
        completed-block: current-block
      })
    )
    
    (ok true)
  )
)

(define-public (verify-milestone
  (scholarship-id uint)
  (milestone-id uint)
)
  (let
    (
      (scholarship (unwrap! (map-get? scholarships scholarship-id) ERR-SCHOLARSHIP-NOT-FOUND))
      (milestone (unwrap! (map-get? milestones { scholarship-id: scholarship-id, milestone-id: milestone-id }) ERR-MILESTONE-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get provider scholarship)) ERR-NOT-AUTHORIZED)
    (asserts! (get completed milestone) ERR-MILESTONE-NOT-FOUND)
    (asserts! (not (get verified milestone)) ERR-MILESTONE-ALREADY-COMPLETED)
    
    (map-set milestones 
      { scholarship-id: scholarship-id, milestone-id: milestone-id }
      (merge milestone { verified: true })
    )
    
    (ok true)
  )
)

(define-public (disburse-funds
  (scholarship-id uint)
  (milestone-id uint)
)
  (let
    (
      (scholarship (unwrap! (map-get? scholarships scholarship-id) ERR-SCHOLARSHIP-NOT-FOUND))
      (milestone (unwrap! (map-get? milestones { scholarship-id: scholarship-id, milestone-id: milestone-id }) ERR-MILESTONE-NOT-FOUND))
      (current-block stacks-block-height)
      (time-lock-met (>= current-block (+ (get completed-block milestone) (get time-lock-blocks milestone))))
    )
    (asserts! (get active scholarship) ERR-SCHOLARSHIP-NOT-FOUND)
    (asserts! (get completed milestone) ERR-MILESTONE-NOT-FOUND)
    (asserts! (get verified milestone) ERR-NOT-AUTHORIZED)
    (asserts! (not (get disbursed milestone)) ERR-MILESTONE-ALREADY-COMPLETED)
    (asserts! time-lock-met ERR-TIME-LOCKED)
    
    (try! (as-contract (stx-transfer? (get required-amount milestone) tx-sender (get student scholarship))))
    
    (map-set milestones 
      { scholarship-id: scholarship-id, milestone-id: milestone-id }
      (merge milestone { disbursed: true })
    )
    
    (map-set scholarships scholarship-id
      (merge scholarship {
        disbursed-amount: (+ (get disbursed-amount scholarship) (get required-amount milestone))
      })
    )
    
    (ok true)
  )
)

(define-read-only (get-scholarship (scholarship-id uint))
  (map-get? scholarships scholarship-id)
)

(define-read-only (get-milestone (scholarship-id uint) (milestone-id uint))
  (map-get? milestones { scholarship-id: scholarship-id, milestone-id: milestone-id })
)

(define-read-only (get-scholarship-balance (scholarship-id uint))
  (map-get? scholarship-funds scholarship-id)
)

(define-read-only (check-disbursement-eligibility
  (scholarship-id uint)
  (milestone-id uint)
)
  (match (get-milestone scholarship-id milestone-id)
    milestone (let
      (
        (current-block stacks-block-height)
        (time-lock-met (>= current-block (+ (get completed-block milestone) (get time-lock-blocks milestone))))
      )
      {
        completed: (get completed milestone),
        verified: (get verified milestone),
        disbursed: (get disbursed milestone),
        time-lock-met: time-lock-met,
        eligible: (and (get completed milestone) (get verified milestone) (not (get disbursed milestone)) time-lock-met)
      }
    )
    { completed: false, verified: false, disbursed: false, time-lock-met: false, eligible: false }
  )
)
