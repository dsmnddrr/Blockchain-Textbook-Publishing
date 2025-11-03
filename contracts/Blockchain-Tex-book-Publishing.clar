(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-price (err u104))
(define-constant err-insufficient-payment (err u105))
(define-constant err-transfer-failed (err u106))
(define-constant err-wishlist-exists (err u107))
(define-constant err-wishlist-not-found (err u108))

(define-constant err-referral-exists (err u113))
(define-constant err-invalid-commission (err u114))
(define-constant err-self-referral (err u115))

(define-constant err-sale-exists (err u116))
(define-constant err-sale-not-found (err u117))
(define-constant err-invalid-sale-params (err u118))
(define-constant err-sale-expired (err u119))

(define-data-var default-referral-commission uint u10)

(define-data-var next-textbook-id uint u1)
(define-data-var platform-fee-percentage uint u5)

(define-map textbooks
  { textbook-id: uint }
  {
    title: (string-ascii 100),
    author: principal,
    description: (string-ascii 500),
    content-hash: (string-ascii 64),
    price: uint,
    is-free: bool,
    created-at: uint,
    total-downloads: uint,
    total-earnings: uint,
    is-active: bool
  }
)

(define-map user-purchases
  { user: principal, textbook-id: uint }
  {
    purchased-at: uint,
    price-paid: uint
  }
)

(define-map author-stats
  { author: principal }
  {
    total-textbooks: uint,
    total-earnings: uint,
    total-downloads: uint
  }
)

(define-map textbook-reviews
  { textbook-id: uint, reviewer: principal }
  {
    rating: uint,
    review-text: (string-ascii 300),
    created-at: uint
  }
)

(define-map textbook-ratings
  { textbook-id: uint }
  {
    total-ratings: uint,
    sum-ratings: uint,
    average-rating: uint
  }
)

(define-public (publish-textbook (title (string-ascii 100)) (description (string-ascii 500)) (content-hash (string-ascii 64)) (price uint) (is-free bool))
  (let
    (
      (textbook-id (var-get next-textbook-id))
      (current-stacks-block-height stacks-block-height)
    )
    (asserts! (> (len title) u0) err-not-found)
    (asserts! (> (len content-hash) u0) err-not-found)
    (asserts! (or is-free (> price u0)) err-invalid-price)
    
    (map-set textbooks
      { textbook-id: textbook-id }
      {
        title: title,
        author: tx-sender,
        description: description,
        content-hash: content-hash,
        price: price,
        is-free: is-free,
        created-at: current-stacks-block-height,
        total-downloads: u0,
        total-earnings: u0,
        is-active: true
      }
    )
    
    (let
      (
        (current-stats (default-to
          { total-textbooks: u0, total-earnings: u0, total-downloads: u0 }
          (map-get? author-stats { author: tx-sender })
        ))
      )
      (map-set author-stats
        { author: tx-sender }
        {
          total-textbooks: (+ (get total-textbooks current-stats) u1),
          total-earnings: (get total-earnings current-stats),
          total-downloads: (get total-downloads current-stats)
        }
      )
    )
    
    (var-set next-textbook-id (+ textbook-id u1))
    (ok textbook-id)
  )
)

