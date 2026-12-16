// Mattermost (Time) follows the system appearance: light -> stime, dark -> stimedark.
// Runs on every https page but acts only where Mattermost's login cookies are
// (MMUSERID, MMCSRF), so no work address lives in this public repo. The theme is
// saved as the user's preference; the open page repaints through its websocket.
// A theme picked by hand other than stime/stimedark is left alone.
(() => {
  const cookie = (name) => {
    const c = document.cookie.split('; ').find((c) => c.startsWith(name + '='))
    return c ? decodeURIComponent(c.slice(name.length + 1)) : ''
  }
  const userId = cookie('MMUSERID')
  const csrf = cookie('MMCSRF')
  if (!userId || !csrf) return

  const THEMES = {
    light: { type: 'stime', codeTheme: 'github' },
    dark: { type: 'stimedark', codeTheme: 'monokai' },
  }
  const ours = new Set([THEMES.light.type, THEMES.dark.type])
  const dark = matchMedia('(prefers-color-scheme: dark)')

  const api = (path, opts = {}) => fetch('/api/v4' + path, {
    credentials: 'include',
    ...opts,
    headers: { 'X-Requested-With': 'XMLHttpRequest', 'X-CSRF-Token': csrf, 'Content-Type': 'application/json' },
  })

  let running = false
  let again = false
  async function sync() {
    if (running) { again = true; return }
    running = true
    try {
      const want = dark.matches ? THEMES.dark : THEMES.light
      const r = await api('/users/me/preferences/theme')
      const prefs = r.ok ? await r.json() : []
      // The global theme (name "") and any per-team ones.
      const byName = new Map(prefs.map((p) => [p.name, p]))
      if (!byName.has('')) byName.set('', null)
      const changes = []
      for (const [name, pref] of byName) {
        let type = ''
        try { type = pref ? JSON.parse(pref.value).type || '' : '' } catch (e) {}
        if (pref && !ours.has(type)) continue
        if (type === want.type) continue
        changes.push({ user_id: userId, category: 'theme', name, value: JSON.stringify(want) })
      }
      if (changes.length) await api('/users/' + userId + '/preferences', { method: 'PUT', body: JSON.stringify(changes) })
    } catch (e) {
      console.warn('mattermost-follow-theme:', e)
    } finally {
      running = false
      if (again) { again = false; sync() }
    }
  }

  dark.addEventListener('change', sync)
  sync()
})()
