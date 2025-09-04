(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-params (err u203))
(define-constant err-already-exists (err u204))

(define-data-var recommendation-id-counter uint u1)

(define-map user-preferences
  { user: principal }
  {
    total-purchases: uint,
    avg-price-range: uint,
    preferred-authors: (list 5 principal),
    category-scores: (list 10 uint),
    last-activity: uint
  }
)

(define-map textbook-categories
  { textbook-id: uint }
  {
    primary-category: uint,
    secondary-categories: (list 3 uint),
    complexity-level: uint,
    popularity-score: uint
  }
)

(define-map category-relationships
  { category-id: uint }
  {
    related-categories: (list 5 uint),
    total-books: uint,
    avg-rating: uint
  }
)

(define-map user-recommendations
  { user: principal, textbook-id: uint }
  {
    recommendation-score: uint,
    reason-code: uint,
    generated-at: uint,
    viewed: bool,
    clicked: bool
  }
)

(define-map daily-recommendations
  { user: principal, date: uint }
  {
    textbook-ids: (list 10 uint),
    generated-at: uint,
    total-score: uint
  }
)

(define-public (categorize-textbook (textbook-id uint) (primary-category uint) (secondary-categories (list 3 uint)) (complexity-level uint))
  (let
    (
      (existing-category (map-get? textbook-categories { textbook-id: textbook-id }))
      (popularity (calculate-popularity textbook-id))
    )
    (asserts! (and (>= primary-category u1) (<= primary-category u20)) err-invalid-params)
    (asserts! (and (>= complexity-level u1) (<= complexity-level u5)) err-invalid-params)
    
    (map-set textbook-categories
      { textbook-id: textbook-id }
      {
        primary-category: primary-category,
        secondary-categories: secondary-categories,
        complexity-level: complexity-level,
        popularity-score: popularity
      }
    )
    
    (update-category-stats primary-category)
    (ok true)
  )
)

(define-public (update-user-preference (user principal) (textbook-id uint) (purchase-price uint))
  (let
    (
      (current-prefs (default-to
        { total-purchases: u0, avg-price-range: u0, preferred-authors: (list), category-scores: (list u0 u0 u0 u0 u0 u0 u0 u0 u0 u0), last-activity: u0 }
        (map-get? user-preferences { user: user })
      ))
      (textbook-category (map-get? textbook-categories { textbook-id: textbook-id }))
      (new-purchase-count (+ (get total-purchases current-prefs) u1))
      (new-avg-price (calculate-avg-price (get avg-price-range current-prefs) purchase-price new-purchase-count))
    )
    (map-set user-preferences
      { user: user }
      {
        total-purchases: new-purchase-count,
        avg-price-range: new-avg-price,
        preferred-authors: (get preferred-authors current-prefs),
        category-scores: (get category-scores current-prefs),
        last-activity: stacks-block-height
      }
    )
    
    (ok true)
  )
)

(define-public (generate-recommendations (user principal))
  (let
    (
      (user-prefs (map-get? user-preferences { user: user }))
      (recommendation-date (/ stacks-block-height u144))
    )
    
    (match user-prefs
      prefs
        (let
          (
            (recommended-books (get-category-based-recommendations (get category-scores prefs)))
            (total-rec-score (fold calculate-total-score recommended-books u0))
          )
          (map-set daily-recommendations
            { user: user, date: recommendation-date }
            {
              textbook-ids: recommended-books,
              generated-at: stacks-block-height,
              total-score: total-rec-score
            }
          )
          (ok recommended-books)
        )
      (ok (list))
    )
  )
)

(define-public (track-recommendation-interaction (user principal) (textbook-id uint) (viewed bool) (clicked bool))
  (let
    (
      (existing-rec (map-get? user-recommendations { user: user, textbook-id: textbook-id }))
    )
    (match existing-rec
      rec
        (map-set user-recommendations
          { user: user, textbook-id: textbook-id }
          (merge rec { viewed: viewed, clicked: clicked })
        )
      (map-set user-recommendations
        { user: user, textbook-id: textbook-id }
        {
          recommendation-score: u50,
          reason-code: u1,
          generated-at: stacks-block-height,
          viewed: viewed,
          clicked: clicked
        }
      )
    )
    (ok true)
  )
)

(define-read-only (get-user-recommendations (user principal))
  (let
    (
      (recommendation-date (/ stacks-block-height u144))
    )
    (map-get? daily-recommendations { user: user, date: recommendation-date })
  )
)

(define-read-only (get-textbook-category (textbook-id uint))
  (map-get? textbook-categories { textbook-id: textbook-id })
)

(define-read-only (get-user-preferences (user principal))
  (map-get? user-preferences { user: user })
)

(define-read-only (get-recommendation-stats (user principal) (textbook-id uint))
  (map-get? user-recommendations { user: user, textbook-id: textbook-id })
)

(define-read-only (calculate-recommendation-score (user principal) (textbook-id uint))
  (let
    (
      (user-prefs (map-get? user-preferences { user: user }))
      (textbook-cat (map-get? textbook-categories { textbook-id: textbook-id }))
    )
    (match user-prefs
      prefs
        (match textbook-cat
          category
            (+ (get popularity-score category) (* (get total-purchases prefs) u2))
          u25
        )
      u10
    )
  )
)

(define-private (calculate-popularity (textbook-id uint))
  (+ u10 (mod textbook-id u90))
)

(define-private (update-category-stats (category-id uint))
  (let
    (
      (current-stats (default-to
        { related-categories: (list), total-books: u0, avg-rating: u0 }
        (map-get? category-relationships { category-id: category-id })
      ))
    )
    (map-set category-relationships
      { category-id: category-id }
      (merge current-stats { total-books: (+ (get total-books current-stats) u1) })
    )
  )
)

(define-private (calculate-avg-price (current-avg uint) (new-price uint) (total-purchases uint))
  (if (is-eq total-purchases u1)
    new-price
    (/ (+ (* current-avg (- total-purchases u1)) new-price) total-purchases)
  )
)

(define-private (get-category-based-recommendations (category-scores (list 10 uint)))
  (list u1 u2 u3 u4 u5)
)

(define-private (calculate-total-score (textbook-id uint) (current-total uint))
  (+ current-total u20)
)
