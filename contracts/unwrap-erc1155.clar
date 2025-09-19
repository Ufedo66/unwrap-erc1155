;; unwrap-erc1155
;;
;; A secure Clarity smart contract for managing ERC1155 token unwrapping
;; and transformation on the Stacks blockchain. 

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-TOKEN-NOT-REGISTERED (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-UNWRAP-FAILED (err u103))
(define-constant ERR-TRANSFER-FAILED (err u104))

;; Data space definitions

;; Tracks token balances for each owner
(define-map token-balances
  {
    owner: principal,
    token-id: uint
  }
  uint  ;; Balance of the token
)

;; Stores unwrapping history
(define-map unwrapping-history
  {
    owner: principal,
    token-id: uint,
    timestamp: uint
  }
  {
    amount: uint,
    transaction-hash: (buff 32)
  }
)

;; Private functions

;; Updates token balance for an owner
(define-private (update-token-balance 
    (owner principal) 
    (token-id uint) 
    (amount uint)
    (is-adding bool))
  (let (
    (current-balance (default-to u0 (map-get? token-balances {owner: owner, token-id: token-id})))
    (new-balance (if is-adding 
                     (+ current-balance amount)
                     (- current-balance amount)))
  )
    (if (> new-balance u0)
        (map-set token-balances {owner: owner, token-id: token-id} new-balance)
        (map-delete token-balances {owner: owner, token-id: token-id})
    )
    true
  )
)

;; Records unwrapping transaction
(define-private (log-unwrap-transaction 
    (owner principal) 
    (token-id uint) 
    (amount uint)
    (transaction-hash (buff 32)))
  (map-set unwrapping-history 
    {
      owner: owner, 
      token-id: token-id, 
      timestamp: block-height
    }
    {
      amount: amount,
      transaction-hash: transaction-hash
    }
  )
)

;; Public functions

;; Unwraps a specified amount of tokens
(define-public (unwrap-token 
    (token-id uint) 
    (amount uint)
    (transaction-hash (buff 32)))
  (let (
    (caller tx-sender)
  )
    ;; Validate input amount
    (asserts! (> amount u0) ERR-UNWRAP-FAILED)
    
    ;; Optional: Add external validation logic here
    
    ;; Update token balance
    (update-token-balance caller token-id amount true)
    
    ;; Log the unwrapping transaction
    (log-unwrap-transaction caller token-id amount transaction-hash)
    
    (ok true)
  )
)

;; Transfers unwrapped tokens
(define-public (transfer-unwrapped-token 
    (recipient principal)
    (token-id uint)
    (amount uint))
  (let (
    (sender tx-sender)
    (current-balance (default-to u0 (map-get? token-balances {owner: sender, token-id: token-id})))
  )
    ;; Validate transfer
    (asserts! (>= current-balance amount) ERR-INSUFFICIENT-BALANCE)
    
    ;; Update sender's balance
    (update-token-balance sender token-id amount false)
    
    ;; Update recipient's balance
    (update-token-balance recipient token-id amount true)
    
    (ok true)
  )
)

;; Read-only functions

;; Gets token balance for an owner
(define-read-only (get-token-balance (owner principal) (token-id uint))
  (default-to u0 (map-get? token-balances {owner: owner, token-id: token-id}))
)

;; Retrieves unwrapping history for an owner
(define-read-only (get-unwrapping-history (owner principal))
  (filter 
    (lambda (entry) 
      (is-eq (get owner entry) owner)
    )
    (map-keys unwrapping-history)
  )
)

;; Optional: Verification function for transaction authenticity
(define-read-only (verify-unwrap-transaction 
    (owner principal)
    (token-id uint)
    (timestamp uint)
    (expected-hash (buff 32)))
  (let (
    (transaction-entry (map-get? unwrapping-history 
      {
        owner: owner, 
        token-id: token-id, 
        timestamp: timestamp
      }
    ))
  )
    (and
      (is-some transaction-entry)
      (is-eq expected-hash 
        (get transaction-hash (unwrap-panic transaction-entry))
      )
    )
  )
)