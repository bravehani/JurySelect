
;; title: JurySelect
;; version: 1.0.0
;; summary: A voting system smart contract for jury selection and verdict systems
;; description: This contract manages jury selection, voting processes, and verdict recording for legal proceedings

;; traits
;;

;; token definitions
;;

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-phase (err u104))
(define-constant err-already-voted (err u105))
(define-constant err-not-juror (err u106))
(define-constant err-case-not-active (err u107))
(define-constant err-voting-closed (err u108))

;; Jury selection phases
(define-constant phase-registration u0)
(define-constant phase-selection u1)
(define-constant phase-deliberation u2)
(define-constant phase-closed u3)

;; data vars
(define-data-var case-counter uint u0)

;; data maps
;; Cases storage
(define-map cases
  { case-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    judge: principal,
    phase: uint,
    jury-size: uint,
    selected-jurors: (list 12 principal),
    created-at: uint,
    voting-deadline: uint
  }
)

;; Jury pool for each case
(define-map jury-pool
  { case-id: uint, candidate: principal }
  {
    registered-at: uint,
    selected: bool,
    reason: (optional (string-ascii 200))
  }
)

;; Votes for verdicts
(define-map votes
  { case-id: uint, juror: principal }
  {
    vote: bool, ;; true = guilty, false = not guilty
    cast-at: uint,
    reasoning: (optional (string-ascii 300))
  }
)

;; Case verdicts
(define-map verdicts
  { case-id: uint }
  {
    guilty-votes: uint,
    not-guilty-votes: uint,
    final-verdict: (optional bool),
    decided-at: (optional uint)
  }
)

;; public functions

;; Create a new case
(define-public (create-case (title (string-ascii 100)) (description (string-ascii 500)) (jury-size uint) (voting-duration uint))
  (let
    (
      (case-id (+ (var-get case-counter) u1))
      (current-time block-height)
    )
    (asserts! (<= jury-size u12) (err u109)) ;; Max 12 jurors
    (asserts! (> jury-size u0) (err u110)) ;; At least 1 juror
    (map-set cases
      { case-id: case-id }
      {
        title: title,
        description: description,
        judge: tx-sender,
        phase: phase-registration,
        jury-size: jury-size,
        selected-jurors: (list),
        created-at: current-time,
        voting-deadline: (+ current-time voting-duration)
      }
    )
    (map-set verdicts
      { case-id: case-id }
      {
        guilty-votes: u0,
        not-guilty-votes: u0,
        final-verdict: none,
        decided-at: none
      }
    )
    (var-set case-counter case-id)
    (ok case-id)
  )
)

;; Register for jury duty
(define-public (register-for-jury (case-id uint))
  (let
    (
      (case-info (unwrap! (map-get? cases { case-id: case-id }) err-not-found))
    )
    (asserts! (is-eq (get phase case-info) phase-registration) err-invalid-phase)
    (asserts! (is-none (map-get? jury-pool { case-id: case-id, candidate: tx-sender })) err-already-exists)
    (map-set jury-pool
      { case-id: case-id, candidate: tx-sender }
      {
        registered-at: block-height,
        selected: false,
        reason: none
      }
    )
    (ok true)
  )
)

