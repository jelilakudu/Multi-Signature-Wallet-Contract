(define-constant ERR_NOT_OWNER (err u100))
(define-constant ERR_ALREADY_CONFIRMED (err u101))
(define-constant ERR_TX_NOT_FOUND (err u102))
(define-constant ERR_TX_ALREADY_EXECUTED (err u103))
(define-constant ERR_INSUFFICIENT_CONFIRMATIONS (err u104))
(define-constant ERR_INVALID_THRESHOLD (err u105))
(define-constant ERR_INVALID_OWNER_COUNT (err u106))
(define-constant ERR_DUPLICATE_OWNER (err u107))
(define-constant ERR_ZERO_ADDRESS (err u108))
(define-constant ERR_INSUFFICIENT_BALANCE (err u109))
(define-constant ERR_TIME_LOCK_NOT_EXPIRED (err u110))
(define-constant ERR_INVALID_TIME_LOCK (err u111))
(define-constant ERR_TX_EXPIRED (err u112))
(define-constant ERR_TX_ALREADY_CANCELLED (err u113))
(define-constant ERR_INVALID_EXPIRATION_DURATION (err u114))
(define-constant ERR_INVALID_NEW_OWNER (err u200))
(define-constant ERR_TARGET_NOT_OWNER (err u201))
(define-constant ERR_REPLACEMENT_NOT_FOUND (err u202))

(define-data-var owner-count uint u0)
(define-data-var required-confirmations uint u0)
(define-data-var transaction-count uint u0)
(define-data-var time-lock-duration uint u144)
(define-data-var expiration-duration uint u2016)
(define-data-var replacement-count uint u0)

(define-map owners principal bool)
(define-map owner-index principal uint)
(define-map index-to-owner uint principal)

(define-map transactions
  uint
  {
    destination: principal,
    amount: uint,
    executed: bool,
    confirmation-count: uint,
    created-at: uint,
    executable-at: uint
  }
)

(define-map confirmations
  { tx-id: uint, owner: principal }
  bool
)

(define-map cancelled-transactions
  uint
  bool
)

(define-map owner-replacements
  uint
  {
    old-owner: principal,
    new-owner: principal,
    executed: bool,
    confirmation-count: uint,
    created-at: uint
  }
)

(define-map replacement-confirmations
  { req-id: uint, owner: principal }
  bool
)

(define-private (is-owner (address principal))
  (default-to false (map-get? owners address))
)

(define-private (get-confirmation (tx-id uint) (owner principal))
  (default-to false (map-get? confirmations { tx-id: tx-id, owner: owner }))
)

(define-private (is-confirmed (tx-id uint))
  (let
    (
      (tx (unwrap! (map-get? transactions tx-id) false))
      (required (var-get required-confirmations))
    )
    (>= (get confirmation-count tx) required)
  )
)

(define-read-only (get-execution-readiness (tx-id uint))
  (match (map-get? transactions tx-id)
    tx (let
      (
        (required (var-get required-confirmations))
        (conf (get confirmation-count tx))
        (executed (get executed tx))
        (executable-at (get executable-at tx))
        (created-at (get created-at tx))
        (expiration-window (var-get expiration-duration))
        (expiration-block (+ created-at expiration-window))
        (current stacks-block-height)
        (wallet-balance (stx-get-balance (as-contract tx-sender)))
        (amount (get amount tx))
        (is-cancelled (default-to false (map-get? cancelled-transactions tx-id)))
        (is-expired (>= current expiration-block))
        (time-lock-passed (>= current executable-at))
        (time-lock-remaining (if (>= current executable-at) u0 (- executable-at current)))
        (balance-sufficient (>= wallet-balance amount))
        (can-execute (and (>= conf required) (not executed) time-lock-passed (not is-expired) (not is-cancelled) balance-sufficient))
      )
      (some {
        exists: true,
        can-execute: can-execute,
        confirmations: conf,
        required: required,
        executed: executed,
        is-time-lock-expired: time-lock-passed,
        time-lock-remaining: time-lock-remaining,
        is-expired: is-expired,
        is-cancelled: is-cancelled,
        balance-sufficient: balance-sufficient
      })
    )
    none
  )
)

(define-private (is-time-lock-expired (tx-id uint))
  (let
    (
      (tx (unwrap! (map-get? transactions tx-id) false))
    )
    (>= stacks-block-height (get executable-at tx))
  )
)

(define-private (is-transaction-expired (tx-id uint))
  (let
    (
      (tx (unwrap! (map-get? transactions tx-id) false))
      (expiration-window (var-get expiration-duration))
      (expiration-block (+ (get created-at tx) expiration-window))
    )
    (>= stacks-block-height expiration-block)
  )
)

