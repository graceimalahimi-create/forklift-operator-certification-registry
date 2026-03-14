;; title: forklift_operator_certification_registry
;; version: 1.0.0
;; summary: Smart contract for Forklift Operator Certification Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-ALREADY-CERTIFIED u409)
(define-constant ERR-EXPIRED u410)
(define-constant ERR-INVALID-INPUT u400)

(define-constant CONTRACT-OWNER tx-sender)
(define-constant CERT-VALIDITY-BLOCKS u52560)

(define-map operators
  { operator-id: principal }
  {
    name: (string-ascii 100),
    license-number: (string-ascii 50),
    certification-level: uint,
    certified-at: uint,
    expires-at: uint,
    status: (string-ascii 20),
    employer: (string-ascii 100)
  }
)

(define-map certifications
  { cert-id: uint }
  {
    operator: principal,
    issued-by: principal,
    issued-at: uint,
    valid-until: uint,
    cert-type: (string-ascii 50)
  }
)

(define-data-var next-cert-id uint u0)
(define-data-var total-operators uint u0)

(define-public (register-operator (operator-id principal) (name (string-ascii 100)) (license (string-ascii 50)) (level uint) (employer (string-ascii 100)))
  (begin
    (asserts! (or (is-eq tx-sender CONTRACT-OWNER) (is-eq tx-sender operator-id)) (err ERR-UNAUTHORIZED))
    (asserts! (is-none (map-get? operators { operator-id: operator-id })) (err ERR-ALREADY-CERTIFIED))
    (map-set operators
      { operator-id: operator-id }
      {
        name: name,
        license-number: license,
        certification-level: level,
        certified-at: burn-block-height,
        expires-at: (+ burn-block-height CERT-VALIDITY-BLOCKS),
        status: "active",
        employer: employer
      }
    )
    (var-set total-operators (+ (var-get total-operators) u1))
    (ok u200)
  )
)

(define-public (issue-certification (operator principal) (cert-type (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (asserts! (is-some (map-get? operators { operator-id: operator })) (err ERR-NOT-FOUND))
    (let
      ((cert-id (var-get next-cert-id)))
      (map-set certifications
        { cert-id: cert-id }
        {
          operator: operator,
          issued-by: tx-sender,
          issued-at: burn-block-height,
          valid-until: (+ burn-block-height CERT-VALIDITY-BLOCKS),
          cert-type: cert-type
        }
      )
      (var-set next-cert-id (+ cert-id u1))
      (ok cert-id)
    )
  )
)

(define-public (renew-certification (operator-id principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (let
      ((operator-data (map-get? operators { operator-id: operator-id })))
      (asserts! (is-some operator-data) (err ERR-NOT-FOUND))
      (map-set operators
        { operator-id: operator-id }
        (merge (unwrap! operator-data (err ERR-NOT-FOUND))
          { expires-at: (+ burn-block-height CERT-VALIDITY-BLOCKS), status: "active" }
        )
      )
      (ok u200)
    )
  )
)

(define-public (revoke-certification (operator-id principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (let
      ((operator-data (map-get? operators { operator-id: operator-id })))
      (asserts! (is-some operator-data) (err ERR-NOT-FOUND))
      (map-set operators
        { operator-id: operator-id }
        (merge (unwrap! operator-data (err ERR-NOT-FOUND))
          { status: "revoked" }
        )
      )
      (ok u200)
    )
  )
)

(define-read-only (get-operator-details (operator-id principal))
  (map-get? operators { operator-id: operator-id })
)

(define-read-only (is-certified (operator-id principal))
  (match (map-get? operators { operator-id: operator-id })
    operator-data (and (is-eq (get status operator-data) "active") (< burn-block-height (get expires-at operator-data)))
    false
  )
)

(define-read-only (get-certification (cert-id uint))
  (map-get? certifications { cert-id: cert-id })
)