;; Judge selects jurors from the pool
(define-public (select-jurors (case-id uint) (selected-jurors (list 12 principal)))
  (let
    (
      (case-info (unwrap! (map-get? cases { case-id: case-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get judge case-info)) err-unauthorized)
    (asserts! (is-eq (get phase case-info) phase-registration) err-invalid-phase)
    (asserts! (is-eq (len selected-jurors) (get jury-size case-info)) (err u111))

    ;; Update case with selected jurors and move to deliberation phase
    (map-set cases
      { case-id: case-id }
      (merge case-info {
        selected-jurors: selected-jurors,
        phase: phase-deliberation
      })
    )

    ;; Mark selected jurors in jury pool
    (try! (mark-jurors-selected case-id selected-jurors))
    (ok true)
  )
)

;; Cast a vote (for selected jurors only)
(define-public (cast-vote (case-id uint) (vote bool) (reasoning (optional (string-ascii 300))))
  (let
    (
      (case-info (unwrap! (map-get? cases { case-id: case-id }) err-not-found))
      (verdict-info (unwrap! (map-get? verdicts { case-id: case-id }) err-not-found))
    )
    (asserts! (is-eq (get phase case-info) phase-deliberation) err-invalid-phase)
    (asserts! (< block-height (get voting-deadline case-info)) err-voting-closed)
    (asserts! (is-some (index-of (get selected-jurors case-info) tx-sender)) err-not-juror)
    (asserts! (is-none (map-get? votes { case-id: case-id, juror: tx-sender })) err-already-voted)

    ;; Record the vote
    (map-set votes
      { case-id: case-id, juror: tx-sender }
      {
        vote: vote,
        cast-at: block-height,
        reasoning: reasoning
      }
    )

    ;; Update vote counts
    (let
      (
        (new-guilty-votes (if vote (+ (get guilty-votes verdict-info) u1) (get guilty-votes verdict-info)))
        (new-not-guilty-votes (if vote (get not-guilty-votes verdict-info) (+ (get not-guilty-votes verdict-info) u1)))
        (total-votes (+ new-guilty-votes new-not-guilty-votes))
        (jury-size (get jury-size case-info))
      )
      (map-set verdicts
        { case-id: case-id }
        (merge verdict-info {
          guilty-votes: new-guilty-votes,
          not-guilty-votes: new-not-guilty-votes
        })
      )

      ;; Check if all jurors have voted and finalize verdict
      (if (is-eq total-votes jury-size)
        (finalize-verdict case-id new-guilty-votes new-not-guilty-votes jury-size)
        (ok true)
      )
    )
  )
)

;; Judge can manually close voting and finalize verdict
(define-public (close-voting (case-id uint))
  (let
    (
      (case-info (unwrap! (map-get? cases { case-id: case-id }) err-not-found))
      (verdict-info (unwrap! (map-get? verdicts { case-id: case-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get judge case-info)) err-unauthorized)
    (asserts! (is-eq (get phase case-info) phase-deliberation) err-invalid-phase)

    (let
      (
        (guilty-votes (get guilty-votes verdict-info))
        (not-guilty-votes (get not-guilty-votes verdict-info))
        (jury-size (get jury-size case-info))
      )
      (finalize-verdict case-id guilty-votes not-guilty-votes jury-size)
    )
  )
)

;; read only functions

;; Get case information
(define-read-only (get-case (case-id uint))
  (map-get? cases { case-id: case-id })
)

;; Get jury pool member info
(define-read-only (get-jury-pool-member (case-id uint) (candidate principal))
  (map-get? jury-pool { case-id: case-id, candidate: candidate })
)

;; Get vote information
(define-read-only (get-vote (case-id uint) (juror principal))
  (map-get? votes { case-id: case-id, juror: juror })
)

;; Get verdict information
(define-read-only (get-verdict (case-id uint))
  (map-get? verdicts { case-id: case-id })
)

;; Get current case counter
(define-read-only (get-case-counter)
  (var-get case-counter)
)

;; Check if user is selected juror for a case
(define-read-only (is-selected-juror (case-id uint) (user principal))
  (match (map-get? cases { case-id: case-id })
    case-info (is-some (index-of (get selected-jurors case-info) user))
    false
  )
)

;; private functions

;; Mark selected jurors in the jury pool
(define-private (mark-jurors-selected (case-id uint) (jurors (list 12 principal)))
  (fold mark-single-juror-selected jurors (ok case-id))
)

;; Helper function to mark a single juror as selected
(define-private (mark-single-juror-selected (juror principal) (result (response uint uint)))
  (match result
    case-id
      (match (map-get? jury-pool { case-id: case-id, candidate: juror })
        pool-info
          (begin
            (map-set jury-pool
              { case-id: case-id, candidate: juror }
              (merge pool-info { selected: true })
            )
            (ok case-id)
          )
        (ok case-id)
      )
    error (err error)
  )
)

;; Finalize the verdict based on votes
(define-private (finalize-verdict (case-id uint) (guilty-votes uint) (not-guilty-votes uint) (jury-size uint))
  (let
    (
      (case-info (unwrap! (map-get? cases { case-id: case-id }) err-not-found))
      (verdict-info (unwrap! (map-get? verdicts { case-id: case-id }) err-not-found))
      (majority-needed (/ (+ jury-size u1) u2)) ;; More than half
      (final-verdict (> guilty-votes majority-needed))
    )
    ;; Update case to closed phase
    (map-set cases
      { case-id: case-id }
      (merge case-info { phase: phase-closed })
    )

    ;; Update verdict with final decision
    (map-set verdicts
      { case-id: case-id }
      (merge verdict-info {
        final-verdict: (some final-verdict),
        decided-at: (some block-height)
      })
    )
    (ok true)
  )
)
