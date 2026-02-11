;; Rainforest Conservation Credits - Tokenized Forest Preservation System
;; A platform for minting, trading, and retiring NFT-backed rainforest conservation certificates

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-not-found (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-parcel (err u104))
(define-constant err-invalid-price (err u105))
(define-constant err-not-token-owner (err u106))
(define-constant err-token-retired (err u107))
(define-constant err-not-listed (err u108))
(define-constant err-insufficient-funds (err u109))
(define-constant err-invalid-coordinates (err u110))
(define-constant err-invalid-hectares (err u111))
(define-constant err-transfer-failed (err u112))

;; Data Variables
(define-data-var parcel-id-nonce uint u0)
(define-data-var credit-id-nonce uint u0)
(define-data-var total-hectares-protected uint u0)
(define-data-var total-credits-minted uint u0)
(define-data-var total-credits-retired uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% in basis points

;; NFT Definition
(define-non-fungible-token conservation-credit uint)

;; Data Maps
(define-map forest-parcels
  uint
  {
    organization: principal,
    latitude: int,
    longitude: int,
    hectares: uint,
    biodiversity-rating: uint,
    verified: bool,
    registration-block: uint,
    total-credits: uint
  }
)

(define-map credit-details
  uint
  {
    parcel-id: uint,
    mint-block: uint,
    retired: bool,
    retirement-block: (optional uint)
  }
)

(define-map marketplace-listings
  uint
  {
    seller: principal,
    price: uint,
    listed-block: uint
  }
)

(define-map authorized-organizations principal bool)

(define-map organization-parcel-count principal uint)

(define-map parcel-credits-minted uint uint)

(define-map user-credits-owned principal uint)

(define-map user-credits-retired principal uint)

;; Private Functions
(define-private (calculate-platform-fee (price uint))
  (/ (* price (var-get platform-fee-percentage)) u10000)
)

;; Authorization Functions
(define-public (authorize-organization (organization principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-organizations organization true))
  )
)

(define-public (revoke-organization (organization principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-organizations organization false))
  )
)

(define-read-only (is-authorized-organization (organization principal))
  (default-to false (map-get? authorized-organizations organization))
)

;; Forest Parcel Management
(define-public (register-forest-parcel 
    (latitude int) 
    (longitude int) 
    (hectares uint) 
    (biodiversity-rating uint))
  (let
    (
      (parcel-id (var-get parcel-id-nonce))
      (org-count (default-to u0 (map-get? organization-parcel-count tx-sender)))
    )
    (asserts! (is-authorized-organization tx-sender) err-not-authorized)
    (asserts! (and (>= latitude -90000000) (<= latitude 90000000)) err-invalid-coordinates)
    (asserts! (and (>= longitude -180000000) (<= longitude 180000000)) err-invalid-coordinates)
    (asserts! (> hectares u0) err-invalid-hectares)
    (asserts! (<= biodiversity-rating u100) err-invalid-parcel)
    
    (map-set forest-parcels parcel-id {
      organization: tx-sender,
      latitude: latitude,
      longitude: longitude,
      hectares: hectares,
      biodiversity-rating: biodiversity-rating,
      verified: true,
      registration-block: stacks-block-height,
      total-credits: u0
    })
    
    (map-set organization-parcel-count tx-sender (+ org-count u1))
    (var-set parcel-id-nonce (+ parcel-id u1))
    (var-set total-hectares-protected (+ (var-get total-hectares-protected) hectares))
    
    (ok parcel-id)
  )
)

