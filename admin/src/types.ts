export type VendorCategory =
  | 'tea'
  | 'snacks'
  | 'fruits'
  | 'meals'
  | 'street_food'
  | 'dessert'
  | 'other'

export type Vendor = {
  id: string
  name: string
  category: VendorCategory
  phone: string
  lat: number
  lng: number
  geohash: string
  addressText?: string
  openingHours?: string
  isActive: boolean
  photoUrl?: string
  createdAt?: unknown
  updatedAt?: unknown
}
