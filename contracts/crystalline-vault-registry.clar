;; Crystalline Vault Registry Protocol

;; =========================================
;; Administrative Control Configuration
;; =========================================

;; Primary system authority designation
(define-constant VAULT-ADMINISTRATOR tx-sender)

;; =========================================
;; Error Response Enumeration System
;; =========================================

;; Registry operation failure indicators
(define-constant FAILURE-INVALID-SIZE-SPECIFICATION (err u304))
(define-constant FAILURE-ACCESS-AUTHORIZATION-DENIED (err u305))
(define-constant FAILURE-INVALID-RECIPIENT-ADDRESS (err u306))
(define-constant FAILURE-ADMINISTRATOR-ONLY-ACTION (err u307))
(define-constant FAILURE-VIEWING-AUTHORIZATION-MISSING (err u308))
(define-constant FAILURE-REGISTRY-ENTRY-MISSING (err u301))
(define-constant FAILURE-REGISTRY-ENTRY-EXISTS (err u302))
(define-constant FAILURE-INVALID-TITLE-FORMAT (err u303))

;; =========================================
;; Global State Management Infrastructure
;; =========================================

;; Total registered entries tracking mechanism
(define-data-var vault-registry-total uint u0)

;; =========================================
;; Permission Control Framework
;; =========================================

;; Access authorization mapping structure
(define-map access-control-matrix
  { registry-key: uint, authorized-principal: principal }
  { access-granted: bool }
)

;; =========================================
;; Primary Data Storage Architecture
;; =========================================

;; Core registry database structure
(define-map vault-database-entries
  { registry-key: uint }
  {
    entry-title: (string-ascii 64),
    creator-address: principal,
    size-parameter: uint,
    creation-block: uint,
    descriptive-text: (string-ascii 128),
    tag-collection: (list 10 (string-ascii 32))
  }
)

;; =========================================
;; Internal Validation Mechanisms
;; =========================================

;; Registry entry existence verification protocol
(define-private (registry-entry-exists? (registry-key uint))
  (is-some (map-get? vault-database-entries { registry-key: registry-key }))
)

;; Creator authorization validation system
(define-private (validate-creator-authority? (registry-key uint) (creator-address principal))
  (match (map-get? vault-database-entries { registry-key: registry-key })
    entry-data (is-eq (get creator-address entry-data) creator-address)
    false
  )
)

;; Size parameter extraction utility
(define-private (extract-size-parameter (registry-key uint))
  (default-to u0 
    (get size-parameter 
      (map-get? vault-database-entries { registry-key: registry-key })
    )
  )
)

;; Tag collection validation framework
(define-private (validate-tag-collection? (tag-collection (list 10 (string-ascii 32))))
  (and
    (> (len tag-collection) u0)
    (<= (len tag-collection) u10)
    (is-eq (len (filter validate-individual-tag? tag-collection)) (len tag-collection))
  )
)

;; String parameter validation utility
(define-private (validate-string-parameter (string-value (string-ascii 64)) (min-bound uint) (max-bound uint))
  (and 
    (>= (len string-value) min-bound)
    (<= (len string-value) max-bound)
  )
)

;; Individual tag format verification
(define-private (validate-individual-tag? (tag-value (string-ascii 32)))
  (and 
    (> (len tag-value) u0)
    (< (len tag-value) u33)
  )
)

;; Registry counter increment mechanism
(define-private (increment-vault-counter)
  (let ((current-counter (var-get vault-registry-total)))
    (var-set vault-registry-total (+ current-counter u1))
    (ok current-counter)
  )
)

;; =========================================
;; Public Interface Functions
;; =========================================

;; Registry entry creation protocol
(define-public (create-vault-entry (entry-title (string-ascii 64)) (size-parameter uint) (descriptive-text (string-ascii 128)) (tag-collection (list 10 (string-ascii 32))))
  (let
    (
      (next-registry-id (+ (var-get vault-registry-total) u1))
    )
    ;; Parameter validation sequence
    (asserts! (and (> (len entry-title) u0) (< (len entry-title) u65)) FAILURE-INVALID-TITLE-FORMAT)
    (asserts! (and (> size-parameter u0) (< size-parameter u1000000000)) FAILURE-INVALID-SIZE-SPECIFICATION)
    (asserts! (and (> (len descriptive-text) u0) (< (len descriptive-text) u129)) FAILURE-INVALID-TITLE-FORMAT)
    (asserts! (validate-tag-collection? tag-collection) FAILURE-INVALID-TITLE-FORMAT)

    ;; Database entry insertion process
    (map-insert vault-database-entries
      { registry-key: next-registry-id }
      {
        entry-title: entry-title,
        creator-address: tx-sender,
        size-parameter: size-parameter,
        creation-block: block-height,
        descriptive-text: descriptive-text,
        tag-collection: tag-collection
      }
    )

    ;; Initial access permission establishment
    (map-insert access-control-matrix
      { registry-key: next-registry-id, authorized-principal: tx-sender }
      { access-granted: true }
    )

    ;; Counter synchronization
    (var-set vault-registry-total next-registry-id)
    (ok next-registry-id)
  )
)

