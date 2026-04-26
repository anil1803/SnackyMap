import { signInWithEmailAndPassword } from 'firebase/auth'
import { useState } from 'react'
import { auth } from '../firebase'

type Props = {
  onSignedIn: () => void
}

export default function LoginPage({ onSignedIn }: Props) {
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [error, setError] = useState<string | null>(null)
  const [loading, setLoading] = useState(false)

  async function onSubmit(e: React.FormEvent) {
    e.preventDefault()
    setError(null)
    setLoading(true)
    try {
      await signInWithEmailAndPassword(auth, email.trim(), password)
      onSignedIn()
    } catch (err) {
      setError((err as Error).message)
    } finally {
      setLoading(false)
    }
  }

  return (
    <div
      style={{
        minHeight: 'calc(100svh - 1px)',
        padding: 24,
        background: 'linear-gradient(180deg, #0F0A1E 0%, #2B1B45 100%)',
        display: 'grid',
        placeItems: 'center',
        textAlign: 'left',
      }}
    >
      <div style={{ width: 440, maxWidth: '100%' }}>
        <div style={{ textAlign: 'center' }}>
          <div style={{ fontWeight: 900, fontSize: 34, letterSpacing: -0.5, color: 'white' }}>
            Snacky<span style={{ color: 'var(--accent)' }}>Map</span>
          </div>
          <div style={{ marginTop: 6, color: '#E5E7EB', fontSize: 14 }}>
            Admin login to manage verified vendors
          </div>
        </div>

        <div
          style={{
            marginTop: 18,
            background: 'rgba(253, 249, 243, 0.95)',
            border: '1px solid var(--border)',
            borderRadius: 20,
            padding: 16,
            boxShadow: 'var(--shadow)',
          }}
        >
          <form onSubmit={onSubmit} style={{ display: 'grid', gap: 12 }}>
            <label style={{ display: 'grid', gap: 6, color: 'var(--text-h)' }}>
              Email
              <input
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                type="email"
                required
              />
            </label>

            <label style={{ display: 'grid', gap: 6, color: 'var(--text-h)' }}>
              Password
              <input
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                type="password"
                required
              />
            </label>

            {error ? <div style={{ color: 'crimson' }}>{error}</div> : null}

            <button
              type="submit"
              disabled={loading}
              style={{
                background: 'var(--accent)',
                borderColor: 'var(--accent-border)',
                color: '#111827',
                fontWeight: 800,
              }}
            >
              {loading ? 'Signing in…' : 'Sign in'}
            </button>
          </form>

          <div style={{ marginTop: 16, fontSize: 14, opacity: 0.8 }}>
            Create an admin user in Firebase Auth (Email/Password) first.
          </div>
        </div>
      </div>
    </div>
  )
}
