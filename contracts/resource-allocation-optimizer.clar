;; Resource Allocation Optimizer
;; Optimize healthcare resource allocation and capacity management,
;; balance staff schedules, coordinate patient care, maximize resource utilization,
;; and improve operational efficiency

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_FACILITY_NOT_FOUND (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_RESOURCE_NOT_AVAILABLE (err u103))
(define-constant ERR_STAFF_NOT_FOUND (err u104))
(define-constant ERR_INVALID_SCHEDULE (err u105))
(define-constant ERR_FACILITY_ALREADY_EXISTS (err u106))
(define-constant ERR_RESOURCE_NOT_FOUND (err u107))
(define-constant ERR_CAPACITY_EXCEEDED (err u108))
(define-constant ERR_INVALID_STATUS (err u109))
(define-constant ERR_ALLOCATION_CONFLICT (err u110))

;; Resource types and capacity limits
(define-constant MAX_BED_CAPACITY u1000)
(define-constant MAX_STAFF_HOURS u168) ;; 168 hours per week
(define-constant DEFAULT_UTILIZATION_TARGET u80) ;; 80% utilization target
(define-constant EMERGENCY_RESERVE_RATIO u10) ;; 10% emergency reserve

;; Data Variables
(define-data-var next-facility-id uint u1)
(define-data-var next-resource-id uint u1)
(define-data-var next-staff-id uint u1)
(define-data-var next-allocation-id uint u1)
(define-data-var total-facilities uint u0)
(define-data-var system-utilization-rate uint u0)

;; Data Maps
(define-map healthcare-facilities
  { facility-id: uint }
  {
    name: (string-ascii 100),
    location: (string-ascii 150),
    facility-type: (string-ascii 50),
    total-beds: uint,
    available-beds: uint,
    staff-count: uint,
    utilization-rate: uint,
    registration-date: uint,
    status: (string-ascii 20),
    emergency-capacity: uint,
    specialties: (string-ascii 200)
  }
)

(define-map facility-addresses
  { address: principal }
  { facility-id: uint }
)

(define-map healthcare-resources
  { resource-id: uint }
  {
    facility-id: uint,
    resource-type: (string-ascii 50),
    resource-name: (string-ascii 100),
    total-capacity: uint,
    available-capacity: uint,
    maintenance-status: (string-ascii 20),
    last-maintenance: uint,
    allocation-priority: uint,
    cost-per-use: uint,
    location-within-facility: (string-ascii 100)
  }
)

(define-map staff-members
  { staff-id: uint }
  {
    facility-id: uint,
    name: (string-ascii 100),
    role: (string-ascii 50),
    specialization: (string-ascii 100),
    experience-years: uint,
    weekly-hours-limit: uint,
    current-hours-scheduled: uint,
    efficiency-rating: uint,
    availability-status: (string-ascii 20),
    department: (string-ascii 50)
  }
)

(define-map resource-allocations
  { allocation-id: uint }
  {
    facility-id: uint,
    resource-id: uint,
    staff-id: uint,
    allocation-start: uint,
    allocation-end: uint,
    allocation-type: (string-ascii 30),
    priority-level: uint,
    status: (string-ascii 20),
    utilization-score: uint,
    cost-impact: uint
  }
)

(define-map staff-schedules
  { schedule-id: uint }
  {
    staff-id: uint,
    facility-id: uint,
    shift-start: uint,
    shift-end: uint,
    department: (string-ascii 50),
    shift-type: (string-ascii 30),
    workload-intensity: uint,
    break-times: (string-ascii 100),
    overtime-hours: uint
  }
)

(define-map capacity-metrics
  { metric-id: uint }
  {
    facility-id: uint,
    measurement-date: uint,
    bed-occupancy-rate: uint,
    staff-utilization-rate: uint,
    equipment-utilization-rate: uint,
    patient-wait-time: uint,
    efficiency-score: uint,
    cost-per-patient: uint
  }
)

;; Private Functions

(define-private (calculate-utilization-score (available uint) (total uint))
  ;; Calculate utilization percentage
  (if (is-eq total u0)
    u0
    (/ (* (- total available) u100) total)
  )
)