;; Entry ownership transfer mechanism
(define-public (transfer-entry-ownership (registry-key uint) (new-creator principal))
  (let
    (
      (entry-data (unwrap! (map-get? vault-database-entries { registry-key: registry-key }) FAILURE-REGISTRY-ENTRY-MISSING))
    )
    (asserts! (registry-entry-exists? registry-key) FAILURE-REGISTRY-ENTRY-MISSING)
    (asserts! (is-eq (get creator-address entry-data) tx-sender) FAILURE-ACCESS-AUTHORIZATION-DENIED)

    ;; Ownership record modification
    (map-set vault-database-entries
      { registry-key: registry-key }
      (merge entry-data { creator-address: new-creator })
    )
    (ok true)
  )
)

;; Registry entry removal protocol
(define-public (remove-vault-entry (registry-key uint))
  (let
    (
      (entry-data (unwrap! (map-get? vault-database-entries { registry-key: registry-key }) FAILURE-REGISTRY-ENTRY-MISSING))
    )
    (asserts! (registry-entry-exists? registry-key) FAILURE-REGISTRY-ENTRY-MISSING)
    (asserts! (is-eq (get creator-address entry-data) tx-sender) FAILURE-ACCESS-AUTHORIZATION-DENIED)

    ;; Database record deletion
    (map-delete vault-database-entries { registry-key: registry-key })
    (ok true)
  )
)

;; Entry metadata modification system
(define-public (update-vault-metadata (registry-key uint) (new-title (string-ascii 64)) (new-size uint) (new-description (string-ascii 128)) (new-tags (list 10 (string-ascii 32))))
  (let
    (
      (entry-data (unwrap! (map-get? vault-database-entries { registry-key: registry-key }) FAILURE-REGISTRY-ENTRY-MISSING))
    )
    ;; Authorization and validation checks
    (asserts! (registry-entry-exists? registry-key) FAILURE-REGISTRY-ENTRY-MISSING)
    (asserts! (is-eq (get creator-address entry-data) tx-sender) FAILURE-ACCESS-AUTHORIZATION-DENIED)
    (asserts! (and (> (len new-title) u0) (< (len new-title) u65)) FAILURE-INVALID-TITLE-FORMAT)
    (asserts! (and (> new-size u0) (< new-size u1000000000)) FAILURE-INVALID-SIZE-SPECIFICATION)
    (asserts! (and (> (len new-description) u0) (< (len new-description) u129)) FAILURE-INVALID-TITLE-FORMAT)
    (asserts! (validate-tag-collection? new-tags) FAILURE-INVALID-TITLE-FORMAT)

    ;; Metadata update execution
    (map-set vault-database-entries
      { registry-key: registry-key }
      (merge entry-data { 
        entry-title: new-title, 
        size-parameter: new-size, 
        descriptive-text: new-description, 
        tag-collection: new-tags 
      })
    )
    (ok true)
  )
)

;; =========================================
;; Data Retrieval Interface Functions
;; =========================================

;; Descriptive text extraction utility
(define-public (get-entry-description (registry-key uint))
  (let
    (
      (entry-data (unwrap! (map-get? vault-database-entries { registry-key: registry-key }) FAILURE-REGISTRY-ENTRY-MISSING))
    )
    (ok (get descriptive-text entry-data))
  )
)

;; Tag count determination function
(define-public (calculate-tag-quantity (registry-key uint))
  (let
    (
      (entry-data (unwrap! (map-get? vault-database-entries { registry-key: registry-key }) FAILURE-REGISTRY-ENTRY-MISSING))
    )
    (ok (len (get tag-collection entry-data)))
  )
)

;; Access permission verification protocol
(define-public (check-access-authorization (registry-key uint) (authorized-principal principal))
  (let
    (
      (permission-record (map-get? access-control-matrix { registry-key: registry-key, authorized-principal: authorized-principal }))
    )
    (ok (is-some permission-record))
  )
)

;; Title format validation service
(define-public (validate-title-format (entry-title (string-ascii 64)))
  (ok (and (> (len entry-title) u0) (<= (len entry-title) u64)))
)

