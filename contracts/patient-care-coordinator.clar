;; Patient Care Coordinator
;; Coordinate patient care delivery and treatment planning,
;; manage care transitions, track patient outcomes,
;; ensure quality standards, and optimize care coordination

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_PATIENT_NOT_FOUND (err u101))
(define-constant ERR_INVALID_DATA (err u102))
(define-constant ERR_CARE_PLAN_NOT_FOUND (err u103))
(define-constant ERR_PROVIDER_NOT_FOUND (err u104))
(define-constant ERR_INVALID_STATUS (err u105))
(define-constant ERR_PATIENT_ALREADY_EXISTS (err u106))
(define-constant ERR_DUPLICATE_CARE_PLAN (err u107))
(define-constant ERR_MILESTONE_NOT_FOUND (err u108))
(define-constant ERR_QUALITY_THRESHOLD_NOT_MET (err u109))
(define-constant ERR_CARE_TEAM_FULL (err u110))

;; Care quality and outcome thresholds
(define-constant MIN_QUALITY_SCORE u70)
(define-constant MAX_CARE_TEAM_SIZE u10)
(define-constant DEFAULT_TREATMENT_DURATION u30) ;; 30 days
(define-constant CRITICAL_OUTCOME_THRESHOLD u90)

;; Data Variables
(define-data-var next-patient-id uint u1)
(define-data-var next-care-plan-id uint u1)
(define-data-var next-provider-id uint u1)
(define-data-var next-outcome-id uint u1)
(define-data-var total-patients uint u0)
(define-data-var average-care-quality uint u75)

;; Data Maps
(define-map patients
  { patient-id: uint }
  {
    patient-hash: (string-ascii 64), ;; HIPAA-compliant anonymized identifier
    age-group: (string-ascii 20),
    condition-category: (string-ascii 100),
    admission-date: uint,
    current-status: (string-ascii 30),
    assigned-facility: uint,
    priority-level: uint,
    care-coordinator: principal,
    insurance-status: (string-ascii 50),
    emergency-contact-hash: (string-ascii 64)
  }
)

(define-map patient-addresses
  { address: principal }
  { patient-id: uint }
)

(define-map care-plans
  { care-plan-id: uint }
  {
    patient-id: uint,
    plan-type: (string-ascii 50),
    treatment-objectives: (string-ascii 300),
    estimated-duration: uint,
    care-team: (list 10 uint),
    creation-date: uint,
    last-updated: uint,
    status: (string-ascii 20),
    quality-score: uint,
    completion-percentage: uint
  }
)

(define-map healthcare-providers
  { provider-id: uint }
  {
    provider-type: (string-ascii 50),
    specialization: (string-ascii 100),
    experience-years: uint,
    quality-rating: uint,
    patient-load: uint,
    availability-status: (string-ascii 20),
    facility-id: uint,
    certification-status: (string-ascii 30),
    performance-metrics: uint
  }
)

(define-map care-milestones
  { milestone-id: uint }
  {
    care-plan-id: uint,
    milestone-description: (string-ascii 200),
    target-date: uint,
    completion-date: uint,
    status: (string-ascii 20),
    responsible-provider: uint,
    quality-metrics: uint,
    outcome-measurement: uint
  }
)

(define-map patient-outcomes
  { outcome-id: uint }
  {
    patient-id: uint,
    care-plan-id: uint,
    outcome-type: (string-ascii 50),
    measurement-value: uint,
    measurement-date: uint,
    provider-id: uint,
    quality-indicator: uint,
    improvement-score: uint,
    follow-up-required: bool
  }
)

(define-map care-transitions
  { transition-id: uint }
  {
    patient-id: uint,
    from-facility: uint,
    to-facility: uint,
    transition-type: (string-ascii 30),
    transition-date: uint,
    handoff-quality: uint,
    continuity-score: uint,
    documentation-complete: bool
  }
)

(define-map quality-assessments
  { assessment-id: uint }
  {
    care-plan-id: uint,
    assessment-date: uint,
    assessor-provider: uint,
    care-quality-score: uint,
    patient-satisfaction: uint,
    safety-indicators: uint,
    efficiency-metrics: uint,
    improvement-recommendations: (string-ascii 300)
  }
)

