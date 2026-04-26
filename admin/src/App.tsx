import { onAuthStateChanged, signOut, type User } from 'firebase/auth'
import { useEffect, useState } from 'react'
import { Navigate, Route, Routes, useNavigate } from 'react-router-dom'
import { auth } from './firebase'
import './App.css'
import LoginPage from './pages/LoginPage'
import VendorsPage from './pages/VendorsPage'

function App() {
  const [user, setUser] = useState<User | null>(null)
  const [loading, setLoading] = useState(true)
  const navigate = useNavigate()

  useEffect(() => {
    const unsub = onAuthStateChanged(auth, (u) => {
      setUser(u)
      setLoading(false)
    })
    return () => unsub()
  }, [])

  async function onSignOut() {
    await signOut(auth)
    navigate('/login')
  }

  if (loading) {
    return <div style={{ padding: 24 }}>Loading…</div>
  }

  return (
    <div>
      <header
        style={{
          padding: '16px 24px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          borderBottom: '1px solid var(--border)',
        }}
      >
        <div style={{ fontWeight: 700, color: 'var(--text-h)' }}>SnackyMap</div>
        {user ? (
          <div style={{ display: 'flex', gap: 12, alignItems: 'center' }}>
            <div style={{ fontSize: 14, opacity: 0.8 }}>{user.email}</div>
            <button type="button" onClick={() => void onSignOut()}>
              Sign out
            </button>
          </div>
        ) : null}
      </header>

      <Routes>
        <Route
          path="/login"
          element={
            user ? (
              <Navigate to="/vendors" replace />
            ) : (
              <LoginPage onSignedIn={() => navigate('/vendors')} />
            )
          }
        />
        <Route
          path="/vendors"
          element={user ? <VendorsPage /> : <Navigate to="/login" replace />}
        />
        <Route
          path="*"
          element={<Navigate to={user ? '/vendors' : '/login'} replace />}
        />
      </Routes>
    </div>
  )
}

export default App
