// Mattermost (Time) follows the system appearance. Dark: stimedark (Time's own
// dark theme), after saving the light theme in use. Light: that saved theme back;
// with no theme of one's own (the server's default theme) the preference is
// deleted, so the server's default comes back rather than stime. A dark theme picked by hand stays in dark mode, a light one in
// light mode. Runs on every https page but acts only where Mattermost's login
// cookies are (MMUSERID, MMCSRF), so no work address lives in this public repo.
// The theme is saved as the user's preference; the page repaints via websocket.
(() => {
  const cookie = (name) => {
    const c = document.cookie.split('; ').find((c) => c.startsWith(name + '='))
    return c ? decodeURIComponent(c.slice(name.length + 1)) : ''
  }
  const userId = cookie('MMUSERID')
  const csrf = cookie('MMCSRF')
  if (!userId || !csrf) return

  const DARK = JSON.stringify({ type: 'stimedark', codeTheme: 'monokai' })
  const LIGHT = JSON.stringify({ type: 'stime', codeTheme: 'github' })
  const NONE = ''
  const DARK_TYPES = ['stimedark', 'onyx', 'indigo', 'mattermost dark', 'windows dark']
  const LIGHT_TYPES = ['stime', 'denim', 'sapphire', 'quartz', 'mattermost', 'organization']
  const saved = (name) => 'mattermost-follow-theme:light:' + name
  const dark = matchMedia('(prefers-color-scheme: dark)')

  // A built-in theme by its name, a custom one by its background brightness.
  function isDark(value) {
    let t = {}
    try { t = JSON.parse(value) } catch (e) { return false }
    const type = String(t.type || '').toLowerCase()
    if (DARK_TYPES.includes(type)) return true
    if (LIGHT_TYPES.includes(type)) return false
    const m = /^#?([0-9a-f]{6})$/i.exec(t.centerChannelBg || '')
    if (!m) return false
    const n = parseInt(m[1], 16)
    return 0.299 * (n >> 16) + 0.587 * ((n >> 8) & 255) + 0.114 * (n & 255) < 128
  }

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
      const wantDark = dark.matches
      const r = await api('/users/me/preferences/theme')
      const prefs = r.ok ? await r.json() : []
      // The global theme (name "") and any per-team ones. No global one: the
      // server's default theme is in use; NONE remembers that.
      if (wantDark && !prefs.some((p) => p.name === '')) prefs.push({ name: '', value: NONE })
      const changes = []
      const removals = []
      const pref = (name, value) => ({ user_id: userId, category: 'theme', name, value })
      for (const p of prefs) {
        // LIGHT is only ever written by this script (older versions put it in
        // place of the server's default), never picked by hand: undo it.
        if (!wantDark && p.value === LIGHT) { removals.push(pref(p.name, p.value)); continue }
        if (p.value !== NONE && isDark(p.value) === wantDark) continue
        if (wantDark) {
          localStorage.setItem(saved(p.name), p.value)
          changes.push(pref(p.name, DARK))
        } else {
          const back = localStorage.getItem(saved(p.name))
          if (!back || back === NONE || back === LIGHT) removals.push(pref(p.name, p.value))
          else changes.push(pref(p.name, back))
        }
      }
      if (changes.length) await api('/users/' + userId + '/preferences', { method: 'PUT', body: JSON.stringify(changes) })
      if (removals.length) await api('/users/' + userId + '/preferences/delete', { method: 'POST', body: JSON.stringify(removals) })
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
