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

(define-constant ERR-ACHIEVEMENT-EXISTS (err u109))
(define-constant BADGE-SPEED-DEMON u1)
(define-constant BADGE-PERFECT-STREAK u2)
(define-constant BADGE-EARLY-BIRD u3)

(define-constant ERR-CANNOT-CANCEL (err u110))
(define-constant ERR-ALREADY-CANCELLED (err u111))
(define-constant ERR-GRACE-PERIOD-ACTIVE (err u112))

(define-constant CANCELLATION-GRACE-PERIOD u144)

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


(define-map student-achievements
  { student: principal, scholarship-id: uint }
  {
    total-milestones: uint,
    completed-milestones: uint,
    perfect-completions: uint,
    current-streak: uint,
    best-streak: uint,
    average-completion-time: uint,
    badges: (list 10 uint)
  }
)

(define-map achievement-badges
  { student: principal, badge-id: uint }
  {
    earned-block: uint,
    scholarship-id: uint,
    badge-type: uint
  }
)

(define-private (initialize-achievements
  (student principal)
  (scholarship-id uint)
  (milestone-count uint)
)
  (map-set student-achievements
    { student: student, scholarship-id: scholarship-id }
    {
      total-milestones: milestone-count,
      completed-milestones: u0,
      perfect-completions: u0,
      current-streak: u0,
      best-streak: u0,
      average-completion-time: u0,
      badges: (list)
    }
  )
)

(define-private (update-achievement-stats
  (scholarship-id uint)
  (milestone-id uint)
  (completion-time uint)
)
  (let
    (
      (scholarship (unwrap! (map-get? scholarships scholarship-id) ERR-SCHOLARSHIP-NOT-FOUND))
      (student (get student scholarship))
      (stats (default-to
        { total-milestones: u0, completed-milestones: u0, perfect-completions: u0,
          current-streak: u0, best-streak: u0, average-completion-time: u0, badges: (list) }
        (map-get? student-achievements { student: student, scholarship-id: scholarship-id })))
      (new-completed (+ (get completed-milestones stats) u1))
      (new-streak (+ (get current-streak stats) u1))
      (new-best-streak (if (> new-streak (get best-streak stats)) new-streak (get best-streak stats)))
      (new-avg (/ (+ (* (get average-completion-time stats) (get completed-milestones stats)) completion-time) new-completed))
    )
    (map-set student-achievements
      { student: student, scholarship-id: scholarship-id }
      (merge stats {
        completed-milestones: new-completed,
        current-streak: new-streak,
        best-streak: new-best-streak,
        average-completion-time: new-avg
      })
    )
    (ok true)
  )
)

(define-public (award-badge
  (student principal)
  (scholarship-id uint)
  (badge-type uint)
)
  (let
    (
      (scholarship (unwrap! (map-get? scholarships scholarship-id) ERR-SCHOLARSHIP-NOT-FOUND))
      (badge-id (+ (* scholarship-id u1000) badge-type))
    )
    (asserts! (is-eq tx-sender (get provider scholarship)) ERR-NOT-AUTHORIZED)
    (map-set achievement-badges
      { student: student, badge-id: badge-id }
      {
        earned-block: stacks-block-height,
        scholarship-id: scholarship-id,
        badge-type: badge-type
      }
    )
    (ok badge-id)
  )
)

(define-read-only (get-student-achievements (student principal) (scholarship-id uint))
  (map-get? student-achievements { student: student, scholarship-id: scholarship-id })
)

(define-read-only (get-badge-info (student principal) (badge-id uint))
  (map-get? achievement-badges { student: student, badge-id: badge-id })
)

(define-read-only (calculate-completion-rate (student principal) (scholarship-id uint))
  (match (get-student-achievements student scholarship-id)
    stats (if (> (get total-milestones stats) u0)
      (ok (/ (* (get completed-milestones stats) u100) (get total-milestones stats)))
      (ok u0))
    (ok u0)
  )
)


(define-map scholarship-cancellations
  uint
  {
    initiated-by: principal,
    initiated-block: uint,
    reason: (string-ascii 200),
    executed: bool,
    refunded-amount: uint
  }
)

(define-public (initiate-cancellation
  (scholarship-id uint)
  (reason (string-ascii 200))
)
  (let
    (
      (scholarship (unwrap! (map-get? scholarships scholarship-id) ERR-SCHOLARSHIP-NOT-FOUND))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq tx-sender (get provider scholarship)) ERR-NOT-AUTHORIZED)
    (asserts! (get active scholarship) ERR-ALREADY-CANCELLED)
    (asserts! (is-none (map-get? scholarship-cancellations scholarship-id)) ERR-ALREADY-CANCELLED)
    
    (map-set scholarship-cancellations scholarship-id
      {
        initiated-by: tx-sender,
        initiated-block: current-block,
        reason: reason,
        executed: false,
        refunded-amount: u0
      }
    )
    
    (ok true)
  )
)

(define-public (execute-cancellation (scholarship-id uint))
  (let
    (
      (scholarship (unwrap! (map-get? scholarships scholarship-id) ERR-SCHOLARSHIP-NOT-FOUND))
      (cancellation (unwrap! (map-get? scholarship-cancellations scholarship-id) ERR-SCHOLARSHIP-NOT-FOUND))
      (current-block stacks-block-height)
      (grace-period-ended (>= current-block (+ (get initiated-block cancellation) CANCELLATION-GRACE-PERIOD)))
      (refundable (- (get total-amount scholarship) (get disbursed-amount scholarship)))
    )
    (asserts! grace-period-ended ERR-GRACE-PERIOD-ACTIVE)
    (asserts! (not (get executed cancellation)) ERR-ALREADY-CANCELLED)
    (asserts! (get active scholarship) ERR-ALREADY-CANCELLED)
    
    (if (> refundable u0)
      (try! (as-contract (stx-transfer? refundable tx-sender (get provider scholarship))))
      true
    )
    
    (map-set scholarship-cancellations scholarship-id
      (merge cancellation { executed: true, refunded-amount: refundable })
    )
    
    (map-set scholarships scholarship-id
      (merge scholarship { active: false })
    )
    
    (ok refundable)
  )
)

(define-read-only (get-cancellation-status (scholarship-id uint))
  (map-get? scholarship-cancellations scholarship-id)
)

(define-read-only (can-execute-cancellation (scholarship-id uint))
  (match (map-get? scholarship-cancellations scholarship-id)
    cancellation (let
      (
        (current-block stacks-block-height)
        (grace-ended (>= current-block (+ (get initiated-block cancellation) CANCELLATION-GRACE-PERIOD)))
      )
      { can-execute: (and grace-ended (not (get executed cancellation))) }
    )
    { can-execute: false }
  )
)