(define-public (purchase-textbook (textbook-id uint))
  (let
    (
      (textbook (unwrap! (map-get? textbooks { textbook-id: textbook-id }) err-not-found))
      (price (get price textbook))
      (author (get author textbook))
      (platform-fee (/ (* price (var-get platform-fee-percentage)) u100))
      (author-payment (- price platform-fee))
    )
    (asserts! (get is-active textbook) err-not-found)
    (asserts! (not (get is-free textbook)) err-invalid-price)
    (asserts! (is-none (map-get? user-purchases { user: tx-sender, textbook-id: textbook-id })) err-already-exists)
    
    (try! (stx-transfer? price tx-sender contract-owner))
    (try! (stx-transfer? author-payment contract-owner author))
    
    (map-set user-purchases
      { user: tx-sender, textbook-id: textbook-id }
      {
        purchased-at: stacks-block-height,
        price-paid: price
      }
    )
    
    (map-set textbooks
      { textbook-id: textbook-id }
      (merge textbook {
        total-downloads: (+ (get total-downloads textbook) u1),
        total-earnings: (+ (get total-earnings textbook) price)
      })
    )
    
    (let
      (
        (author-current-stats (default-to
          { total-textbooks: u0, total-earnings: u0, total-downloads: u0 }
          (map-get? author-stats { author: author })
        ))
      )
      (map-set author-stats
        { author: author }
        {
          total-textbooks: (get total-textbooks author-current-stats),
          total-earnings: (+ (get total-earnings author-current-stats) author-payment),
          total-downloads: (+ (get total-downloads author-current-stats) u1)
        }
      )
    )
    
    (ok true)
  )
)

(define-public (download-free-textbook (textbook-id uint))
  (let
    (
      (textbook (unwrap! (map-get? textbooks { textbook-id: textbook-id }) err-not-found))
      (author (get author textbook))
    )
    (asserts! (get is-active textbook) err-not-found)
    (asserts! (get is-free textbook) err-invalid-price)
    
    (map-set user-purchases
      { user: tx-sender, textbook-id: textbook-id }
      {
        purchased-at: stacks-block-height,
        price-paid: u0
      }
    )
    
    (map-set textbooks
      { textbook-id: textbook-id }
      (merge textbook {
        total-downloads: (+ (get total-downloads textbook) u1)
      })
    )
    
    (let
      (
        (author-current-stats (default-to
          { total-textbooks: u0, total-earnings: u0, total-downloads: u0 }
          (map-get? author-stats { author: author })
        ))
      )
      (map-set author-stats
        { author: author }
        {
          total-textbooks: (get total-textbooks author-current-stats),
          total-earnings: (get total-earnings author-current-stats),
          total-downloads: (+ (get total-downloads author-current-stats) u1)
        }
      )
    )
    
    (ok true)
  )
)

(define-public (add-review (textbook-id uint) (rating uint) (review-text (string-ascii 300)))
  (let
    (
      (textbook (unwrap! (map-get? textbooks { textbook-id: textbook-id }) err-not-found))
      (purchase (unwrap! (map-get? user-purchases { user: tx-sender, textbook-id: textbook-id }) err-unauthorized))
    )
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-price)
    (asserts! (is-none (map-get? textbook-reviews { textbook-id: textbook-id, reviewer: tx-sender })) err-already-exists)
    
    (map-set textbook-reviews
      { textbook-id: textbook-id, reviewer: tx-sender }
      {
        rating: rating,
        review-text: review-text,
        created-at: stacks-block-height
      }
    )
    
    (let
      (
        (current-ratings (default-to
          { total-ratings: u0, sum-ratings: u0, average-rating: u0 }
          (map-get? textbook-ratings { textbook-id: textbook-id })
        ))
        (new-total (+ (get total-ratings current-ratings) u1))
        (new-sum (+ (get sum-ratings current-ratings) rating))
        (new-average (/ new-sum new-total))
      )
      (map-set textbook-ratings
        { textbook-id: textbook-id }
        {
          total-ratings: new-total,
          sum-ratings: new-sum,
          average-rating: new-average
        }
      )
    )
    
    (ok true)
  )
)

(define-public (update-textbook-status (textbook-id uint) (is-active bool))
  (let
    (
      (textbook (unwrap! (map-get? textbooks { textbook-id: textbook-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get author textbook)) err-unauthorized)
    
    (map-set textbooks
      { textbook-id: textbook-id }
      (merge textbook { is-active: is-active })
    )
    
    (ok true)
  )
)

(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u20) err-invalid-price)
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)