(define-private (is-transaction-cancelled (tx-id uint))
  (default-to false (map-get? cancelled-transactions tx-id))
)

(define-private (validate-owner-uniqueness (owner principal) (existing-owners (list 50 principal)))
  (is-eq (len (filter is-same-owner existing-owners)) u0)
)

(define-private (is-same-owner (target principal))
  (is-eq target tx-sender)
)

(define-private (add-owner-to-maps (owner principal) (index uint))
  (begin
    (map-set owners owner true)
    (map-set owner-index owner index)
    (map-set index-to-owner index owner)
    (var-set owner-count (+ (var-get owner-count) u1))
  )
)

(define-public (initialize (initial-owners (list 50 principal)) (required uint))
  (let
    (
      (owner-list-length (len initial-owners))
    )
    (asserts! (> owner-list-length u0) ERR_INVALID_OWNER_COUNT)
    (asserts! (<= owner-list-length u50) ERR_INVALID_OWNER_COUNT)
    (asserts! (> required u0) ERR_INVALID_THRESHOLD)
    (asserts! (<= required owner-list-length) ERR_INVALID_THRESHOLD)
    (asserts! (is-eq (var-get owner-count) u0) ERR_INVALID_OWNER_COUNT)
    
    (var-set required-confirmations required)
    (fold add-owner-with-index initial-owners u0)
    (ok true)
  )
)