(define-private (optimize-resource-allocation (facility-id uint))
  ;; Simple optimization algorithm based on priority and availability
  (let ((facility-data (unwrap-panic (map-get? healthcare-facilities { facility-id: facility-id }))))
    (let ((current-utilization (get utilization-rate facility-data))
          (target-utilization DEFAULT_UTILIZATION_TARGET))
      (if (< current-utilization target-utilization)
        (+ current-utilization u5) ;; Increase utilization
        (- current-utilization u2) ;; Decrease utilization if over target
      )
    )
  )
)

(define-private (calculate-staff-efficiency (staff-id uint))
  (let ((staff-data (unwrap-panic (map-get? staff-members { staff-id: staff-id }))))
    (let ((experience (get experience-years staff-data))
          (current-rating (get efficiency-rating staff-data))
          (hours-ratio (/ (get current-hours-scheduled staff-data) (get weekly-hours-limit staff-data))))
      ;; Calculate efficiency based on experience, current rating, and workload
      (+ current-rating
         (if (> experience u5) u10 u0) ;; Experience bonus
         (if (< hours-ratio u80) u5 u0)) ;; Workload balance bonus
    )
  )
)

(define-private (update-facility-metrics (facility-id uint))
  (let ((facility-data (unwrap-panic (map-get? healthcare-facilities { facility-id: facility-id }))))
    (let ((new-utilization (calculate-utilization-score (get available-beds facility-data) (get total-beds facility-data))))
      (map-set healthcare-facilities
        { facility-id: facility-id }
        (merge facility-data {
          utilization-rate: new-utilization
        })
      )
    )
  )
)

;; Public Functions

(define-public (register-facility (name (string-ascii 100)) (location (string-ascii 150)) (facility-type (string-ascii 50)) (total-beds uint) (specialties (string-ascii 200)))
  (let ((facility-id (var-get next-facility-id))
        (sender tx-sender))
    (asserts! (is-none (map-get? facility-addresses { address: sender })) ERR_FACILITY_ALREADY_EXISTS)
    (asserts! (and (> total-beds u0) (<= total-beds MAX_BED_CAPACITY)) ERR_INVALID_AMOUNT)
    
    (let ((emergency-capacity (/ (* total-beds EMERGENCY_RESERVE_RATIO) u100)))
      (map-set healthcare-facilities
        { facility-id: facility-id }
        {
          name: name,
          location: location,
          facility-type: facility-type,
          total-beds: total-beds,
          available-beds: total-beds,
          staff-count: u0,
          utilization-rate: u0,
          registration-date: stacks-block-height,
          status: "active",
          emergency-capacity: emergency-capacity,
          specialties: specialties
        }
      )
      
      (map-set facility-addresses
        { address: sender }
        { facility-id: facility-id }
      )
      
      (var-set next-facility-id (+ facility-id u1))
      (var-set total-facilities (+ (var-get total-facilities) u1))
      (ok facility-id)
    )
  )
)

(define-public (register-resource (facility-id uint) (resource-type (string-ascii 50)) (resource-name (string-ascii 100)) (total-capacity uint) (cost-per-use uint))
  (let ((sender tx-sender)
        (facility-lookup (map-get? facility-addresses { address: sender })))
    
    (asserts! (is-some facility-lookup) ERR_FACILITY_NOT_FOUND)
    (asserts! (is-eq facility-id (get facility-id (unwrap-panic facility-lookup))) ERR_NOT_AUTHORIZED)
    (asserts! (> total-capacity u0) ERR_INVALID_AMOUNT)
    
    (let ((resource-id (var-get next-resource-id)))
      (map-set healthcare-resources
        { resource-id: resource-id }
        {
          facility-id: facility-id,
          resource-type: resource-type,
          resource-name: resource-name,
          total-capacity: total-capacity,
          available-capacity: total-capacity,
          maintenance-status: "operational",
          last-maintenance: stacks-block-height,
          allocation-priority: u5, ;; Default priority
          cost-per-use: cost-per-use,
          location-within-facility: "main-floor"
        }
      )
      
      (var-set next-resource-id (+ resource-id u1))
      (ok resource-id)
    )
  )
)