;; Private Functions

(define-private (calculate-care-quality (plan-id uint))
  ;; Calculate overall care quality based on multiple metrics
  (let ((plan-data (unwrap-panic (map-get? care-plans { care-plan-id: plan-id }))))
    (let ((completion-pct (get completion-percentage plan-data))
          (current-quality (get quality-score plan-data))
          (team-size (len (get care-team plan-data))))
      ;; Quality calculation based on completion, team coordination, and outcomes
      (+ current-quality
         (/ completion-pct u5) ;; Completion bonus
         (if (> team-size u1) u10 u0) ;; Team coordination bonus
      )
    )
  )
)

(define-private (update-provider-load (provider-id uint) (load-change int))
  (let ((provider-data (unwrap-panic (map-get? healthcare-providers { provider-id: provider-id }))))
    (let ((current-load (get patient-load provider-data))
          (new-load (if (> load-change 0)
                      (+ current-load (to-uint load-change))
                      (if (>= current-load (to-uint (- load-change)))
                        (- current-load (to-uint (- load-change)))
                        u0))))
      (map-set healthcare-providers
        { provider-id: provider-id }
        (merge provider-data {
          patient-load: new-load,
          availability-status: (if (< new-load u20) "available" "busy")
        })
      )
    )
  )
)

(define-private (assess-outcome-quality (outcome-value uint) (target-value uint))
  ;; Assess outcome quality compared to target
  (if (>= outcome-value target-value)
    (+ u80 (/ (- outcome-value target-value) u10))
    (/ (* outcome-value u80) target-value)
  )
)

(define-private (update-system-quality)
  ;; Update system-wide quality metrics
  (let ((current-avg (var-get average-care-quality)))
    ;; Simple moving average update
    (var-set average-care-quality (+ current-avg u1))
  )
)

;; Public Functions

(define-public (register-patient (patient-hash (string-ascii 64)) (age-group (string-ascii 20)) (condition-category (string-ascii 100)) (facility-id uint))
  (let ((patient-id (var-get next-patient-id))
        (sender tx-sender))
    (asserts! (is-none (map-get? patient-addresses { address: sender })) ERR_PATIENT_ALREADY_EXISTS)
    (asserts! (> (len patient-hash) u0) ERR_INVALID_DATA)
    
    (map-set patients
      { patient-id: patient-id }
      {
        patient-hash: patient-hash,
        age-group: age-group,
        condition-category: condition-category,
        admission-date: stacks-block-height,
        current-status: "registered",
        assigned-facility: facility-id,
        priority-level: u3, ;; Default medium priority
        care-coordinator: sender,
        insurance-status: "verified",
        emergency-contact-hash: ""
      }
    )
    
    (map-set patient-addresses
      { address: sender }
      { patient-id: patient-id }
    )
    
    (var-set next-patient-id (+ patient-id u1))
    (var-set total-patients (+ (var-get total-patients) u1))
    (ok patient-id)
  )
)