(define-read-only (get-textbook (textbook-id uint))
  (map-get? textbooks { textbook-id: textbook-id })
)

(define-read-only (get-user-purchase (user principal) (textbook-id uint))
  (map-get? user-purchases { user: user, textbook-id: textbook-id })
)

(define-read-only (get-author-stats (author principal))
  (map-get? author-stats { author: author })
)

(define-read-only (get-textbook-review (textbook-id uint) (reviewer principal))
  (map-get? textbook-reviews { textbook-id: textbook-id, reviewer: reviewer })
)

(define-read-only (get-textbook-ratings (textbook-id uint))
  (map-get? textbook-ratings { textbook-id: textbook-id })
)

(define-read-only (has-access (user principal) (textbook-id uint))
  (let
    (
      (textbook (map-get? textbooks { textbook-id: textbook-id }))
      (purchase (map-get? user-purchases { user: user, textbook-id: textbook-id }))
    )
    (match textbook
      book (or (get is-free book) (is-some purchase))
      false
    )
  )
)

(define-read-only (get-platform-fee)
  (var-get platform-fee-percentage)
)

(define-read-only (get-next-textbook-id)
  (var-get next-textbook-id)
)

(define-map user-wishlist
  { user: principal, textbook-id: uint }
  {
    added-at: uint,
    is-active: bool
  }
)

(define-map wishlist-stats
  { textbook-id: uint }
  {
    total-wishlist-adds: uint,
    active-wishlist-count: uint
  }
)

(define-public (add-to-wishlist (textbook-id uint))
  (let
    (
      (textbook (unwrap! (map-get? textbooks { textbook-id: textbook-id }) err-not-found))
      (existing-wishlist (map-get? user-wishlist { user: tx-sender, textbook-id: textbook-id }))
    )
    (asserts! (get is-active textbook) err-not-found)
    (asserts! (is-none (map-get? user-purchases { user: tx-sender, textbook-id: textbook-id })) err-already-exists)
    
    (match existing-wishlist
      wishlist-entry (begin
        (asserts! (not (get is-active wishlist-entry)) err-wishlist-exists)
        (map-set user-wishlist
          { user: tx-sender, textbook-id: textbook-id }
          { added-at: stacks-block-height, is-active: true }
        )
      )
      (map-set user-wishlist
        { user: tx-sender, textbook-id: textbook-id }
        { added-at: stacks-block-height, is-active: true }
      )
    )
    
    (let
      (
        (current-stats (default-to
          { total-wishlist-adds: u0, active-wishlist-count: u0 }
          (map-get? wishlist-stats { textbook-id: textbook-id })
        ))
      )
      (map-set wishlist-stats
        { textbook-id: textbook-id }
        {
          total-wishlist-adds: (+ (get total-wishlist-adds current-stats) u1),
          active-wishlist-count: (+ (get active-wishlist-count current-stats) u1)
        }
      )
    )
    
    (ok true)
  )
)

(define-public (remove-from-wishlist (textbook-id uint))
  (let
    (
      (wishlist-entry (unwrap! (map-get? user-wishlist { user: tx-sender, textbook-id: textbook-id }) err-wishlist-not-found))
    )
    (asserts! (get is-active wishlist-entry) err-wishlist-not-found)
    
    (map-set user-wishlist
      { user: tx-sender, textbook-id: textbook-id }
      (merge wishlist-entry { is-active: false })
    )
    
    (let
      (
        (current-stats (unwrap! (map-get? wishlist-stats { textbook-id: textbook-id }) err-not-found))
      )
      (map-set wishlist-stats
        { textbook-id: textbook-id }
        (merge current-stats {
          active-wishlist-count: (- (get active-wishlist-count current-stats) u1)
        })
      )
    )
    
    (ok true)
  )
)

(define-read-only (get-wishlist-entry (user principal) (textbook-id uint))
  (map-get? user-wishlist { user: user, textbook-id: textbook-id })
)

