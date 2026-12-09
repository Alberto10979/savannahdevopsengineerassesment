import { useEffect, useState } from 'react'

const dateFormat = new Intl.DateTimeFormat('en', { dateStyle: 'medium' })

export default function App() {
  const [result, setResult] = useState({ status: 'loading' })

  useEffect(() => {
    const controller = new AbortController()

    async function loadAcquisitions() {
      try {
        const response = await fetch('/api/acquisitions', { signal: controller.signal })

        if (!response.ok) {
          throw new Error(`Request failed (${response.status})`)
        }

        const acquisitions = await response.json()
        if (!Array.isArray(acquisitions)) {
          throw new Error('Expected a list of acquisitions')
        }

        if (!controller.signal.aborted) {
          setResult({ status: 'success', acquisitions })
        }
      } catch {
        if (!controller.signal.aborted) {
          setResult({ status: 'error' })
        }
      }
    }

    loadAcquisitions()
    return () => controller.abort()
  }, [])

  return (
    <main>
      <h1>Acquisitions</h1>
      {result.status === 'loading' && <p role="status">Loading acquisitions…</p>}
      {result.status === 'error' && <p role="alert">Could not load acquisitions. Refresh the page to try again.</p>}
      {result.status === 'success' && (
        result.acquisitions.length === 0 ? (
          <p role="status">No acquisitions found.</p>
        ) : (
          <div className="table-container">
            <table aria-label="Acquisitions">
              <thead>
                <tr>
                  <th scope="col">ID</th>
                  <th scope="col">Name</th>
                  <th scope="col">Status</th>
                  <th scope="col">Created</th>
                </tr>
              </thead>
              <tbody>
                {result.acquisitions.map(({ id, name, status, createdAt }) => (
                  <tr key={id}>
                    <td>{id}</td>
                    <th scope="row">{name}</th>
                    <td className="acquisition-status">{status}</td>
                    <td><time dateTime={createdAt}>{dateFormat.format(new Date(createdAt))}</time></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )
      )}
    </main>
  )
}