(define-public (update-parcel-verification (parcel-id uint) (verified bool))
  (let
    (
      (parcel (unwrap! (map-get? forest-parcels parcel-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (ok (map-set forest-parcels parcel-id (merge parcel { verified: verified })))
  )
)

;; Credit Minting
(define-public (mint-conservation-credit (parcel-id uint) (recipient principal))
  (let
    (
      (parcel (unwrap! (map-get? forest-parcels parcel-id) err-not-found))
      (credit-id (var-get credit-id-nonce))
      (parcel-credit-count (default-to u0 (map-get? parcel-credits-minted parcel-id)))
      (user-owned (default-to u0 (map-get? user-credits-owned recipient)))
    )
    (asserts! (is-eq tx-sender (get organization parcel)) err-not-authorized)
    (asserts! (get verified parcel) err-invalid-parcel)
    
    (try! (nft-mint? conservation-credit credit-id recipient))
    
    (map-set credit-details credit-id {
      parcel-id: parcel-id,
      mint-block: stacks-block-height,
      retired: false,
      retirement-block: none
    })
    
    (map-set parcel-credits-minted parcel-id (+ parcel-credit-count u1))
    (map-set user-credits-owned recipient (+ user-owned u1))
    (map-set forest-parcels parcel-id (merge parcel { total-credits: (+ (get total-credits parcel) u1) }))
    
    (var-set credit-id-nonce (+ credit-id u1))
    (var-set total-credits-minted (+ (var-get total-credits-minted) u1))
    
    (ok credit-id)
  )
)

(define-public (batch-mint-credits (parcel-id uint) (recipients (list 50 principal)))
  (let
    (
      (parcel (unwrap! (map-get? forest-parcels parcel-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get organization parcel)) err-not-authorized)
    (asserts! (get verified parcel) err-invalid-parcel)
    
    (ok (map mint-conservation-credit 
         (list parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id
               parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id
               parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id
               parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id
               parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id parcel-id)
         recipients))
  )
)

;; Credit Retirement
(define-public (retire-credit (credit-id uint))
  (let
    (
      (owner (unwrap! (nft-get-owner? conservation-credit credit-id) err-not-found))
      (details (unwrap! (map-get? credit-details credit-id) err-not-found))
      (user-retired (default-to u0 (map-get? user-credits-retired tx-sender)))
      (user-owned (default-to u0 (map-get? user-credits-owned tx-sender)))
    )
    (asserts! (is-eq tx-sender owner) err-not-token-owner)
    (asserts! (not (get retired details)) err-token-retired)
    
    (map-set credit-details credit-id (merge details {
      retired: true,
      retirement-block: (some stacks-block-height)
    }))
    
    (map-set user-credits-retired tx-sender (+ user-retired u1))
    (map-set user-credits-owned tx-sender (- user-owned u1))
    (var-set total-credits-retired (+ (var-get total-credits-retired) u1))
    
    (ok true)
  )
)

;; Marketplace Functions
(define-public (list-credit-for-sale (credit-id uint) (price uint))
  (let
    (
      (owner (unwrap! (nft-get-owner? conservation-credit credit-id) err-not-found))
      (details (unwrap! (map-get? credit-details credit-id) err-not-found))
    )
    (asserts! (is-eq tx-sender owner) err-not-token-owner)
    (asserts! (not (get retired details)) err-token-retired)
    (asserts! (> price u0) err-invalid-price)
    
    (map-set marketplace-listings credit-id {
      seller: tx-sender,
      price: price,
      listed-block: stacks-block-height
    })
    
    (ok true)
  )
)

(define-public (cancel-listing (credit-id uint))
  (let
    (
      (listing (unwrap! (map-get? marketplace-listings credit-id) err-not-listed))
    )
    (asserts! (is-eq tx-sender (get seller listing)) err-not-token-owner)
    
    (map-delete marketplace-listings credit-id)
    (ok true)
  )
)

(define-public (purchase-credit (credit-id uint))
  (let
    (
      (listing (unwrap! (map-get? marketplace-listings credit-id) err-not-listed))
      (owner (unwrap! (nft-get-owner? conservation-credit credit-id) err-not-found))
      (details (unwrap! (map-get? credit-details credit-id) err-not-found))
      (price (get price listing))
      (seller (get seller listing))
      (fee (calculate-platform-fee price))
      (seller-amount (- price fee))
      (buyer-owned (default-to u0 (map-get? user-credits-owned tx-sender)))
      (seller-owned (default-to u0 (map-get? user-credits-owned seller)))
    )
    (asserts! (is-eq seller owner) err-not-token-owner)
    (asserts! (not (get retired details)) err-token-retired)
    
    (try! (stx-transfer? seller-amount tx-sender seller))
    (try! (stx-transfer? fee tx-sender contract-owner))
    
    (try! (nft-transfer? conservation-credit credit-id owner tx-sender))
    
    (map-delete marketplace-listings credit-id)
    (map-set user-credits-owned tx-sender (+ buyer-owned u1))
    (map-set user-credits-owned seller (- seller-owned u1))
    
    (ok true)
  )
)

;; Transfer Function
(define-public (transfer-credit (credit-id uint) (sender principal) (recipient principal))
  (let
    (
      (owner (unwrap! (nft-get-owner? conservation-credit credit-id) err-not-found))
      (details (unwrap! (map-get? credit-details credit-id) err-not-found))
      (sender-owned (default-to u0 (map-get? user-credits-owned sender)))
      (recipient-owned (default-to u0 (map-get? user-credits-owned recipient)))
    )
    (asserts! (is-eq tx-sender sender) err-not-authorized)
    (asserts! (is-eq owner sender) err-not-token-owner)
    (asserts! (not (get retired details)) err-token-retired)
    
    (try! (nft-transfer? conservation-credit credit-id sender recipient))
    
    (map-set user-credits-owned sender (- sender-owned u1))
    (map-set user-credits-owned recipient (+ recipient-owned u1))
    
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-parcel-details (parcel-id uint))
  (ok (unwrap! (map-get? forest-parcels parcel-id) err-not-found))
)

(define-read-only (get-credit-details (credit-id uint))
  (ok (unwrap! (map-get? credit-details credit-id) err-not-found))
)

(define-read-only (get-credit-owner (credit-id uint))
  (ok (unwrap! (nft-get-owner? conservation-credit credit-id) err-not-found))
)

(define-read-only (get-listing-details (credit-id uint))
  (ok (unwrap! (map-get? marketplace-listings credit-id) err-not-listed))
)

(define-read-only (get-total-hectares-protected)
  (ok (var-get total-hectares-protected))
)

(define-read-only (get-total-credits-minted)
  (ok (var-get total-credits-minted))
)

(define-read-only (get-total-credits-retired)
  (ok (var-get total-credits-retired))
)

(define-read-only (get-platform-fee-percentage)
  (ok (var-get platform-fee-percentage))
)

(define-read-only (get-organization-parcel-count (organization principal))
  (ok (default-to u0 (map-get? organization-parcel-count organization)))
)

(define-read-only (get-parcel-credit-count (parcel-id uint))
  (ok (default-to u0 (map-get? parcel-credits-minted parcel-id)))
)

(define-read-only (get-user-credits-owned (user principal))
  (ok (default-to u0 (map-get? user-credits-owned user)))
)

(define-read-only (get-user-credits-retired (user principal))
  (ok (default-to u0 (map-get? user-credits-retired user)))
)

(define-read-only (is-credit-retired (credit-id uint))
  (match (map-get? credit-details credit-id)
    details (ok (get retired details))
    err-not-found
  )
)

(define-read-only (is-credit-listed (credit-id uint))
  (ok (is-some (map-get? marketplace-listings credit-id)))
)

;; Admin Functions
(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-invalid-price) ;; Max 10%
    (ok (var-set platform-fee-percentage new-fee))
  )
)

(define-public (withdraw-fees (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (try! (stx-transfer? amount (as-contract tx-sender) recipient))
    (ok true)
  )
)

;; title: rainforest-credits
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