(define-read-only (get-wishlist-stats (textbook-id uint))
  (map-get? wishlist-stats { textbook-id: textbook-id })
)

(define-read-only (is-in-wishlist (user principal) (textbook-id uint))
  (match (map-get? user-wishlist { user: user, textbook-id: textbook-id })
    wishlist-entry (get is-active wishlist-entry)
    false
  )
)

(define-constant err-bundle-exists (err u109))
(define-constant err-bundle-not-found (err u110))
(define-constant err-invalid-discount (err u111))
(define-constant err-book-already-in-bundle (err u112))

(define-data-var next-bundle-id uint u1)

(define-map textbook-bundles
  { bundle-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 300),
    creator: principal,
    discount-percentage: uint,
    total-books: uint,
    created-at: uint,
    total-purchases: uint,
    is-active: bool
  }
)

(define-map bundle-books
  { bundle-id: uint, textbook-id: uint }
  { added-at: uint }
)

(define-map bundle-purchases
  { user: principal, bundle-id: uint }
  {
    purchased-at: uint,
    total-paid: uint,
    books-count: uint
  }
)

(define-public (create-bundle (title (string-ascii 100)) (description (string-ascii 300)) (discount-percentage uint) (textbook-ids (list 10 uint)))
  (let
    (
      (bundle-id (var-get next-bundle-id))
      (books-count (len textbook-ids))
    )
    (asserts! (> (len title) u0) err-not-found)
    (asserts! (>= books-count u2) err-not-found)
    (asserts! (and (>= discount-percentage u5) (<= discount-percentage u50)) err-invalid-discount)
    
    (map-set textbook-bundles
      { bundle-id: bundle-id }
      {
        title: title,
        description: description,
        creator: tx-sender,
        discount-percentage: discount-percentage,
        total-books: books-count,
        created-at: stacks-block-height,
        total-purchases: u0,
        is-active: true
      }
    )
    
    (try! (validate-books textbook-ids))
    (fold add-book-to-bundle textbook-ids bundle-id)
    (var-set next-bundle-id (+ bundle-id u1))
    (ok bundle-id)
  )
)

(define-private (validate-books (textbook-ids (list 10 uint)))
  (fold check-book-ownership textbook-ids (ok true))
)