(define-public (register-staff (facility-id uint) (name (string-ascii 100)) (role (string-ascii 50)) (specialization (string-ascii 100)) (experience-years uint))
  (let ((sender tx-sender)
        (facility-lookup (map-get? facility-addresses { address: sender })))
    
    (asserts! (is-some facility-lookup) ERR_FACILITY_NOT_FOUND)
    (asserts! (is-eq facility-id (get facility-id (unwrap-panic facility-lookup))) ERR_NOT_AUTHORIZED)
    
    (let ((staff-id (var-get next-staff-id)))
      (map-set staff-members
        { staff-id: staff-id }
        {
          facility-id: facility-id,
          name: name,
          role: role,
          specialization: specialization,
          experience-years: experience-years,
          weekly-hours-limit: MAX_STAFF_HOURS,
          current-hours-scheduled: u0,
          efficiency-rating: (+ u70 (* experience-years u2)), ;; Base rating plus experience
          availability-status: "available",
          department: "general"
        }
      )
      
      ;; Update facility staff count
      (let ((facility-data (unwrap-panic (map-get? healthcare-facilities { facility-id: facility-id }))))
        (map-set healthcare-facilities
          { facility-id: facility-id }
          (merge facility-data {
            staff-count: (+ (get staff-count facility-data) u1)
          })
        )
      )
      
      (var-set next-staff-id (+ staff-id u1))
      (ok staff-id)
    )
  )
)

(define-public (allocate-resource (facility-id uint) (resource-id uint) (staff-id uint) (allocation-duration uint) (priority-level uint))
  (let ((sender tx-sender)
        (facility-lookup (map-get? facility-addresses { address: sender })))
    
    (asserts! (is-some facility-lookup) ERR_FACILITY_NOT_FOUND)
    (asserts! (is-eq facility-id (get facility-id (unwrap-panic facility-lookup))) ERR_NOT_AUTHORIZED)
    
    (let ((resource-data (map-get? healthcare-resources { resource-id: resource-id }))
          (staff-data (map-get? staff-members { staff-id: staff-id })))
      
      (asserts! (is-some resource-data) ERR_RESOURCE_NOT_FOUND)
      (asserts! (is-some staff-data) ERR_STAFF_NOT_FOUND)
      
      (let ((resource (unwrap-panic resource-data))
            (staff (unwrap-panic staff-data))
            (allocation-id (var-get next-allocation-id)))
        
        ;; Check availability
        (asserts! (> (get available-capacity resource) u0) ERR_RESOURCE_NOT_AVAILABLE)
        (asserts! (is-eq (get availability-status staff) "available") ERR_STAFF_NOT_FOUND)
        
        ;; Create allocation
        (map-set resource-allocations
          { allocation-id: allocation-id }
          {
            facility-id: facility-id,
            resource-id: resource-id,
            staff-id: staff-id,
            allocation-start: stacks-block-height,
            allocation-end: (+ stacks-block-height allocation-duration),
            allocation-type: "scheduled",
            priority-level: priority-level,
            status: "active",
            utilization-score: (calculate-staff-efficiency staff-id),
            cost-impact: (get cost-per-use resource)
          }
        )
        
        ;; Update resource availability
        (map-set healthcare-resources
          { resource-id: resource-id }
          (merge resource {
            available-capacity: (- (get available-capacity resource) u1)
          })
        )
        
        ;; Update staff status
        (map-set staff-members
          { staff-id: staff-id }
          (merge staff {
            availability-status: "allocated",
            current-hours-scheduled: (+ (get current-hours-scheduled staff) allocation-duration)
          })
        )
        
        (update-facility-metrics facility-id)
        (var-set next-allocation-id (+ allocation-id u1))
        (ok allocation-id)
      )
    )
  )
)

