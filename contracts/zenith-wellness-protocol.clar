;; zenith-wellness-protocol
;;
;; Advanced cryptographic medical record management system
;; Built on distributed ledger technology for healthcare data integrity
;; Implements secure patient information storage with provider authentication
;; Maintains comprehensive audit trails for all medical document transactions

(define-constant protocol-controller tx-sender)

;; System error response mappings for operational status reporting
(define-constant ERR_DATA_EXCEEDS_LIMITS (err u304))
(define-constant ERR_AUTHENTICATION_FAILURE (err u305))
(define-constant ERR_UNKNOWN_MEDICAL_ENTITY (err u306))
(define-constant ERR_INVALID_PATIENT_CODE (err u303))
(define-constant ERR_CLASSIFICATION_ERROR (err u307))
(define-constant ERR_PERMISSION_DENIED (err u308))
(define-constant ERR_CONTROLLER_ONLY (err u300))
(define-constant ERR_RECORD_NOT_FOUND (err u301))
(define-constant ERR_RECORD_EXISTS (err u302))

;; Global system state tracking variables
(define-data-var total-medical-records uint u0)

;; Core medical record data structure with comprehensive metadata
(define-map quantum-medical-vault
  { record-uuid: uint }
  {
    patient-hash: (string-ascii 64),
    medical-authority: principal,
    data-size: uint,
    creation-block: uint,
    diagnostic-notes: (string-ascii 128),
    record-tags: (list 10 (string-ascii 32))
  }
)

;; Access control matrix for medical record permissions
(define-map access-control-registry
  { record-uuid: uint, accessor-principal: principal }
  { has-access: bool }
)

;; Validates individual classification tag format and constraints
(define-private (is-valid-tag (tag-value (string-ascii 32)))
  (and 
    (> (len tag-value) u0)
    (< (len tag-value) u33)
  )
)

;; Comprehensive validation for medical record classification system
(define-private (validate-tag-array (tag-collection (list 10 (string-ascii 32))))
  (and
    (> (len tag-collection) u0)
    (<= (len tag-collection) u10)
    (is-eq (len (filter is-valid-tag tag-collection)) (len tag-collection))
  )
)

;; Verification function for record existence in quantum vault
(define-private (record-exists-in-vault? (record-uuid uint))
  (is-some (map-get? quantum-medical-vault { record-uuid: record-uuid }))
)

;; Authority verification for medical provider access rights
(define-private (verify-provider-ownership? (record-uuid uint) (provider-principal principal))
  (match (map-get? quantum-medical-vault { record-uuid: record-uuid })
    record-data (is-eq (get medical-authority record-data) provider-principal)
    false
  )
)

;; Data size retrieval utility for storage optimization
(define-private (get-record-data-size (record-uuid uint))
  (default-to u0
    (get data-size
      (map-get? quantum-medical-vault { record-uuid: record-uuid })
    )
  )
)

;; Primary medical record creation and registration endpoint
;; Establishes new patient record with comprehensive metadata validation
;; Implements automatic access control initialization for creating provider
(define-public (create-medical-archive 
  (patient-hash (string-ascii 64))
  (data-size uint)
  (diagnostic-notes (string-ascii 128))
  (record-tags (list 10 (string-ascii 32)))
)
  (let
    (
      (record-uuid (+ (var-get total-medical-records) u1))
    )
    (asserts! (> (len patient-hash) u0) ERR_INVALID_PATIENT_CODE)
    (asserts! (< (len patient-hash) u65) ERR_INVALID_PATIENT_CODE)
    (asserts! (> data-size u0) ERR_DATA_EXCEEDS_LIMITS)
    (asserts! (< data-size u1000000000) ERR_DATA_EXCEEDS_LIMITS)
    (asserts! (> (len diagnostic-notes) u0) ERR_INVALID_PATIENT_CODE)
    (asserts! (< (len diagnostic-notes) u129) ERR_INVALID_PATIENT_CODE)
    (asserts! (validate-tag-array record-tags) ERR_CLASSIFICATION_ERROR)

    (map-insert quantum-medical-vault
      { record-uuid: record-uuid }
      {
        patient-hash: patient-hash,
        medical-authority: tx-sender,
        data-size: data-size,
        creation-block: block-height,
        diagnostic-notes: diagnostic-notes,
        record-tags: record-tags
      }
    )

    (map-insert access-control-registry
      { record-uuid: record-uuid, accessor-principal: tx-sender }
      { has-access: true }
    )

    (var-set total-medical-records record-uuid)
    (ok record-uuid)
  )
)

