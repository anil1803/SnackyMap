import {
  collection,
  deleteDoc,
  doc,
  onSnapshot,
  orderBy,
  query,
  setDoc,
  serverTimestamp,
  updateDoc,
} from 'firebase/firestore'
import { useEffect, useMemo, useState } from 'react'
import { db } from '../firebase'
import type { Vendor, VendorCategory } from '../types'

const categories: VendorCategory[] = [
  'tea',
  'snacks',
  'fruits',
  'meals',
  'street_food',
  'dessert',
  'other',
]

type EditableVendor = Omit<Vendor, 'id'>

function blankVendor(): EditableVendor {
  return {
    name: '',
    category: 'other',
    phone: '',
    lat: 0,
    lng: 0,
    geohash: '',
    addressText: '',
    openingHours: '',
    isActive: true,
    photoUrl: '',
    createdAt: undefined,
    updatedAt: undefined,
  }
}

export default function VendorsPage() {
  const [vendors, setVendors] = useState<Vendor[]>([])
  const [form, setForm] = useState<EditableVendor>(() => blankVendor())
  const [saving, setSaving] = useState(false)
  const [uploading, setUploading] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [selectedId, setSelectedId] = useState<string | null>(null)
  const [draftId, setDraftId] = useState<string | null>(null)

  const selectedVendor = useMemo(
    () => vendors.find((v) => v.id === selectedId) ?? null,
    [vendors, selectedId],
  )

  useEffect(() => {
    const q = query(collection(db, 'vendors'), orderBy('createdAt', 'desc'))
    const unsub = onSnapshot(q, (snap) => {
      const next: Vendor[] = snap.docs.map((d) => {
        const data = d.data() as Omit<Vendor, 'id'>
        return { ...data, id: d.id }
      })
      setVendors(next)
    })
    return () => unsub()
  }, [])

  useEffect(() => {
    if (!selectedVendor) return
    const { id: _id, ...rest } = selectedVendor
    setForm({
      ...rest,
      addressText: rest.addressText ?? '',
      openingHours: rest.openingHours ?? '',
      photoUrl: rest.photoUrl ?? '',
    })
  }, [selectedVendor])

  function reset() {
    setSelectedId(null)
    setDraftId(null)
    setForm(blankVendor())
    setError(null)
  }

  const cloudName = import.meta.env.VITE_CLOUDINARY_CLOUD_NAME as string | undefined
  const uploadPreset = import.meta.env.VITE_CLOUDINARY_UPLOAD_PRESET as string | undefined

  function ensureEditingId(): string {
    if (selectedId) return selectedId
    if (draftId) return draftId
    const id = crypto.randomUUID()
    setDraftId(id)
    return id
  }

  async function onUploadPhoto(file: File) {
    setUploading(true)
    setError(null)
    try {
      if (!cloudName?.trim()) throw new Error('Missing VITE_CLOUDINARY_CLOUD_NAME')
      if (!uploadPreset?.trim()) throw new Error('Missing VITE_CLOUDINARY_UPLOAD_PRESET')

      const id = ensureEditingId()

      const fd = new FormData()
      fd.append('file', file)
      fd.append('upload_preset', uploadPreset)
      fd.append('folder', `vendor_photos/${id}`)

      const res = await fetch(`https://api.cloudinary.com/v1_1/${cloudName}/image/upload`, {
        method: 'POST',
        body: fd,
      })

      if (!res.ok) {
        const text = await res.text()
        throw new Error(`Cloudinary upload failed (${res.status}): ${text}`)
      }

      const data = (await res.json()) as { secure_url?: string; url?: string }
      const url = data.secure_url ?? data.url
      if (!url) throw new Error('Cloudinary upload succeeded but no URL returned')
      setForm((f) => ({ ...f, photoUrl: url }))
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setUploading(false)
    }
  }

  async function onSave(e: React.FormEvent) {
    e.preventDefault()
    setSaving(true)
    setError(null)

    try {
      if (!form.name.trim()) throw new Error('Name is required')
      if (!form.phone.trim()) throw new Error('Phone is required')
      if (!Number.isFinite(form.lat) || !Number.isFinite(form.lng)) {
        throw new Error('Lat/Lng must be numbers')
      }
      if (!form.geohash.trim()) {
        throw new Error(
          'Geohash is required (for now). Later we can auto-generate it from lat/lng.',
        )
      }

      if (selectedId) {
        await updateDoc(doc(db, 'vendors', selectedId), {
          ...form,
          name: form.name.trim(),
          phone: form.phone.trim(),
          addressText: form.addressText?.trim() || null,
          openingHours: form.openingHours?.trim() || null,
          photoUrl: form.photoUrl?.trim() || null,
          updatedAt: serverTimestamp(),
        })
      } else {
        const id = draftId ?? crypto.randomUUID()
        await setDoc(doc(db, 'vendors', id), {
          ...form,
          name: form.name.trim(),
          phone: form.phone.trim(),
          addressText: form.addressText?.trim() || null,
          openingHours: form.openingHours?.trim() || null,
          photoUrl: form.photoUrl?.trim() || null,
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        })
      }

      reset()
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setSaving(false)
    }
  }

  async function onDelete(id: string) {
    const ok = window.confirm('Delete this vendor?')
    if (!ok) return
    try {
      await deleteDoc(doc(db, 'vendors', id))
      if (selectedId === id) reset()
    } catch (err) {
      setError((err as Error).message)
    }
  }

  return (
    <div style={{ textAlign: 'left' }}>
      <div
        style={{
          padding: '18px 24px',
          borderRadius: 16,
          background: 'linear-gradient(180deg, #0F0A1E 0%, #2B1B45 100%)',
          color: 'white',
          margin: 24,
        }}
      >
        <div style={{ fontWeight: 900, fontSize: 22, letterSpacing: 0.2 }}>
          Snacky<span style={{ color: 'var(--accent)' }}>Map</span> Admin
        </div>
        <div style={{ opacity: 0.85, marginTop: 4, fontSize: 14 }}>
          Create or edit verified vendors
        </div>
      </div>

      <div
        style={{
          display: 'grid',
          gridTemplateColumns: '420px 1fr',
          gap: 24,
          padding: '0 24px 24px',
        }}
      >
        <section
          style={{
            background: 'rgba(253, 249, 243, 0.95)',
            border: '1px solid var(--border)',
            borderRadius: 16,
            padding: 16,
            boxShadow: 'var(--shadow)',
          }}
        >
          <h2 style={{ marginTop: 0 }}>Vendor</h2>

          <form onSubmit={onSave} style={{ display: 'grid', gap: 10 }}>
          <label style={{ display: 'grid', gap: 6 }}>
            Name
            <input
              value={form.name}
              onChange={(e) => setForm((f) => ({ ...f, name: e.target.value }))}
              required
            />
          </label>

          <label style={{ display: 'grid', gap: 6 }}>
            Category
            <select
              value={form.category}
              onChange={(e) =>
                setForm((f) => ({ ...f, category: e.target.value as VendorCategory }))
              }
            >
              {categories.map((c) => (
                <option key={c} value={c}>
                  {c}
                </option>
              ))}
            </select>
          </label>

          <label style={{ display: 'grid', gap: 6 }}>
            Phone
            <input
              value={form.phone}
              onChange={(e) => setForm((f) => ({ ...f, phone: e.target.value }))}
              required
            />
          </label>

          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
            <label style={{ display: 'grid', gap: 6 }}>
              Latitude
              <input
                value={String(form.lat)}
                onChange={(e) =>
                  setForm((f) => ({ ...f, lat: Number(e.target.value) }))
                }
                inputMode="decimal"
                required
              />
            </label>

            <label style={{ display: 'grid', gap: 6 }}>
              Longitude
              <input
                value={String(form.lng)}
                onChange={(e) =>
                  setForm((f) => ({ ...f, lng: Number(e.target.value) }))
                }
                inputMode="decimal"
                required
              />
            </label>
          </div>

          <label style={{ display: 'grid', gap: 6 }}>
            Geohash
            <input
              value={form.geohash}
              onChange={(e) =>
                setForm((f) => ({ ...f, geohash: e.target.value }))
              }
              required
            />
          </label>

          <label style={{ display: 'grid', gap: 6 }}>
            Address (optional)
            <input
              value={form.addressText ?? ''}
              onChange={(e) =>
                setForm((f) => ({ ...f, addressText: e.target.value }))
              }
            />
          </label>

          <label style={{ display: 'grid', gap: 6 }}>
            Opening hours (optional)
            <input
              value={form.openingHours ?? ''}
              onChange={(e) =>
                setForm((f) => ({ ...f, openingHours: e.target.value }))
              }
            />
          </label>

          <label style={{ display: 'grid', gap: 6 }}>
            Photo (optional)
            <input
              type="file"
              accept="image/*"
              disabled={uploading}
              onChange={(e) => {
                const file = e.target.files?.[0]
                if (file) void onUploadPhoto(file)
              }}
            />
          </label>

          <label style={{ display: 'flex', gap: 8, alignItems: 'center' }}>
            <input
              type="checkbox"
              checked={form.isActive}
              onChange={(e) =>
                setForm((f) => ({ ...f, isActive: e.target.checked }))
              }
            />
            Active
          </label>

          {form.photoUrl ? (
            <img
              src={form.photoUrl}
              alt="Vendor"
              style={{ width: '100%', borderRadius: 12, border: '1px solid var(--border)' }}
            />
          ) : null}

          {error ? <div style={{ color: 'crimson' }}>{error}</div> : null}

          <div style={{ display: 'flex', gap: 10 }}>
            <button type="submit" disabled={saving || uploading}>
              {saving ? 'Saving…' : selectedId ? 'Save changes' : 'Create vendor'}
            </button>
            <button type="button" onClick={reset}>
              New
            </button>
          </div>
        </form>

        <div style={{ marginTop: 12, fontSize: 14, opacity: 0.8 }}>
          Note: geohash is required for geo search. We can auto-generate it once we
          add a small helper.
        </div>
        </section>

        <section
          style={{
            background: 'rgba(253, 249, 243, 0.95)',
            border: '1px solid var(--border)',
            borderRadius: 16,
            padding: 16,
            boxShadow: 'var(--shadow)',
          }}
        >
          <h2 style={{ marginTop: 0 }}>Vendors</h2>
          <div style={{ display: 'grid', gap: 10 }}>
          {vendors.map((v) => (
            <div
              key={v.id}
              style={{
                padding: 12,
                border: '1px solid var(--border)',
                borderRadius: 12,
                display: 'flex',
                justifyContent: 'space-between',
                gap: 12,
                alignItems: 'center',
                background: 'white',
              }}
            >
              <div>
                <div style={{ fontWeight: 600, color: 'var(--text-h)' }}>
                  {v.name}{' '}
                  {!v.isActive ? (
                    <span style={{ fontWeight: 400, opacity: 0.7 }}>(inactive)</span>
                  ) : null}
                </div>
                <div style={{ fontSize: 14, opacity: 0.85 }}>
                  {v.category} · {v.lat}, {v.lng}
                </div>
              </div>

              <div style={{ display: 'flex', gap: 8 }}>
                <button type="button" onClick={() => setSelectedId(v.id)}>
                  Edit
                </button>
                <button type="button" onClick={() => void onDelete(v.id)}>
                  Delete
                </button>
              </div>
            </div>
          ))}

          {vendors.length === 0 ? <div>No vendors yet.</div> : null}
        </div>
        </section>
      </div>
    </div>
  )
}
