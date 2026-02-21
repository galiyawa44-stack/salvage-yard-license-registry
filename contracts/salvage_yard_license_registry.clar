;; title: salvage_yard_license_registry
;; version: 1.0.0
;; summary: Smart contract for Salvage Yard License Registry

;; Error codes
(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant ERR-INVALID-INPUT u400)
(define-constant ERR-LICENSE-EXPIRED u403)

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; License registry map: license-id -> license-details
(define-map licenses
  { license-id: uint }
  {
    owner: principal,
    yard-name: (string-ascii 100),
    location: (string-ascii 200),
    issued-at: uint,
    expires-at: uint,
    status: (string-ascii 20),
    capacity: uint
  }
)

;; License counter
(define-data-var license-counter uint u0)

;; Ownership history map: license-id -> owner-principal
(define-map ownership-history
  { license-id: uint, block-height: uint }
  { previous-owner: principal }
)

;; Register a new salvage yard license
(define-public (register-license (yard-name (string-ascii 100)) (location (string-ascii 200)) (capacity uint) (duration uint))
  (let ((license-id (+ (var-get license-counter) u1)))
    (if (> capacity u0)
      (begin
        (map-set licenses
          { license-id: license-id }
          {
            owner: tx-sender,
            yard-name: yard-name,
            location: location,
            issued-at: burn-block-height,
            expires-at: (+ burn-block-height duration),
            status: "active",
            capacity: capacity
          }
        )
        (var-set license-counter license-id)
        (ok license-id)
      )
      (err ERR-INVALID-INPUT)
    )
  )
)

;; Renew an existing license
(define-public (renew-license (license-id uint) (duration uint))
  (let ((license (map-get? licenses { license-id: license-id })))
    (match license
      existing-license
        (if (is-eq (get owner existing-license) tx-sender)
          (begin
            (map-set licenses
              { license-id: license-id }
              (merge existing-license { expires-at: (+ burn-block-height duration), status: "active" })
            )
            (ok true)
          )
          (err ERR-UNAUTHORIZED)
        )
      (err ERR-NOT-FOUND)
    )
  )
)

;; Transfer license ownership
(define-public (transfer-license (license-id uint) (new-owner principal))
  (let ((license (map-get? licenses { license-id: license-id })))
    (match license
      existing-license
        (if (is-eq (get owner existing-license) tx-sender)
          (begin
            (map-set ownership-history
              { license-id: license-id, block-height: burn-block-height }
              { previous-owner: (get owner existing-license) }
            )
            (map-set licenses
              { license-id: license-id }
              (merge existing-license { owner: new-owner })
            )
            (ok true)
          )
          (err ERR-UNAUTHORIZED)
        )
      (err ERR-NOT-FOUND)
    )
  )
)

;; Suspend or revoke a license (owner only)
(define-public (update-license-status (license-id uint) (new-status (string-ascii 20)))
  (let ((license (map-get? licenses { license-id: license-id })))
    (match license
      existing-license
        (if (is-eq tx-sender (var-get contract-owner))
          (begin
            (map-set licenses
              { license-id: license-id }
              (merge existing-license { status: new-status })
            )
            (ok true)
          )
          (err ERR-UNAUTHORIZED)
        )
      (err ERR-NOT-FOUND)
    )
  )
)

;; Query license details
(define-read-only (get-license (license-id uint))
  (map-get? licenses { license-id: license-id })
)

;; Check if license is active and not expired
(define-read-only (is-license-valid (license-id uint))
  (let ((license (map-get? licenses { license-id: license-id })))
    (match license
      existing-license
        (and
          (is-eq (get status existing-license) "active")
          (> (get expires-at existing-license) burn-block-height)
        )
      false
    )
  )
)

;; Get total registered licenses
(define-read-only (get-total-licenses)
  (var-get license-counter)
)