;; Medical authority transfer protocol for record ownership changes
;; Enables secure handoff of medical records between authorized providers
;; Validates current ownership before executing transfer operations
(define-public (transfer-medical-authority (record-uuid uint) (new-authority-principal principal))
  (let
    (
      (current-record-data (unwrap! (map-get? quantum-medical-vault { record-uuid: record-uuid }) ERR_RECORD_NOT_FOUND))
    )
    (asserts! (record-exists-in-vault? record-uuid) ERR_RECORD_NOT_FOUND)
    (asserts! (is-eq (get medical-authority current-record-data) tx-sender) ERR_AUTHENTICATION_FAILURE)

    (map-set quantum-medical-vault
      { record-uuid: record-uuid }
      (merge current-record-data { medical-authority: new-authority-principal })
    )
    (ok true)
  )
)

;; Classification tag retrieval system for medical record categorization
;; Returns comprehensive tag array associated with specified record
;; Provides essential metadata for record organization and filtering
(define-public (fetch-record-classifications (record-uuid uint))
  (let
    (
      (record-data (unwrap! (map-get? quantum-medical-vault { record-uuid: record-uuid }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get record-tags record-data))
  )
)

;; Medical authority lookup service for record ownership verification
;; Returns principal address of current record controller
;; Essential for authorization and audit trail maintenance
(define-public (get-medical-authority (record-uuid uint))
  (let
    (
      (record-data (unwrap! (map-get? quantum-medical-vault { record-uuid: record-uuid }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get medical-authority record-data))
  )
)

;; Creation timestamp retrieval for medical record audit trails
;; Returns blockchain block height at time of record creation
;; Provides immutable timestamp for regulatory compliance
(define-public (fetch-creation-timestamp (record-uuid uint))
  (let
    (
      (record-data (unwrap! (map-get? quantum-medical-vault { record-uuid: record-uuid }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get creation-block record-data))
  )
)

;; System-wide record count reporting for administrative oversight
;; Returns total number of medical records in quantum vault
;; Enables system capacity monitoring and statistical analysis
(define-public (get-total-archive-count)
  (ok (var-get total-medical-records))
)

;; Data storage size inquiry for specific medical records
;; Returns byte count for record storage optimization
;; Supports capacity planning and resource allocation decisions
(define-public (fetch-record-storage-size (record-uuid uint))
  (let
    (
      (record-data (unwrap! (map-get? quantum-medical-vault { record-uuid: record-uuid }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get data-size record-data))
  )
)

;; Diagnostic summary extraction from medical records
;; Returns clinical notes and observations for specified record
;; Provides healthcare professionals with essential patient information
(define-public (extract-diagnostic-summary (record-uuid uint))
  (let
    (
      (record-data (unwrap! (map-get? quantum-medical-vault { record-uuid: record-uuid }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get diagnostic-notes record-data))
  )
)

;; Access permission verification for healthcare data security
;; Validates user authorization for specific medical record access
;; Implements role-based access control for patient privacy protection
(define-public (check-access-permissions (record-uuid uint) (accessor-principal principal))
  (let
    (
      (access-data (unwrap! (map-get? access-control-registry { record-uuid: record-uuid, accessor-principal: accessor-principal }) ERR_PERMISSION_DENIED))
    )
    (ok (get has-access access-data))
  )
)

;; Comprehensive medical record metadata update system
;; Enables authorized modification of patient information and classifications
;; Maintains data integrity through validation and authorization checks
;; Preserves original creation timestamp while updating mutable fields
(define-public (modify-medical-metadata 
  (record-uuid uint)
  (updated-patient-hash (string-ascii 64))
  (updated-data-size uint)
  (updated-diagnostic-notes (string-ascii 128))
  (updated-record-tags (list 10 (string-ascii 32)))
)
  (let
    (
      (existing-record-data (unwrap! (map-get? quantum-medical-vault { record-uuid: record-uuid }) ERR_RECORD_NOT_FOUND))
    )
    (asserts! (record-exists-in-vault? record-uuid) ERR_RECORD_NOT_FOUND)
    (asserts! (is-eq (get medical-authority existing-record-data) tx-sender) ERR_AUTHENTICATION_FAILURE)
    (asserts! (> (len updated-patient-hash) u0) ERR_INVALID_PATIENT_CODE)
    (asserts! (< (len updated-patient-hash) u65) ERR_INVALID_PATIENT_CODE)
    (asserts! (> updated-data-size u0) ERR_DATA_EXCEEDS_LIMITS)
    (asserts! (< updated-data-size u1000000000) ERR_DATA_EXCEEDS_LIMITS)
    (asserts! (> (len updated-diagnostic-notes) u0) ERR_INVALID_PATIENT_CODE)
    (asserts! (< (len updated-diagnostic-notes) u129) ERR_INVALID_PATIENT_CODE)
    (asserts! (validate-tag-array updated-record-tags) ERR_CLASSIFICATION_ERROR)

    (map-set quantum-medical-vault
      { record-uuid: record-uuid }
      (merge existing-record-data { 
        patient-hash: updated-patient-hash, 
        data-size: updated-data-size, 
        diagnostic-notes: updated-diagnostic-notes, 
        record-tags: updated-record-tags 
      })
    )
    (ok true)
  )
)

