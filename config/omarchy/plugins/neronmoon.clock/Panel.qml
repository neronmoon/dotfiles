import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import Quickshell.Io
import "Model.js" as Model

// The clock's calendar popup: a month grid with ISO week numbers, built to
// sit beside the weather panel — same hero-over-detail composition, same
// spacing scale, same small-caps labels.
//
// The grid is a read-out rather than a picker: today is the only marked
// day, and the only thing that moves is which month is on screen —
// chevrons, the scroll wheel, and the arrow keys all step it.
//
// BarWidget.qml owns the bar label and hands this panel the button to
// anchor against.
Panel {
  id: root
  moduleName: "omarchy.clock"
  ipcTarget: "omarchy.clock"
  manageIpc: false

  property var anchorItem: null

  // The bar tracks the widget mounted in its slot — BarWidget.qml — not this
  // nested panel. Everything the bar identifies a panel by has to be that
  // widget: the popout coordinator (and with it the open-panel dot under the
  // pill) compares against `slot.activeItem`, and switchPanelFrom looks the
  // slot up the same way.
  property var hostWidget: null
  readonly property var barIdentity: hostWidget || root

  // ---- Today. The wall clock keeps this honest across midnight so the
  //      highlight rolls over without the panel being reopened.
  property date today: new Date()
  readonly property string todayKey: Model.keyForDate(today)

  // The month on screen. Stepping moves this and nothing else: the grid is
  // a read-out, not a picker, so there is no per-day cursor to keep in sync.
  property int viewYear: today.getFullYear()
  property int viewMonth: today.getMonth()
  // A wheel notch steps one month, and a touchpad adds up its smaller deltas
  // until they make a notch's worth.
  property real wheelAccumulator: 0

  // Local noon, so a first of the month with no midnight (Havana, April 2012)
  // still names its own month; UTC would name the previous one west of Greenwich.
  readonly property date viewDate: new Date(viewYear, viewMonth, 1, 12)
  readonly property bool viewingCurrentMonth: viewYear === today.getFullYear() && viewMonth === today.getMonth()

  // Pinned to today, not to the month being browsed — stepping through the
  // calendar does not change how much of the year is gone.
  readonly property real yearDone: Model.yearProgress(today.getFullYear(), today.getMonth(), today.getDate())
  readonly property int yearDonePercent: Model.yearProgressPercent(today.getFullYear(), today.getMonth(), today.getDate())

  // Memento mori, for anyone who goes looking: double-tapping the year bar
  // asks for a birth year and a life expectancy, and a second bar tracks one
  // against the other. A birth year rather than an age, so it keeps counting
  // on its own. Without one the bar stays hidden.
  readonly property int birthYear: Model.parseBirthYear(setting("birthYear", 0), today.getFullYear())
  readonly property int age: Model.ageFromBirthYear(birthYear, today.getFullYear())
  readonly property int lifeExpectancy: Model.parseLifeExpectancy(setting("lifeExpectancy", 0))
  readonly property real lifeDone: Model.lifeProgress(age, lifeExpectancy)
  readonly property int lifeDonePercent: Model.lifeProgressPercent(age, lifeExpectancy)
  property bool editingLife: false

  // Unset falls through to the locale's own first day, so a fresh install
  // starts out matching the rest of the desktop rather than a hardcoded
  // convention. Clicking the grid's "W" heading writes the choice back to
  // shell.json.
  readonly property int weekStart: Model.normalizedWeekStart(setting("weekStartDay", null), labelLocale.firstDayOfWeek)
  // Names and the default week start follow the Omarchy language rather than
  // the system locale, which only catches up at the next login.
  readonly property var labelLocale: Qt.locale(Commons.I18n.formatLocale)
  // Qt's MMMM is the genitive form ("октября"), right beside a day but not
  // in a month heading, so the title takes the standalone name ("октябрь")
  // and lets each language order it against the year.
  readonly property string monthYearLabel: Commons.I18n.t("clock.monthYear")
    .arg(labelLocale.standaloneMonthName(viewMonth, Locale.LongFormat))
    .arg(viewDate.toLocaleDateString(labelLocale, "yyyy"))
  readonly property string nextWeekStartLabel: labelLocale.dayName(Model.toggledWeekStart(weekStart), Locale.LongFormat)
  readonly property var weekdays: Model.weekdayOrder(weekStart)
  readonly property var weeks: Model.monthGrid(viewYear, viewMonth, weekStart, todayKey)


  // Guarded so the widget renders before the bar is injected (the bar-widget
  // contract instantiates it bare).
  readonly property color contentForeground: bar ? bar.foreground : Commons.Color.foreground
  readonly property string contentFontFamily: bar ? bar.fontFamily : Style.font.family

  // The shell runs denser than Omarchy's default ([spacing] scale in
  // shell.toml); the calendar keeps full spacing and roomier cells, so the
  // grid reads at a glance. Font size still scales it.
  function sp(px) {
    var n = Number(px) * Style.effectiveSpacingScale / Math.max(0.1, Style.spacingScale)
    return n > 0 ? Math.max(1, Math.round(n)) : 0
  }
  function tint(alpha) {
    return Qt.rgba(root.contentForeground.r, root.contentForeground.g, root.contentForeground.b, alpha)
  }

  readonly property int cellWidth: root.sp(30)
  readonly property int cellHeight: root.sp(22)
  readonly property int cellSpacing: root.sp(3)
  readonly property int weekColumnWidth: root.sp(24)
  readonly property int gutterWidth: root.sp(8)
  readonly property int gridWidth: weekColumnWidth + gutterWidth + 7 * cellWidth + 8 * cellSpacing

  function open() {
    refresh()
    root.controller.show()
  }

  function close() {
    // Dismissing the panel mid-edit would otherwise leave the inputs up,
    // waiting behind a closed popup for the next time it opens.
    if (root.editingLife) root.cancelEditingLife()
    root.controller.hide()
  }

  function toggle() {
    if (root.opened) root.close()
    else root.open()
  }

  function switchPanel(direction) {
    if (root.bar && typeof root.bar.switchPanelFrom === "function")
      return root.bar.switchPanelFrom(root.barIdentity, direction)
    return false
  }

  function refresh() {
    root.today = new Date()
    root.goToToday()
  }

  // The same catch-up for the calendar's own clock, which is how today moves
  // after a sleep that crossed midnight. Its onDateChanged keeps a browsed
  // month, where refresh() would send it back to today.
  function resync() {
    clock.resync()
  }

  function goToToday() {
    root.viewYear = today.getFullYear()
    root.viewMonth = today.getMonth()
  }

  function moveMonth(delta) {
    var next = Model.stepMonth(viewYear, viewMonth, delta)
    root.viewYear = next.year
    root.viewMonth = next.month
  }

  function moveYear(delta) {
    moveMonth(delta * 12)
  }

  // Applied locally first so the panel redraws on the click itself; the
  // shell.json write comes back through the bar as the same value. With no
  // writable entry (the widget is not in the layout) it stays a session-only
  // preference rather than doing nothing. The host widget builds its own
  // entry when the label format is cycled, so it has to be kept in step or
  // it would write this key straight back out from a stale copy.
  function persistSettings(values) {
    var entry = { id: root.moduleName }
    for (var existing in root.settings) if (existing !== "id") entry[existing] = root.settings[existing]
    for (var key in values) entry[key] = values[key]

    root.settings = entry
    if (root.hostWidget && "settings" in root.hostWidget) root.hostWidget.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
  }

  function setWeekStart(day) {
    var next = Model.normalizedWeekStart(day, root.weekStart)
    if (next === root.weekStart) return
    persistSettings({ weekStartDay: Model.weekStartSettingName(next) })
  }

  function startEditingLife() {
    root.editingLife = true
    Qt.callLater(function() {
      var content = panel.loadedContent
      if (!content) return
      var bornField = content.bornField
      var expectancyField = content.expectancyField
      bornField.text = root.birthYear > 0 ? String(root.birthYear) : ""
      expectancyField.text = String(root.lifeExpectancy)
      bornField.selectAll()
      bornField.forceActiveFocus()
    })
  }

  function cancelEditingLife() {
    root.editingLife = false
    Qt.callLater(function() { if (panel.loadedContent) panel.loadedContent.forceActiveFocus() })
  }

  // Shared by both fields: Tab hops to the other one, Enter commits the pair,
  // Escape drops the lot.
  function handleLifeKey(event, other) {
    if (event.key === Qt.Key_Escape) {
      root.cancelEditingLife()
      event.accepted = true
    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      root.commitLife()
      event.accepted = true
    } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
      other.selectAll()
      other.forceActiveFocus()
      event.accepted = true
    }
  }

  // Double-tapping the life bar puts it away again. The expectancy stays in
  // the config so setting a birth year again brings your own number back
  // rather than the default.
  function clearLife() {
    if (root.birthYear <= 0) return
    persistSettings({ birthYear: 0 })
  }

  function commitLife() {
    var content = panel.loadedContent
    if (!content) return
    var bornField = content.bornField
    var expectancyField = content.expectancyField
    var born = Model.parseBirthYear(bornField.text, today.getFullYear())
    var span = Model.parseLifeExpectancy(expectancyField.text)
    if (born !== root.birthYear || span !== root.lifeExpectancy)
      persistSettings({ birthYear: born, lifeExpectancy: span })
    cancelEditingLife()
  }

  function toggleWeekStart() {
    setWeekStart(Model.toggledWeekStart(root.weekStart))
  }

  // English short day names, matching the rest of the interface.
  function weekdayLabel(weekday) {
    return String(labelLocale.dayName(weekday, Locale.ShortFormat)).toUpperCase()
  }

  WallClock {
    id: clock
    onDateChanged: {
      if (Model.keyForDate(clock.date) === String(root.todayKey)) return
      var followToday = root.viewingCurrentMonth
      root.today = clock.date
      if (followToday) root.goToToday()
    }
  }

  // ---- Extra time zones above the calendar. IANA ids live in shell.json
  //      (timeZones); their UTC offsets come from `date`, so daylight saving
  //      is the system tz database's business, not ours. Re-read on open,
  //      on every change of the list and each minute while the popup is up.
  readonly property var timeZones: {
    var list = setting("timeZones", null)
    return Array.isArray(list) ? list : ["Europe/Kaliningrad", "Europe/Moscow"]
  }
  property var zoneInfo: ({})
  property var allZones: []
  property bool addingZone: false
  property string zoneQuery: ""
  property int zoneSuggestionIndex: 0
  readonly property var zoneSuggestions: {
    var q = zoneQuery.trim().toLowerCase().replace(/ /g, "_")
    if (q === "") return []
    var out = []
    for (var i = 0; i < allZones.length && out.length < 6; i++) {
      var z = allZones[i]
      if (z.toLowerCase().indexOf(q) >= 0 && timeZones.indexOf(z) < 0) out.push(z)
    }
    return out
  }

  onTimeZonesChanged: refreshZones()
  onOpenedChanged: if (opened) refreshZones()

  function refreshZones() {
    if (root.timeZones.length === 0) { root.zoneInfo = ({}); return }
    zoneProc.command = ["sh", "-c", 'for z; do printf "%s\\t" "$z"; TZ="$z" date "+%z %Z"; done', "sh"].concat(root.timeZones)
    zoneProc.running = false
    zoneProc.running = true
  }

  function parseZones(text) {
    var info = {}
    var lines = String(text || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var m = lines[i].match(/^(\S+)\t([+-])(\d\d)(\d\d) (\S+)/)
      if (!m) continue
      var minutes = (Number(m[3]) * 60 + Number(m[4])) * (m[2] === "-" ? -1 : 1)
      info[m[1]] = { offset: minutes, abbr: /^[+-]\d/.test(m[5]) ? "" : m[5] }
    }
    root.zoneInfo = info
  }

  function zoneTime(id, now) {
    var info = root.zoneInfo[id]
    if (!info) return { time: "--:--", hint: "", abbr: "" }
    var shifted = new Date(now.getTime() + info.offset * 60000)
    function pad(n) { return n < 10 ? "0" + n : String(n) }
    var diff = info.offset + now.getTimezoneOffset()
    var hint = ""
    if (diff !== 0) {
      var a = Math.abs(diff)
      hint = (diff > 0 ? "+" : "−") + Math.floor(a / 60) + (a % 60 ? ":" + pad(a % 60) : "") + " ч"
    }
    var localDay = new Date(now.getFullYear(), now.getMonth(), now.getDate())
    var zoneDay = new Date(shifted.getUTCFullYear(), shifted.getUTCMonth(), shifted.getUTCDate())
    var dayDiff = Math.round((zoneDay - localDay) / 86400000)
    if (dayDiff < 0) hint += ", вчера"
    else if (dayDiff > 0) hint += ", завтра"
    return { time: pad(shifted.getUTCHours()) + ":" + pad(shifted.getUTCMinutes()), hint: hint, abbr: info.abbr }
  }

  function startAddingZone() {
    if (root.allZones.length === 0) zoneListProc.running = true
    root.zoneQuery = ""
    root.zoneSuggestionIndex = 0
    root.addingZone = true
    Qt.callLater(function() {
      var content = panel.loadedContent
      if (!content) return
      content.zoneField.text = ""
      content.zoneField.forceActiveFocus()
    })
  }

  function stopAddingZone() {
    root.addingZone = false
    Qt.callLater(function() { if (panel.loadedContent) panel.loadedContent.forceActiveFocus() })
  }

  function addZone(id) {
    if (!id || root.timeZones.indexOf(id) >= 0) return
    persistSettings({ timeZones: root.timeZones.concat([id]) })
    stopAddingZone()
  }

  function removeZone(id) {
    persistSettings({ timeZones: root.timeZones.filter(function(z) { return z !== id }) })
  }

  function handleZoneKey(event) {
    var n = root.zoneSuggestions.length
    if (event.key === Qt.Key_Escape) {
      root.stopAddingZone(); event.accepted = true
    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      if (n > 0) root.addZone(root.zoneSuggestions[Math.min(root.zoneSuggestionIndex, n - 1)])
      event.accepted = true
    } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) {
      if (n > 0) root.zoneSuggestionIndex = (root.zoneSuggestionIndex + 1) % n
      event.accepted = true
    } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) {
      if (n > 0) root.zoneSuggestionIndex = (root.zoneSuggestionIndex + n - 1) % n
      event.accepted = true
    }
  }

  // ---- Production calendar (RU): off days, holidays and transfers from
  //      isdayoff.ru, one string per year with a digit per day (0 work,
  //      1 off, 2 shortened). Cached in ~/.cache/neronmoon-clock, refetched
  //      weekly; offline the cache stands, and with none at all the grid
  //      falls back to plain Saturdays and Sundays.
  readonly property string holidayCountry: String(setting("holidayCalendar", "ru"))
  property var prodCalendar: ({})
  property var prodRequested: ({})

  function loadProdYears() {
    if (root.holidayCountry === "") return
    var want = []
    for (var y = root.viewYear - 1; y <= root.viewYear + 1; y++)
      if (!root.prodRequested[y]) want.push(String(y))
    if (want.length === 0 || prodProc.running) return
    var req = Object.assign({}, root.prodRequested)
    want.forEach(function(y) { req[y] = true })
    root.prodRequested = req
    prodProc.command = ["sh", "-c",
      'cc="$1"; shift; d="$HOME/.cache/neronmoon-clock"; mkdir -p "$d"\n' +
      'for y; do f="$d/$cc-$y.txt"\n' +
      '  if [ ! -s "$f" ] || [ -n "$(find "$f" -mtime +7)" ]; then\n' +
      '    t=$(curl -fsS -m 10 "https://isdayoff.ru/api/getdata?year=$y&cc=$cc&pre=1" 2>/dev/null)\n' +
      '    case "$t" in *[!0-9]*|"") ;; *) [ ${#t} -ge 365 ] && printf "%s" "$t" > "$f" ;; esac\n' +
      '  fi\n' +
      '  [ -s "$f" ] && printf "%s:%s\\n" "$y" "$(cat "$f")"\n' +
      'done', "sh", root.holidayCountry].concat(want)
    prodProc.running = true
  }

  function dayCode(cell) {
    var data = root.prodCalendar[cell.year]
    if (!data) return cell.weekend ? "1" : "0"
    var idx = Math.round((Date.UTC(cell.year, cell.month, cell.day) - Date.UTC(cell.year, 0, 1)) / 86400000)
    var ch = data.charAt(idx)
    return ch === "" ? (cell.weekend ? "1" : "0") : ch
  }

  // Public holidays (Labour Code art. 112) by MM-DD, for the background
  // mark and the hover name; isdayoff only says off/on.
  readonly property var holidayNames: ({
    "01-01": "Новый год", "01-02": "Новогодние каникулы", "01-03": "Новогодние каникулы",
    "01-04": "Новогодние каникулы", "01-05": "Новогодние каникулы", "01-06": "Новогодние каникулы",
    "01-07": "Рождество Христово", "01-08": "Новогодние каникулы",
    "02-23": "День защитника Отечества", "03-08": "Международный женский день",
    "05-01": "Праздник Весны и Труда", "05-09": "День Победы",
    "06-12": "День России", "11-04": "День народного единства"
  })

  function pad2(n) { return n < 10 ? "0" + n : String(n) }

  // kind: "holiday" | "transfer" (weekday off by decree) | "workday" (weekend
  // worked by decree) | "short" | "weekend" | "" ; name for the tooltip.
  function dayInfo(cell) {
    var code = dayCode(cell)
    var name = root.holidayCountry === "ru" ? root.holidayNames[pad2(cell.month + 1) + "-" + pad2(cell.day)] : undefined
    if (code === "1" && name) return { kind: "holiday", name: name }
    if (code === "1" && !cell.weekend) return { kind: "transfer", name: "Выходной (перенос)" }
    if (code === "1") return { kind: "weekend", name: "" }
    if (code === "2") return { kind: "short", name: "Сокращённый день" }
    if (cell.weekend && root.prodCalendar[cell.year]) return { kind: "workday", name: "Рабочий день (перенос)" }
    return { kind: "", name: "" }
  }

  onViewYearChanged: loadProdYears()
  onHolidayCountryChanged: { root.prodRequested = ({}); root.prodCalendar = ({}); loadProdYears() }
  Component.onCompleted: loadProdYears()

  Process {
    id: prodProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var next = Object.assign({}, root.prodCalendar)
        String(text || "").split("\n").forEach(function(line) {
          var m = line.match(/^(\d{4}):([0-9]+)$/)
          if (m) next[Number(m[1])] = m[2]
        })
        root.prodCalendar = next
      }
    }
    onExited: Qt.callLater(root.loadProdYears)
  }

  WallClock {
    id: zoneClock
    step: 60000
    onDateChanged: if (root.opened) root.refreshZones()
  }

  Process {
    id: zoneProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.parseZones(text)
    }
  }

  Process {
    id: zoneListProc
    command: ["timedatectl", "list-timezones"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.allZones = String(text || "").split("\n").filter(function(z) { return z !== "" })
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.barIdentity
    bar: root.bar
    open: root.opened
    // Anchor under the widget rather than the middle of the bar, so the
    // popup follows wherever the widget is placed.
    centerOnBar: false
    focusTarget: panel.loadedContent
    padding: root.sp(14)
    contentWidth: panel.fittedContentWidth(root.gridWidth + panel.padding * 2 + 2 * Math.max(1, Style.space(2)) + 2)
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      id: keyCatcher
      property alias bornField: bornField
      property alias expectancyField: expectancyField
      property alias zoneField: zoneField
      implicitHeight: calendarColumn.implicitHeight
      anchors.fill: parent
      blocked: root.editingLife || root.addingZone
      onMoveRequested: function(dx, dy) {
        if (dx !== 0) root.moveMonth(dx)
        if (dy !== 0) root.moveYear(dy)
      }
      onActivateRequested: root.goToToday()
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) {
        if (t === "[") root.moveMonth(-1)
        else if (t === "]") root.moveMonth(1)
        else if (t === "{") root.moveYear(-1)
        else if (t === "}") root.moveYear(1)
        else if (t === "t" || t === "T") root.goToToday()
        else if (t === "w" || t === "W") root.toggleWeekStart()
        else if (t === "z" || t === "Z") root.startAddingZone()
      }

      Flickable {
        id: calendarScroll
        anchors.fill: parent
        contentWidth: calendarColumn.width
        contentHeight: calendarColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height || contentWidth > width

        Column {
          id: calendarColumn
          // Never narrower than the grid. The popup width is capped to what
          // the screen allows, and a fixed seven-column grid would otherwise
          // lose its last days off the edge instead of scrolling.
          width: Math.max(calendarScroll.width, gridColumn.width)
          spacing: root.sp(8)

          // ---- Time zones: one row each, × on hover removes it, + adds.
          Item {
            width: parent.width
            height: zonesColumn.height + root.sp(4)

            Column {
              id: zonesColumn
              anchors.horizontalCenter: parent.horizontalCenter
              width: gridColumn.width
              spacing: root.sp(4)

              Item {
                width: parent.width
                height: addZoneButton.height

                Text {
                  anchors.left: parent.left
                  anchors.verticalCenter: parent.verticalCenter
                  textFormat: Text.PlainText
                  text: "ЧАСОВЫЕ ПОЯСА"
                  color: root.tint(0.4)
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.caption
                  font.letterSpacing: 1
                  font.bold: true
                }

                PanelActionButton {
                  id: addZoneButton
                  anchors.right: parent.right
                  anchors.rightMargin: -root.sp(6)
                  anchors.verticalCenter: parent.verticalCenter
                  iconText: root.addingZone ? "󰅖" : "󰐕"
                  tooltipText: root.addingZone ? "Отмена (Esc)" : "Добавить часовой пояс (Z)"
                  foreground: root.contentForeground
                  fontFamily: root.contentFontFamily
                  onClicked: root.addingZone ? root.stopAddingZone() : root.startAddingZone()
                }
              }

              Column {
                visible: root.addingZone
                width: parent.width
                spacing: root.sp(2)

                TextField {
                  id: zoneField
                  width: parent.width
                  placeholderText: "Europe/Berlin, tokyo, utc…"
                  foreground: root.contentForeground
                  font.family: root.contentFontFamily
                  onTextChanged: { root.zoneQuery = text; root.zoneSuggestionIndex = 0 }
                  Keys.onPressed: function(event) { root.handleZoneKey(event) }
                }

                Repeater {
                  model: root.zoneSuggestions

                  Rectangle {
                    required property var modelData
                    required property int index
                    width: parent.width
                    height: suggestionText.implicitHeight + root.sp(6)
                    radius: Style.cornerRadius
                    color: index === root.zoneSuggestionIndex || suggestionMouse.containsMouse
                      ? Style.hoverFillFor(root.contentForeground, Commons.Color.accent)
                      : "transparent"

                    Text {
                      id: suggestionText
                      anchors.left: parent.left
                      anchors.leftMargin: root.sp(6)
                      anchors.verticalCenter: parent.verticalCenter
                      textFormat: Text.PlainText
                      text: modelData
                      color: root.contentForeground
                      font.family: root.contentFontFamily
                      font.pixelSize: Style.font.bodySmall
                    }

                    MouseArea {
                      id: suggestionMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: root.addZone(modelData)
                    }
                  }
                }
              }

              Repeater {
                model: root.timeZones

                Item {
                  id: zoneRow
                  required property var modelData
                  readonly property var zone: root.zoneTime(modelData, zoneClock.date)
                  width: zonesColumn.width
                  height: Math.max(zoneTimeText.implicitHeight, removeZoneButton.height)

                  HoverHandler { id: zoneHover }

                  Text {
                    id: zoneName
                    anchors.left: parent.left
                    anchors.baseline: zoneTimeText.baseline
                    textFormat: Text.PlainText
                    text: modelData
                    color: root.contentForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.bodySmall
                  }

                  Text {
                    anchors.left: zoneName.right
                    anchors.leftMargin: root.sp(6)
                    anchors.baseline: zoneTimeText.baseline
                    textFormat: Text.PlainText
                    text: zone.abbr
                    color: root.tint(0.4)
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.caption
                  }

                  Text {
                    id: zoneTimeText
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: zone.time
                    color: root.contentForeground
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.body
                    font.bold: true
                  }

                  Text {
                    visible: !zoneHover.hovered
                    anchors.right: zoneTimeText.left
                    anchors.rightMargin: root.sp(8)
                    anchors.baseline: zoneTimeText.baseline
                    textFormat: Text.PlainText
                    text: zone.hint
                    color: root.tint(0.4)
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.caption
                  }

                  PanelActionButton {
                    id: removeZoneButton
                    visible: zoneHover.hovered
                    anchors.right: zoneTimeText.left
                    anchors.rightMargin: root.sp(4)
                    anchors.verticalCenter: parent.verticalCenter
                    iconText: "󰅖"
                    tooltipText: "Убрать"
                    foreground: root.contentForeground
                    hoverColor: Commons.Color.urgent !== undefined ? Commons.Color.urgent : root.contentForeground
                    fontFamily: root.contentFontFamily
                    onClicked: root.removeZone(modelData)
                  }
                }
              }
            }
          }

          // ---- Month stepping, spanning the grid it drives. The chevrons
          //      sit on the grid's outer bounds, the same edges the year
          //      rail above uses, so the row reads as the panel's other
          //      full-width rail instead of a cluster floating in space.
          //      The label is centered and fixed-width, so it holds still
          //      from "MAY" to "SEPTEMBER".
          Item {
            width: parent.width
            height: monthNav.height

            // Compact: chevrons hug a narrow fixed-width label in the middle.
            Row {
              id: monthNav
              anchors.horizontalCenter: parent.horizontalCenter
              spacing: 0

              PanelActionButton {
                anchors.verticalCenter: parent.verticalCenter
                iconText: Commons.I18n.rightToLeft ? "󰅂" : "󰅁"
                tooltipText: Commons.I18n.t("clock.previousMonth")
                foreground: root.contentForeground
                fontFamily: root.contentFontFamily
                fontSize: Style.font.bodySmall
                onClicked: root.moveMonth(-1)
              }

              Text {
                id: monthLabel
                textFormat: Text.PlainText
                anchors.verticalCenter: parent.verticalCenter
                width: root.sp(110)
                horizontalAlignment: Text.AlignHCenter
                text: root.monthYearLabel.toUpperCase()
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                font.letterSpacing: 1
              }

              PanelActionButton {
                anchors.verticalCenter: parent.verticalCenter
                iconText: Commons.I18n.rightToLeft ? "󰅁" : "󰅂"
                tooltipText: Commons.I18n.t("clock.nextMonth")
                foreground: root.contentForeground
                fontFamily: root.contentFontFamily
                fontSize: Style.font.bodySmall
                onClicked: root.moveMonth(1)
              }
            }
          }

          // ---- Hero: today, centered. Once the view has stepped back
          //      it is also the way home — clicking the date you are
          //      looking for beats hunting for a reset button.
          Item {
            visible: false
            width: parent.width
            height: heroRow.height

            Row {
              id: heroRow
              anchors.horizontalCenter: parent.horizontalCenter
              spacing: root.sp(8)

              Text {
                // Baseline-aligned, not center-aligned: "July 26" carries a
                // descender, so centering the two boxes leaves the icon
                // sitting visibly low against the digits.
                anchors.baseline: heroDate.baseline
                text: "󰃭"
                color: heroMouse.containsMouse
                  ? Style.hoverStateColor(root.contentForeground, Commons.Color.accent)
                  : root.contentForeground
                font.family: root.contentFontFamily
                // Decorative, and deliberately outside the Style.font.*
                // scale. Sized so the glyph reads at the cap height of the
                // date beside it rather than towering over it.
                font.pixelSize: 18
              }

              Text {
                id: heroDate
                textFormat: Text.PlainText
                anchors.verticalCenter: parent.verticalCenter
                text: root.today.toLocaleDateString(root.labelLocale, Commons.I18n.t("clock.dayMonthFormat"))
                color: heroMouse.containsMouse
                  ? Style.hoverStateColor(root.contentForeground, Commons.Color.accent)
                  : root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: 20
                font.bold: true
              }
            }

            MouseArea {
              id: heroMouse
              x: heroRow.x
              y: heroRow.y
              width: heroRow.width
              height: heroRow.height
              enabled: !root.viewingCurrentMonth
              hoverEnabled: enabled
              cursorShape: Qt.PointingHandCursor
              onClicked: root.goToToday()

              PanelToolTip {
                visible: heroMouse.containsMouse
                text: Commons.I18n.t("clock.backToToday")
                fontFamily: root.contentFontFamily
              }
            }
          }

          // ---- Year progress, doubling as the rule under the hero:
          //      a plain hairline said nothing, and whole days done
          //      over days in the year says the same thing louder.
          Item {
            visible: false
            width: parent.width
            height: yearBlock.y + yearBlock.height

            Item {
              id: yearBlock
              y: root.sp(6)
              anchors.horizontalCenter: parent.horizontalCenter
              width: gridColumn.width
              height: Math.max(yearLabel.implicitHeight, root.sp(10))

              TapHandler {
                enabled: !root.editingLife
                onDoubleTapped: root.startEditingLife()
              }

              Row {
                visible: root.editingLife
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.sp(10)

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: Commons.I18n.t("clock.born")
                  textFormat: Text.PlainText
                  color: Qt.darker(root.contentForeground, 1.5)
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.bodySmall
                  font.letterSpacing: 1
                }

                TextField {
                  id: bornField
                  width: root.sp(70)
                  anchors.verticalCenter: parent.verticalCenter
                  placeholderText: Commons.I18n.t("clock.year")
                  foreground: root.contentForeground
                  font.family: root.contentFontFamily
                  inputMethodHints: Qt.ImhDigitsOnly

                  Keys.onPressed: function(event) { root.handleLifeKey(event, expectancyField) }
                }

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.verticalCenterOffset: 0
                  leftPadding: root.sp(6)
                  text: Commons.I18n.t("clock.liveTo")
                  textFormat: Text.PlainText
                  color: Qt.darker(root.contentForeground, 1.5)
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.bodySmall
                  font.letterSpacing: 1
                }

                TextField {
                  id: expectancyField
                  width: root.sp(60)
                  anchors.verticalCenter: parent.verticalCenter
                  placeholderText: "90"
                  foreground: root.contentForeground
                  font.family: root.contentFontFamily
                  inputMethodHints: Qt.ImhDigitsOnly

                  Keys.onPressed: function(event) { root.handleLifeKey(event, bornField) }
                }
              }

              Text {
                id: yearLabel
                textFormat: Text.PlainText
                visible: !root.editingLife
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: Commons.I18n.formatNumber(root.today.getFullYear())
                color: Qt.darker(root.contentForeground, 1.5)
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
                font.letterSpacing: 1
              }

              Text {
                id: yearPercent
                textFormat: Text.PlainText
                visible: !root.editingLife
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: Commons.I18n.formatNumber(root.yearDonePercent) + "%"
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }

              Rectangle {
                id: yearTrack
                visible: !root.editingLife
                anchors.left: yearLabel.right
                anchors.right: yearPercent.left
                anchors.leftMargin: root.sp(12)
                anchors.rightMargin: root.sp(12)
                anchors.verticalCenter: parent.verticalCenter
                height: root.sp(6)
                radius: Style.cornerRadius > 0 ? height / 2 : 0
                color: Qt.rgba(root.contentForeground.r, root.contentForeground.g, root.contentForeground.b, 0.12)

                Rectangle {
                  width: Math.round(parent.width * root.yearDone)
                  height: parent.height
                  radius: parent.radius
                  color: Style.selectedStateColor(root.contentForeground, Commons.Color.accent)

                  Behavior on width { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
                }
              }
            }
          }

          // ---- Memento mori. Only here once someone has gone looking and
          //      given an age; the same rail as the year above it, measured
          //      against a nominal lifetime.
          Item {
            visible: false
            width: parent.width
            height: visible ? lifeBlock.height : 0

            Item {
              id: lifeBlock
              anchors.horizontalCenter: parent.horizontalCenter
              width: gridColumn.width
              height: Math.max(lifeLabel.implicitHeight, root.sp(10))

              Text {
                id: lifeLabel
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: Commons.I18n.t("clock.life")
                textFormat: Text.PlainText
                color: Qt.darker(root.contentForeground, 1.5)
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
                font.letterSpacing: 1
              }

              Text {
                id: lifePercent
                textFormat: Text.PlainText
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: Commons.I18n.formatNumber(root.lifeDonePercent) + "%"
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.bodySmall
              }

              Rectangle {
                anchors.left: lifeLabel.right
                anchors.right: lifePercent.left
                anchors.leftMargin: root.sp(12)
                anchors.rightMargin: root.sp(12)
                anchors.verticalCenter: parent.verticalCenter
                height: root.sp(6)
                radius: Style.cornerRadius > 0 ? height / 2 : 0
                color: Qt.rgba(root.contentForeground.r, root.contentForeground.g, root.contentForeground.b, 0.12)

                Rectangle {
                  width: Math.round(parent.width * root.lifeDone)
                  height: parent.height
                  radius: parent.radius
                  color: Style.selectedStateColor(root.contentForeground, Commons.Color.accent)

                  Behavior on width { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
                }
              }

              TapHandler {
                onDoubleTapped: root.clearLife()
              }

              MouseArea {
                id: lifeMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton

                PanelToolTip {
                  visible: lifeMouse.containsMouse
                  text: "Memento Mori"
                  fontFamily: root.contentFontFamily
                }
              }
            }
          }

          // ---- Month grid: week numbers down a gutter on the left, then
          //      the seven day columns. Always six rows, so the popup is
          //      exactly as tall in February as it is in August.
          Item {
            width: parent.width
            height: gridColumn.y + gridColumn.height

            WheelHandler {
              onWheel: function(event) {
                var wheel = Util.wheelSteps(root.wheelAccumulator, event.angleDelta.y)
                root.wheelAccumulator = wheel.remainder
                if (wheel.steps !== 0) root.moveMonth(-wheel.steps)
              }
            }

            Column {
              id: gridColumn
              // The meter above is a solid rule; the grid needs room to
              // read as its own block rather than hanging off it.
              y: root.sp(4)
              anchors.horizontalCenter: parent.horizontalCenter
              spacing: root.sp(3)

              Row {
                id: headerRow
                spacing: root.cellSpacing

                // The week-number heading doubles as the week-start toggle.
                // It is the one control in the panel whose meaning is not
                // self-evident, so it carries a tooltip naming the day the
                // click will switch to.
                Rectangle {
                  width: root.weekColumnWidth
                  height: root.sp(16)
                  radius: Style.cornerRadius
                  color: weekStartMouse.containsMouse
                    ? Style.hoverFillFor(root.contentForeground, Commons.Color.accent)
                    : "transparent"

                  Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: Commons.I18n.t("clock.weekShort")
                    color: weekStartMouse.containsMouse
                      ? Style.hoverStateColor(root.contentForeground, Commons.Color.accent)
                      : root.tint(0.4)
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.caption
                    font.letterSpacing: 1
                    font.bold: true
                  }

                  MouseArea {
                    id: weekStartMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleWeekStart()
                  }

                  PanelToolTip {
                    visible: weekStartMouse.containsMouse
                    text: Commons.I18n.t("clock.startWeeksOn").arg(root.nextWeekStartLabel)
                    fontFamily: root.contentFontFamily
                  }
                }

                Item {
                  width: root.gutterWidth
                  height: root.sp(16)
                }

                Repeater {
                  model: root.weekdays

                  Text {
                    textFormat: Text.PlainText
                    required property var modelData
                    width: root.cellWidth
                    height: root.sp(16)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: root.weekdayLabel(modelData)
                    color: root.tint(modelData === 0 || modelData === 6 ? 0.35 : 0.65)
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.caption
                    font.letterSpacing: 1
                    font.bold: true
                  }
                }
              }

              Repeater {
                model: root.weeks

                Row {
                  required property var modelData
                  spacing: root.cellSpacing

                  Text {
                    textFormat: Text.PlainText
                    width: root.weekColumnWidth
                    height: root.cellHeight
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: Commons.I18n.formatNumber(modelData.week)
                    color: root.tint(0.4)
                    font.family: root.contentFontFamily
                    font.pixelSize: Style.font.caption
                  }

                  Item {
                    width: root.gutterWidth
                    height: root.cellHeight
                  }

                  Repeater {
                    model: modelData.days

                    Rectangle {
                      id: dayCell
                      required property var modelData
                      // Production calendar: holidays on a red fill, other off
                      // days red, shortened days dotted; hover names the day.
                      readonly property var info: root.dayInfo(modelData)
                      readonly property bool off: info.kind === "holiday" || info.kind === "transfer" || info.kind === "weekend"
                      readonly property color red: Commons.Color.urgent
                      readonly property real fade: modelData.inMonth ? 1 : 0.4

                      width: root.cellWidth
                      height: root.cellHeight
                      radius: Style.cornerRadius
                      color: modelData.today ? Commons.Color.accent
                        : info.kind === "holiday" ? Qt.rgba(red.r, red.g, red.b, 0.28 * fade)
                        : info.kind === "transfer" ? Qt.rgba(red.r, red.g, red.b, 0.14 * fade)
                        : "transparent"
                      border.width: modelData.today && info.kind === "holiday" ? Math.max(1, root.sp(2)) : 0
                      border.color: red

                      Rectangle {
                        visible: dayCell.info.kind === "short"
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: root.sp(2)
                        width: root.sp(4)
                        height: width
                        radius: width / 2
                        color: modelData.today ? Commons.Color.popups.background : dayCell.red
                        opacity: dayCell.fade
                      }

                      Text {
                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: Commons.I18n.formatNumber(modelData.day)
                        color: modelData.today ? Commons.Color.popups.background
                          : dayCell.off ? Qt.rgba(dayCell.red.r, dayCell.red.g, dayCell.red.b, modelData.inMonth ? 1 : 0.35)
                          : root.tint(modelData.inMonth ? 1 : 0.25)
                        font.family: root.contentFontFamily
                        font.pixelSize: Style.font.bodySmall
                        font.bold: modelData.today || dayCell.info.kind === "holiday"
                      }

                      MouseArea {
                        id: dayMouse
                        anchors.fill: parent
                        enabled: dayCell.info.name !== ""
                        hoverEnabled: enabled
                        acceptedButtons: Qt.NoButton
                      }

                      PanelToolTip {
                        visible: dayMouse.containsMouse
                        text: dayCell.info.name
                        fontFamily: root.contentFontFamily
                      }
                    }
                  }
                }
              }
            }

            // Hairline down the week-number gutter, drawn only beside the
            // day rows so it does not cut through the header band. Placed
            // by x, so it follows the rows to the right edge when mirrored.
            Rectangle {
              readonly property real gutterOffset: root.weekColumnWidth + root.cellSpacing + Math.round((root.gutterWidth - width) / 2)
              x: LayoutMirroring.enabled
                ? gridColumn.x + gridColumn.width - gutterOffset - width
                : gridColumn.x + gutterOffset
              y: gridColumn.y + headerRow.height + gridColumn.spacing
              width: Style.spacing.hairline
              height: gridColumn.height - headerRow.height - gridColumn.spacing
              color: root.contentForeground
              opacity: 0.1
            }
          }


        }
      }
    }
  }
}