(define-private (add-owner-with-index (owner principal) (index uint))
  (if (or (is-eq owner 'SP000000000000000000002Q6VF78) (is-owner owner))
    index
    (begin
      (add-owner-to-maps owner index)
      (+ index u1)
    )
  )
)

(define-public (submit-transaction (destination principal) (amount uint))
  (let
    (
      (tx-id (var-get transaction-count))
      (current-block stacks-block-height)
      (time-lock (var-get time-lock-duration))
    )
    (asserts! (is-owner tx-sender) ERR_NOT_OWNER)
    (asserts! (not (is-eq destination 'SP000000000000000000002Q6VF78)) ERR_ZERO_ADDRESS)
    (asserts! (> amount u0) ERR_INSUFFICIENT_BALANCE)
    
    (map-set transactions tx-id
      {
        destination: destination,
        amount: amount,
        executed: false,
        confirmation-count: u0,
        created-at: current-block,
        executable-at: (+ current-block time-lock)
      }
    )
    
    (var-set transaction-count (+ tx-id u1))
    (ok tx-id)
  )
)

(define-public (confirm-transaction (tx-id uint))
  (let
    (
      (tx (unwrap! (map-get? transactions tx-id) ERR_TX_NOT_FOUND))
      (already-confirmed (get-confirmation tx-id tx-sender))
    )
    (asserts! (is-owner tx-sender) ERR_NOT_OWNER)
    (asserts! (not already-confirmed) ERR_ALREADY_CONFIRMED)
    (asserts! (not (get executed tx)) ERR_TX_ALREADY_EXECUTED)
    
    (map-set confirmations { tx-id: tx-id, owner: tx-sender } true)
    (map-set transactions tx-id
      (merge tx { confirmation-count: (+ (get confirmation-count tx) u1) })
    )
    
    (ok true)
  )
)

(define-public (revoke-confirmation (tx-id uint))
  (let
    (
      (tx (unwrap! (map-get? transactions tx-id) ERR_TX_NOT_FOUND))
      (is-confirmed-by-sender (get-confirmation tx-id tx-sender))
    )
    (asserts! (is-owner tx-sender) ERR_NOT_OWNER)
    (asserts! is-confirmed-by-sender ERR_ALREADY_CONFIRMED)
    (asserts! (not (get executed tx)) ERR_TX_ALREADY_EXECUTED)
    
    (map-delete confirmations { tx-id: tx-id, owner: tx-sender })
    (map-set transactions tx-id
      (merge tx { confirmation-count: (- (get confirmation-count tx) u1) })
    )
    
    (ok true)
  )
)

(define-public (execute-transaction (tx-id uint))
  (let
    (
      (tx (unwrap! (map-get? transactions tx-id) ERR_TX_NOT_FOUND))
    )
    (asserts! (is-owner tx-sender) ERR_NOT_OWNER)
    (asserts! (not (get executed tx)) ERR_TX_ALREADY_EXECUTED)
    (asserts! (not (is-transaction-cancelled tx-id)) ERR_TX_EXPIRED)
    (asserts! (not (is-transaction-expired tx-id)) ERR_TX_EXPIRED)
    (asserts! (is-confirmed tx-id) ERR_INSUFFICIENT_CONFIRMATIONS)
    (asserts! (is-time-lock-expired tx-id) ERR_TIME_LOCK_NOT_EXPIRED)
    (asserts! (>= (stx-get-balance (as-contract tx-sender)) (get amount tx)) ERR_INSUFFICIENT_BALANCE)

    (map-set transactions tx-id
      (merge tx { executed: true })
    )

    (as-contract (stx-transfer? (get amount tx) tx-sender (get destination tx)))
  )
)

(define-public (deposit)
  (stx-transfer? (stx-get-balance tx-sender) tx-sender (as-contract tx-sender))
)

(define-read-only (get-owners)
  (let
    (
      (count (var-get owner-count))
    )
    (map get-owner-by-index (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20 u21 u22 u23 u24 u25 u26 u27 u28 u29 u30 u31 u32 u33 u34 u35 u36 u37 u38 u39 u40 u41 u42 u43 u44 u45 u46 u47 u48 u49))
  )
)

(define-private (get-owner-by-index (index uint))
  (if (< index (var-get owner-count))
    (map-get? index-to-owner index)
    none
  )
)

(define-read-only (get-owner-count)
  (var-get owner-count)
)

(define-read-only (get-required-confirmations)
  (var-get required-confirmations)
)

(define-read-only (get-transaction-count)
  (var-get transaction-count)
)

(define-read-only (get-transaction (tx-id uint))
  (map-get? transactions tx-id)
)

(define-read-only (is-confirmed-by (tx-id uint) (owner principal))
  (get-confirmation tx-id owner)
)

(define-read-only (get-wallet-balance)
  (stx-get-balance (as-contract tx-sender))
)

(define-read-only (is-transaction-confirmed (tx-id uint))
  (is-confirmed tx-id)
)

(define-read-only (get-confirmation-count (tx-id uint))
  (match (map-get? transactions tx-id)
    tx (get confirmation-count tx)
    u0
  )
)

(define-public (set-time-lock-duration (new-duration uint))
  (let
    (
      (tx-id (var-get transaction-count))
    )
    (asserts! (is-owner tx-sender) ERR_NOT_OWNER)
    (asserts! (> new-duration u0) ERR_INVALID_TIME_LOCK)
    (asserts! (<= new-duration u1008) ERR_INVALID_TIME_LOCK)

    (var-set time-lock-duration new-duration)
    (ok true)
  )
)

(define-public (set-expiration-duration (new-duration uint))
  (begin
    (asserts! (is-owner tx-sender) ERR_NOT_OWNER)
    (asserts! (> new-duration u0) ERR_INVALID_EXPIRATION_DURATION)
    (asserts! (<= new-duration u10080) ERR_INVALID_EXPIRATION_DURATION)

    (var-set expiration-duration new-duration)
    (ok true)
  )
)

(define-public (cancel-expired-transaction (tx-id uint))
  (let
    (
      (tx (unwrap! (map-get? transactions tx-id) ERR_TX_NOT_FOUND))
    )
    (asserts! (is-owner tx-sender) ERR_NOT_OWNER)
    (asserts! (not (get executed tx)) ERR_TX_ALREADY_EXECUTED)
    (asserts! (not (is-transaction-cancelled tx-id)) ERR_TX_ALREADY_CANCELLED)
    (asserts! (is-transaction-expired tx-id) ERR_TX_EXPIRED)

    (map-set cancelled-transactions tx-id true)
    (ok true)
  )
)

(define-read-only (get-time-lock-duration)
  (var-get time-lock-duration)
)

(define-read-only (get-transaction-time-lock (tx-id uint))
  (match (map-get? transactions tx-id)
    tx (some { 
      created-at: (get created-at tx),
      executable-at: (get executable-at tx),
      is-executable: (>= stacks-block-height (get executable-at tx))
    })
    none
  )
)

(define-read-only (is-executable (tx-id uint))
  (match (map-get? transactions tx-id)
    tx (and
      (>= (get confirmation-count tx) (var-get required-confirmations))
      (not (get executed tx))
      (>= stacks-block-height (get executable-at tx))
    )
    false
  )
)

(define-read-only (get-expiration-duration)
  (var-get expiration-duration)
)

(define-read-only (is-transaction-expired-read (tx-id uint))
  (match (map-get? transactions tx-id)
    tx (let
      (
        (expiration-window (var-get expiration-duration))
        (expiration-block (+ (get created-at tx) expiration-window))
      )
      (>= stacks-block-height expiration-block)
    )
    false
  )
)

(define-read-only (is-transaction-cancelled-read (tx-id uint))
  (default-to false (map-get? cancelled-transactions tx-id))
)

(define-read-only (get-transaction-expiration-info (tx-id uint))
  (match (map-get? transactions tx-id)
    tx (some {
      created-at: (get created-at tx),
      expiration-block: (+ (get created-at tx) (var-get expiration-duration)),
      is-expired: (>= stacks-block-height (+ (get created-at tx) (var-get expiration-duration))),
      is-cancelled: (is-transaction-cancelled tx-id)
    })
    none
  )
)


(define-public (request-owner-replacement (old-owner principal) (new-owner principal))
  (let
    (
      (req-id (var-get replacement-count))
    )
    (asserts! (is-owner tx-sender) ERR_NOT_OWNER)
    (asserts! (is-owner old-owner) ERR_TARGET_NOT_OWNER)
    (asserts! (not (is-owner new-owner)) ERR_INVALID_NEW_OWNER)
    (asserts! (not (is-eq new-owner 'SP000000000000000000002Q6VF78)) ERR_INVALID_NEW_OWNER)
    
    (map-set owner-replacements req-id
      {
        old-owner: old-owner,
        new-owner: new-owner,
        executed: false,
        confirmation-count: u0,
        created-at: stacks-block-height
      }
    )
    (var-set replacement-count (+ req-id u1))
    (ok req-id)
  )
)

(define-public (confirm-replacement (req-id uint))
  (let
    (
      (req (unwrap! (map-get? owner-replacements req-id) ERR_REPLACEMENT_NOT_FOUND))
      (already-confirmed (default-to false (map-get? replacement-confirmations { req-id: req-id, owner: tx-sender })))
    )
    (asserts! (is-owner tx-sender) ERR_NOT_OWNER)
    (asserts! (not already-confirmed) ERR_ALREADY_CONFIRMED)
    (asserts! (not (get executed req)) ERR_TX_ALREADY_EXECUTED)
    
    (map-set replacement-confirmations { req-id: req-id, owner: tx-sender } true)
    (map-set owner-replacements req-id
      (merge req { confirmation-count: (+ (get confirmation-count req) u1) })
    )
    (ok true)
  )
)

(define-public (revoke-replacement (req-id uint))
  (let
    (
      (req (unwrap! (map-get? owner-replacements req-id) ERR_REPLACEMENT_NOT_FOUND))
      (already-confirmed (default-to false (map-get? replacement-confirmations { req-id: req-id, owner: tx-sender })))
    )
    (asserts! (is-owner tx-sender) ERR_NOT_OWNER)
    (asserts! already-confirmed ERR_TX_NOT_FOUND)
    (asserts! (not (get executed req)) ERR_TX_ALREADY_EXECUTED)
    
    (map-delete replacement-confirmations { req-id: req-id, owner: tx-sender })
    (map-set owner-replacements req-id
      (merge req { confirmation-count: (- (get confirmation-count req) u1) })
    )
    (ok true)
  )
)

(define-public (finalize-replacement (req-id uint))
  (let
    (
      (req (unwrap! (map-get? owner-replacements req-id) ERR_REPLACEMENT_NOT_FOUND))
      (required (var-get required-confirmations))
      (old-owner (get old-owner req))
      (new-owner (get new-owner req))
      (old-index (unwrap! (map-get? owner-index old-owner) ERR_TARGET_NOT_OWNER))
    )
    (asserts! (is-owner tx-sender) ERR_NOT_OWNER)
    (asserts! (not (get executed req)) ERR_TX_ALREADY_EXECUTED)
    (asserts! (>= (get confirmation-count req) required) ERR_INSUFFICIENT_CONFIRMATIONS)
    (asserts! (is-owner old-owner) ERR_TARGET_NOT_OWNER)
    
    (map-set owner-replacements req-id (merge req { executed: true }))
    
    (map-delete owners old-owner)
    (map-delete owner-index old-owner)
    
    (map-set owners new-owner true)
    (map-set owner-index new-owner old-index)
    (map-set index-to-owner old-index new-owner)
    
    (ok true)
  )
)

(define-read-only (get-replacement-request (req-id uint))
  (map-get? owner-replacements req-id)
)

(define-read-only (is-replacement-confirmed (req-id uint) (owner principal))
  (default-to false (map-get? replacement-confirmations { req-id: req-id, owner: owner }))
)

(define-public (batch-confirm-transactions (tx-ids (list 20 uint)))
  (begin
    (asserts! (is-owner tx-sender) ERR_NOT_OWNER)
    (fold confirm-transaction-iter tx-ids (ok true))
  )
)

(define-private (confirm-transaction-iter (tx-id uint) (previous-result (response bool uint)))
  (match previous-result
    prev-ok (confirm-transaction tx-id)
    prev-err previous-result
  )
)