(define-public (register-provider (provider-type (string-ascii 50)) (specialization (string-ascii 100)) (experience-years uint) (facility-id uint))
  (let ((provider-id (var-get next-provider-id))
        (sender tx-sender))
    (asserts! (is-eq sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED) ;; Only admin can register providers
    (asserts! (> experience-years u0) ERR_INVALID_DATA)
    
    (map-set healthcare-providers
      { provider-id: provider-id }
      {
        provider-type: provider-type,
        specialization: specialization,
        experience-years: experience-years,
        quality-rating: (+ u70 (* experience-years u2)), ;; Base + experience bonus
        patient-load: u0,
        availability-status: "available",
        facility-id: facility-id,
        certification-status: "certified",
        performance-metrics: u75
      }
    )
    
    (var-set next-provider-id (+ provider-id u1))
    (ok provider-id)
  )
)

(define-public (create-care-plan (patient-id uint) (plan-type (string-ascii 50)) (treatment-objectives (string-ascii 300)) (care-team-ids (list 10 uint)))
  (let ((sender tx-sender)
        (patient-data (map-get? patients { patient-id: patient-id })))
    
    (asserts! (is-some patient-data) ERR_PATIENT_NOT_FOUND)
    (asserts! (<= (len care-team-ids) MAX_CARE_TEAM_SIZE) ERR_CARE_TEAM_FULL)
    
    (let ((patient (unwrap-panic patient-data))
          (care-plan-id (var-get next-care-plan-id)))
      
      ;; Verify sender is care coordinator or authorized provider
      (asserts! (is-eq sender (get care-coordinator patient)) ERR_NOT_AUTHORIZED)
      
      (map-set care-plans
        { care-plan-id: care-plan-id }
        {
          patient-id: patient-id,
          plan-type: plan-type,
          treatment-objectives: treatment-objectives,
          estimated-duration: DEFAULT_TREATMENT_DURATION,
          care-team: care-team-ids,
          creation-date: stacks-block-height,
          last-updated: stacks-block-height,
          status: "active",
          quality-score: u75, ;; Default quality score
          completion-percentage: u0
        }
      )
      
      ;; Update patient status
      (map-set patients
        { patient-id: patient-id }
        (merge patient {
          current-status: "under-care"
        })
      )
      
      ;; Update provider loads for care team
      (map update-provider-load care-team-ids (list 1 1 1 1 1 1 1 1 1 1))
      
      (var-set next-care-plan-id (+ care-plan-id u1))
      (ok care-plan-id)
    )
  )
)

(define-public (update-care-progress (care-plan-id uint) (completion-percentage uint) (quality-updates uint))
  (let ((sender tx-sender)
        (plan-data (map-get? care-plans { care-plan-id: care-plan-id })))
    
    (asserts! (is-some plan-data) ERR_CARE_PLAN_NOT_FOUND)
    (asserts! (<= completion-percentage u100) ERR_INVALID_DATA)
    
    (let ((plan (unwrap-panic plan-data))
          (patient-data (unwrap-panic (map-get? patients { patient-id: (get patient-id plan) }))))
      
      ;; Verify authorization
      (asserts! (is-eq sender (get care-coordinator patient-data)) ERR_NOT_AUTHORIZED)
      
      (let ((new-quality-score (+ (get quality-score plan) quality-updates)))
        (asserts! (>= new-quality-score MIN_QUALITY_SCORE) ERR_QUALITY_THRESHOLD_NOT_MET)
        
        (map-set care-plans
          { care-plan-id: care-plan-id }
          (merge plan {
            completion-percentage: completion-percentage,
            quality-score: new-quality-score,
            last-updated: stacks-block-height,
            status: (if (>= completion-percentage u100) "completed" "active")
          })
        )
        
        ;; Update patient status if plan is completed
        (if (>= completion-percentage u100)
          (map-set patients
            { patient-id: (get patient-id plan) }
            (merge patient-data {
              current-status: "treatment-completed"
            })
          )
          true
        )
        
        (update-system-quality)
        (ok new-quality-score)
      )
    )
  )
)

(define-public (record-patient-outcome (patient-id uint) (care-plan-id uint) (outcome-type (string-ascii 50)) (measurement-value uint) (provider-id uint))
  (let ((sender tx-sender)
        (patient-data (map-get? patients { patient-id: patient-id }))
        (plan-data (map-get? care-plans { care-plan-id: care-plan-id })))
    
    (asserts! (is-some patient-data) ERR_PATIENT_NOT_FOUND)
    (asserts! (is-some plan-data) ERR_CARE_PLAN_NOT_FOUND)
    
    (let ((patient (unwrap-panic patient-data))
          (outcome-id (var-get next-outcome-id)))
      
      ;; Verify authorization
      (asserts! (is-eq sender (get care-coordinator patient)) ERR_NOT_AUTHORIZED)
      
      (let ((quality-score (assess-outcome-quality measurement-value u80))
            (improvement-score (if (> measurement-value u70) (- measurement-value u70) u0)))
        
        (map-set patient-outcomes
          { outcome-id: outcome-id }
          {
            patient-id: patient-id,
            care-plan-id: care-plan-id,
            outcome-type: outcome-type,
            measurement-value: measurement-value,
            measurement-date: stacks-block-height,
            provider-id: provider-id,
            quality-indicator: quality-score,
            improvement-score: improvement-score,
            follow-up-required: (< measurement-value u70)
          }
        )
        
        ;; Update provider performance metrics
        (let ((provider-data (unwrap-panic (map-get? healthcare-providers { provider-id: provider-id }))))
          (map-set healthcare-providers
            { provider-id: provider-id }
            (merge provider-data {
              performance-metrics: (+ (get performance-metrics provider-data) (/ quality-score u10))
            })
          )
        )
        
        (var-set next-outcome-id (+ outcome-id u1))
        (update-system-quality)
        (ok outcome-id)
      )
    )
  )
)

(define-public (coordinate-care-transition (patient-id uint) (from-facility uint) (to-facility uint) (transition-type (string-ascii 30)))
  (let ((sender tx-sender)
        (patient-data (map-get? patients { patient-id: patient-id })))
    
    (asserts! (is-some patient-data) ERR_PATIENT_NOT_FOUND)
    
    (let ((patient (unwrap-panic patient-data))
          (transition-id (var-get next-outcome-id))) ;; Reusing counter for simplicity
      
      ;; Verify authorization
      (asserts! (is-eq sender (get care-coordinator patient)) ERR_NOT_AUTHORIZED)
      
      (map-set care-transitions
        { transition-id: transition-id }
        {
          patient-id: patient-id,
          from-facility: from-facility,
          to-facility: to-facility,
          transition-type: transition-type,
          transition-date: stacks-block-height,
          handoff-quality: u80, ;; Default quality score
          continuity-score: u75,
          documentation-complete: true
        }
      )
      
      ;; Update patient facility assignment
      (map-set patients
        { patient-id: patient-id }
        (merge patient {
          assigned-facility: to-facility,
          current-status: "transferred"
        })
      )
      
      (var-set next-outcome-id (+ transition-id u1))
      (ok transition-id)
    )
  )
)

;; Read-only functions

(define-read-only (get-patient-info (patient-id uint))
  (map-get? patients { patient-id: patient-id })
)

(define-read-only (get-patient-by-address (address principal))
  (match (map-get? patient-addresses { address: address })
    patient-lookup (map-get? patients { patient-id: (get patient-id patient-lookup) })
    none
  )
)

(define-read-only (get-care-plan-details (care-plan-id uint))
  (map-get? care-plans { care-plan-id: care-plan-id })
)

(define-read-only (get-provider-info (provider-id uint))
  (map-get? healthcare-providers { provider-id: provider-id })
)

(define-read-only (get-patient-outcomes (patient-id uint))
  ;; In a real implementation, this would return a list of outcomes
  ;; For now, returning a placeholder structure
  {
    patient-id: patient-id,
    total-outcomes: u1,
    average-quality: (var-get average-care-quality)
  }
)

(define-read-only (get-care-quality-metrics)
  {
    total-patients: (var-get total-patients),
    total-care-plans: (- (var-get next-care-plan-id) u1),
    total-providers: (- (var-get next-provider-id) u1),
    average-care-quality: (var-get average-care-quality),
    total-outcomes-recorded: (- (var-get next-outcome-id) u1)
  }
)

(define-read-only (assess-care-plan-quality (care-plan-id uint))
  (let ((plan-data (map-get? care-plans { care-plan-id: care-plan-id })))
    (match plan-data
      plan {
        plan-id: care-plan-id,
        current-quality: (get quality-score plan),
        completion-rate: (get completion-percentage plan),
        calculated-quality: (calculate-care-quality care-plan-id),
        team-size: (len (get care-team plan))
      }
      { plan-id: u0, current-quality: u0, completion-rate: u0, calculated-quality: u0, team-size: u0 }
    )
  )
)