(define-private (check-book-ownership (textbook-id uint) (prev-result (response bool uint)))
  (match prev-result
    success
      (let
        (
          (textbook (unwrap! (map-get? textbooks { textbook-id: textbook-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get author textbook)) err-unauthorized)
        (asserts! (not (get is-free textbook)) err-invalid-price)
        (ok true)
      )
    error-code (err error-code)
  )
)

(define-private (add-book-to-bundle (textbook-id uint) (bundle-id uint))
  (begin
    (map-set bundle-books
      { bundle-id: bundle-id, textbook-id: textbook-id }
      { added-at: stacks-block-height }
    )
    bundle-id
  )
)

(define-public (purchase-bundle (bundle-id uint))
  (let
    (
      (bundle (unwrap! (map-get? textbook-bundles { bundle-id: bundle-id }) err-bundle-not-found))
      (bundle-price (calculate-bundle-price bundle-id))
    )
    (asserts! (get is-active bundle) err-bundle-not-found)
    (asserts! (is-none (map-get? bundle-purchases { user: tx-sender, bundle-id: bundle-id })) err-already-exists)
    
    (try! (stx-transfer? bundle-price tx-sender contract-owner))
    
    (map-set bundle-purchases
      { user: tx-sender, bundle-id: bundle-id }
      {
        purchased-at: stacks-block-height,
        total-paid: bundle-price,
        books-count: (get total-books bundle)
      }
    )
    
    (map-set textbook-bundles
      { bundle-id: bundle-id }
      (merge bundle { total-purchases: (+ (get total-purchases bundle) u1) })
    )
    
    (ok true)
  )
)

(define-read-only (calculate-bundle-price (bundle-id uint))
  (let
    (
      (bundle (unwrap-panic (map-get? textbook-bundles { bundle-id: bundle-id })))
      (discount (get discount-percentage bundle))
    )
    u0
  )
)

(define-map referral-codes
  { referrer: principal, textbook-id: uint }
  {
    commission-percentage: uint,
    created-at: uint,
    is-active: bool
  }
)

(define-map referral-sales
  { referrer: principal, textbook-id: uint }
  {
    total-sales: uint,
    total-commission-earned: uint,
    successful-referrals: uint
  }
)

(define-map user-referral-purchases
  { user: principal, textbook-id: uint, referrer: principal }
  {
    purchased-at: uint,
    commission-paid: uint
  }
)

(define-public (register-as-affiliate (textbook-id uint) (commission-percentage uint))
  (let
    (
      (textbook (unwrap! (map-get? textbooks { textbook-id: textbook-id }) err-not-found))
      (author (get author textbook))
    )
    (asserts! (get is-active textbook) err-not-found)
    (asserts! (not (get is-free textbook)) err-invalid-price)
    (asserts! (is-some (map-get? user-purchases { user: tx-sender, textbook-id: textbook-id })) err-unauthorized)
    (asserts! (and (>= commission-percentage u5) (<= commission-percentage u25)) err-invalid-commission)
    (asserts! (is-none (map-get? referral-codes { referrer: tx-sender, textbook-id: textbook-id })) err-referral-exists)
    
    (map-set referral-codes
      { referrer: tx-sender, textbook-id: textbook-id }
      {
        commission-percentage: commission-percentage,
        created-at: stacks-block-height,
        is-active: true
      }
    )
    
    (map-set referral-sales
      { referrer: tx-sender, textbook-id: textbook-id }
      {
        total-sales: u0,
        total-commission-earned: u0,
        successful-referrals: u0
      }
    )
    
    (ok true)
  )
)

(define-public (purchase-with-referral (textbook-id uint) (referrer principal))
  (let
    (
      (textbook (unwrap! (map-get? textbooks { textbook-id: textbook-id }) err-not-found))
      (price (get price textbook))
      (author (get author textbook))
      (referral-code (unwrap! (map-get? referral-codes { referrer: referrer, textbook-id: textbook-id }) err-not-found))
      (commission-rate (get commission-percentage referral-code))
      (platform-fee (/ (* price (var-get platform-fee-percentage)) u100))
      (referral-commission (/ (* price commission-rate) u100))
      (author-payment (- (- price platform-fee) referral-commission))
    )
    (asserts! (get is-active textbook) err-not-found)
    (asserts! (not (get is-free textbook)) err-invalid-price)
    (asserts! (get is-active referral-code) err-not-found)
    (asserts! (not (is-eq tx-sender referrer)) err-self-referral)
    (asserts! (is-none (map-get? user-purchases { user: tx-sender, textbook-id: textbook-id })) err-already-exists)
    
    (try! (stx-transfer? price tx-sender contract-owner))
    (try! (stx-transfer? author-payment contract-owner author))
    (try! (stx-transfer? referral-commission contract-owner referrer))
    
    (map-set user-purchases
      { user: tx-sender, textbook-id: textbook-id }
      { purchased-at: stacks-block-height, price-paid: price }
    )
    
    (map-set user-referral-purchases
      { user: tx-sender, textbook-id: textbook-id, referrer: referrer }
      { purchased-at: stacks-block-height, commission-paid: referral-commission }
    )
    
    (map-set textbooks
      { textbook-id: textbook-id }
      (merge textbook {
        total-downloads: (+ (get total-downloads textbook) u1),
        total-earnings: (+ (get total-earnings textbook) price)
      })
    )
    
    (let
      ((referral-stats (unwrap! (map-get? referral-sales { referrer: referrer, textbook-id: textbook-id }) err-not-found)))
      (map-set referral-sales
        { referrer: referrer, textbook-id: textbook-id }
        {
          total-sales: (+ (get total-sales referral-stats) price),
          total-commission-earned: (+ (get total-commission-earned referral-stats) referral-commission),
          successful-referrals: (+ (get successful-referrals referral-stats) u1)
        }
      )
    )
    
    (ok true)
  )
)

(define-read-only (get-referral-code (referrer principal) (textbook-id uint))
  (map-get? referral-codes { referrer: referrer, textbook-id: textbook-id })
)

(define-read-only (get-referral-stats (referrer principal) (textbook-id uint))
  (map-get? referral-sales { referrer: referrer, textbook-id: textbook-id })
)

(define-read-only (is-active-affiliate (referrer principal) (textbook-id uint))
  (match (map-get? referral-codes { referrer: referrer, textbook-id: textbook-id })
    code (get is-active code)
    false
  )
)

(define-map flash-sales
  { textbook-id: uint, sale-id: uint }
  {
    discount-percentage: uint,
    start-block: uint,
    end-block: uint,
    max-purchases: uint,
    current-purchases: uint,
    is-active: bool,
    created-by: principal
  }
)

(define-map textbook-sale-counter
  { textbook-id: uint }
  { next-sale-id: uint }
)

(define-map price-history
  { textbook-id: uint, price-change-id: uint }
  {
    old-price: uint,
    new-price: uint,
    changed-at: uint,
    changed-by: principal
  }
)

(define-public (create-flash-sale (textbook-id uint) (discount-percentage uint) (duration-blocks uint) (max-purchases uint))
  (let
    (
      (textbook (unwrap! (map-get? textbooks { textbook-id: textbook-id }) err-not-found))
      (counter (default-to { next-sale-id: u1 } (map-get? textbook-sale-counter { textbook-id: textbook-id })))
      (sale-id (get next-sale-id counter))
      (start-block stacks-block-height)
      (end-block (+ start-block duration-blocks))
    )
    (asserts! (is-eq tx-sender (get author textbook)) err-unauthorized)
    (asserts! (not (get is-free textbook)) err-invalid-price)
    (asserts! (and (>= discount-percentage u5) (<= discount-percentage u75)) err-invalid-sale-params)
    (asserts! (and (>= duration-blocks u144) (<= duration-blocks u4320)) err-invalid-sale-params)
    (asserts! (> max-purchases u0) err-invalid-sale-params)
    
    (map-set flash-sales
      { textbook-id: textbook-id, sale-id: sale-id }
      {
        discount-percentage: discount-percentage,
        start-block: start-block,
        end-block: end-block,
        max-purchases: max-purchases,
        current-purchases: u0,
        is-active: true,
        created-by: tx-sender
      }
    )
    
    (map-set textbook-sale-counter
      { textbook-id: textbook-id }
      { next-sale-id: (+ sale-id u1) }
    )
    
    (ok sale-id)
  )
)

(define-read-only (get-current-price (textbook-id uint))
  (let
    (
      (textbook (unwrap! (map-get? textbooks { textbook-id: textbook-id }) err-not-found))
      (base-price (get price textbook))
      (active-sale (get-active-flash-sale textbook-id))
    )
    (match active-sale
      sale (ok (- base-price (/ (* base-price (get discount-percentage sale)) u100)))
      (ok base-price)
    )
  )
)

(define-read-only (get-active-flash-sale (textbook-id uint))
  (get-flash-sale-internal textbook-id u1)
)

(define-private (get-flash-sale-internal (textbook-id uint) (sale-id uint))
  (match (map-get? flash-sales { textbook-id: textbook-id, sale-id: sale-id })
    sale (if (and (get is-active sale) 
                  (>= stacks-block-height (get start-block sale))
                  (<= stacks-block-height (get end-block sale))
                  (< (get current-purchases sale) (get max-purchases sale)))
             (some sale)
             none)
    none
  )
)