(define-public (release-allocation (allocation-id uint))
  (let ((sender tx-sender)
        (allocation-data (map-get? resource-allocations { allocation-id: allocation-id })))
    
    (asserts! (is-some allocation-data) ERR_RESOURCE_NOT_FOUND)
    
    (let ((allocation (unwrap-panic allocation-data))
          (facility-id (get facility-id allocation))
          (facility-lookup (map-get? facility-addresses { address: sender })))
      
      (asserts! (is-some facility-lookup) ERR_FACILITY_NOT_FOUND)
      (asserts! (is-eq facility-id (get facility-id (unwrap-panic facility-lookup))) ERR_NOT_AUTHORIZED)
      (asserts! (is-eq (get status allocation) "active") ERR_INVALID_STATUS)
      
      ;; Update allocation status
      (map-set resource-allocations
        { allocation-id: allocation-id }
        (merge allocation {
          status: "completed"
        })
      )
      
      ;; Release resource
      (let ((resource-data (unwrap-panic (map-get? healthcare-resources { resource-id: (get resource-id allocation) }))))
        (map-set healthcare-resources
          { resource-id: (get resource-id allocation) }
          (merge resource-data {
            available-capacity: (+ (get available-capacity resource-data) u1)
          })
        )
      )
      
      ;; Release staff
      (let ((staff-data (unwrap-panic (map-get? staff-members { staff-id: (get staff-id allocation) }))))
        (map-set staff-members
          { staff-id: (get staff-id allocation) }
          (merge staff-data {
            availability-status: "available"
          })
        )
      )
      
      (update-facility-metrics facility-id)
      (ok true)
    )
  )
)

(define-public (update-capacity (facility-id uint) (beds-to-add int))
  (let ((sender tx-sender)
        (facility-lookup (map-get? facility-addresses { address: sender })))
    
    (asserts! (is-some facility-lookup) ERR_FACILITY_NOT_FOUND)
    (asserts! (is-eq facility-id (get facility-id (unwrap-panic facility-lookup))) ERR_NOT_AUTHORIZED)
    
    (let ((facility-data (unwrap-panic (map-get? healthcare-facilities { facility-id: facility-id }))))
      (let ((current-total (get total-beds facility-data))
            (current-available (get available-beds facility-data))
            (new-total (if (> beds-to-add 0) (+ current-total (to-uint beds-to-add)) (- current-total (to-uint (- beds-to-add)))))
            (new-available (if (> beds-to-add 0) (+ current-available (to-uint beds-to-add)) current-available)))
        
        (asserts! (<= new-total MAX_BED_CAPACITY) ERR_CAPACITY_EXCEEDED)
        (asserts! (> new-total u0) ERR_INVALID_AMOUNT)
        
        (map-set healthcare-facilities
          { facility-id: facility-id }
          (merge facility-data {
            total-beds: new-total,
            available-beds: new-available
          })
        )
        
        (update-facility-metrics facility-id)
        (ok new-total)
      )
    )
  )
)

;; Read-only functions

(define-read-only (get-facility-info (facility-id uint))
  (map-get? healthcare-facilities { facility-id: facility-id })
)

(define-read-only (get-facility-by-address (address principal))
  (match (map-get? facility-addresses { address: address })
    facility-lookup (map-get? healthcare-facilities { facility-id: (get facility-id facility-lookup) })
    none
  )
)

(define-read-only (get-resource-details (resource-id uint))
  (map-get? healthcare-resources { resource-id: resource-id })
)

(define-read-only (get-staff-info (staff-id uint))
  (map-get? staff-members { staff-id: staff-id })
)

(define-read-only (get-allocation-details (allocation-id uint))
  (map-get? resource-allocations { allocation-id: allocation-id })
)

(define-read-only (get-system-metrics)
  {
    total-facilities: (var-get total-facilities),
    total-resources: (- (var-get next-resource-id) u1),
    total-staff: (- (var-get next-staff-id) u1),
    total-allocations: (- (var-get next-allocation-id) u1),
    system-utilization: (var-get system-utilization-rate)
  }
)

(define-read-only (calculate-facility-efficiency (facility-id uint))
  (let ((facility-data (map-get? healthcare-facilities { facility-id: facility-id })))
    (match facility-data
      facility {
        bed-utilization: (get utilization-rate facility),
        staff-to-bed-ratio: (if (> (get total-beds facility) u0) 
                              (/ (* (get staff-count facility) u100) (get total-beds facility)) u0),
        capacity-score: (optimize-resource-allocation facility-id),
        emergency-readiness: (/ (* (get emergency-capacity facility) u100) (get total-beds facility))
      }
      { bed-utilization: u0, staff-to-bed-ratio: u0, capacity-score: u0, emergency-readiness: u0 }
    )
  )
)

