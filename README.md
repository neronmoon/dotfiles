# Omarchy (Try Omarchy VM на M1 Max)

Всё, чтобы поднять эту настройку с нуля. На маке папка — `~/stuff/omarchy`, в ВМ она же — `~/omarchy` (`/mnt/mac`); на родной установке — `~/stuff/dotfiles`.

## Восстановление

Для агента (Claude и др.): полная инструкция по установке на свежую систему — в [AGENTS.md](AGENTS.md).

1. На маке: поставить Try Omarchy (github.com/omacom/try-omarchy), в **Sharing** выбрать папку `~/stuff/omarchy`, в **Network → Port Forwarding** добавить SSH (2222 → 22).
2. В ВМ, после первоначальной настройки: `bash ~/omarchy/setup.sh`.
3. На маке:
   - добавить блок из `mac/ssh-config` в `~/.ssh/config` **выше** `Host *` (иначе подставится User из `Host *`);
   - добавить `mac/hammerspoon-vm-hotkeys.lua` в конец `~/.hammerspoon/init.lua` и перезагрузить Hammerspoon.

## Что где

| Что | Файл |
|---|---|
| Конфиги ВМ (`~/.config/*` — ссылки сюда) | `config/` |
| Хоткеи приложений как в Hammerspoon, F13 (Caps) и Cmd+Space → раскладка, Cmd+Tab | `config/hypr/app-toggle.lua` |
| Окна как в Rectangle + клавиши терминала как в Rex | `config/hypr/rectangle.lua` |
| Подключение обоих файлов | последние строки `config/hypr/bindings.lua` |
| Скрипты show/hide приложений, выбора редактора и Cmd+Tab | `config/bin/app-toggle`, `config/bin/editor-toggle`, `config/bin/app-focus`, `config/bin/app-switcher-wait-release` |
| Алиасы, история, авто-venv | `config/bash/mac.sh` |
| Prompt (копия маковского) | `config/starship.toml` (стандартный Omarchy — `starship.toml.omarchy`) |
| Рамки 1 px у всех панелей оболочки (уведомления, меню, лаунчер, попапы, экран блокировки) поверх любой темы | `config/omarchy/shell.toml` (правки с мака подхватываются после `omarchy restart shell`) |
| Плотная оболочка: отступы и промежутки на 15% меньше — в баре, меню, лаунчере, попапах (отдельной настройки только для бара у Omarchy нет). Меньше 0.8 не ставить: этот же коэффициент задаёт ширину попапов, и в панели сети текст налезает друг на друга | `[spacing] scale = 0.85` в `config/omarchy/shell.toml` |
| Календарь по клику на часы: просторнее остальной оболочки (не сжимается вместе с `[spacing] scale`), неделя с понедельника; выходные, номера недель и дни соседних месяцев блеклые; над сеткой часовые пояса (`timeZones` в `shell.json`, по умолчанию Europe/Kaliningrad и Europe/Moscow) с разницей от местного: «+» или `Z` добавляет пояс с поиском по названию, «×» при наведении убирает; из скриптов — `omarchy-shell omarchy.clock addZone|removeZone <IANA>`. Выходные и праздники по производственному календарю РФ (isdayoff.ru, кэш в `~/.cache/neronmoon-clock`, обновляется раз в неделю) красные, праздники и выходные по переносу на красном фоне, сокращённые дни в красной рамке; при наведении — название праздника или «перенос»/«сокращённый день»; `holidayCalendar` в `shell.json` — код страны, `""` выключает | `config/omarchy/plugins/neronmoon.clock/Panel.qml` |
| Яндекс Музыка в баре: прижата к правому краю выреза MacBook на фиксированном месте (`notchHalf` + `gap` от середины), соседние виджеты её не двигают; ЛКМ — плеер, ПКМ — пауза, СКМ — дальше | `config/omarchy/plugins/neronmoon.yandex-music/BarWidget.qml` |
| Кнопки окон слева, как на маке: закрыть (красная), свернуть (жёлтая), развернуть (зелёная), потом плитка Omarchy. Кнопки — круглые цветные точки 12 px, значки (×, −, □) появляются при наведении. Заголовок окна тоньше стандартного: 24 px вместо 30 (высоту держать в паре с `TITLEBAR_HEIGHT` в `config/hypr/rectangle.lua`) | `config/hypr/mac-titlebar.lua` (подключён в `config/hypr/hyprland.lua`) |
| Развёрнутое окно без заголовка, его шапка — верхний бар, как в macOS: окно занимает всё место под баром, а слева в баре появляются его кнопки (закрыть, свернуть в док, вернуть размер). Потянуть пустое место бара — окно выходит из развёрнутого и тянется за курсором, как за заголовок; двойной клик по пустому месту бара — тоже вернуть размер. Зелёная кнопка, двойной клик по заголовку и Cmd+Shift+M разворачивают одинаково. Развёрнутых окон может быть сколько угодно, переключаться между ними можно как обычно: это свой тег `maximized` и размер, а не maximized у Hyprland (тот один на стол и при смене фокуса переходит к другому окну). Из Hyprland-maximized окно переводится в свой сразу. Исключение — браузеры со своей строкой вкладок (Vivaldi, Chrome; их веб-приложения не исключены): у них нет заголовка вообще (ни обычным, ни развёрнутым) и разворачиваются они по-старому, maximized у Hyprland, без кнопок в баре; потянуть бар — тоже вытаскивает их из развёрнутого, держа за строку вкладок | `config/hypr/maximized.lua` (`nm_max`: тег `maximized` → `hyprbars:no_bar`, размер до разворота), `config/omarchy/plugins/neronmoon.window-controls`, `config/omarchy/plugins/neronmoon.bar` (`CenterGestureArea`), Cmd+Shift+M в `config/hypr/rectangle.lua` |
| Бар не перетаскивается: ни сам бар к другому краю экрана, ни виджеты по нему (утащенный за бар виджет раньше удалялся). Двойной клик больше не меняет фон бара. Порядок виджетов — только в `shell.json` или `omarchy bar move` | клон `config/omarchy/plugins/neronmoon.bar` (`canReorder: false`) |
| «Не засыпать» из спотлайта («не засыпать», «awake», «кофе») или `omarchy toggle idle` — не гасить экран, не блокировать, не уходить в сон/гибернацию. Пока включено, в панели (справа от стрелки) горит красное `!!!`, клик по нему выключает; выключено — в панели ничего нет, как у луны «Не беспокоить» | плагин `config/omarchy/plugins/neronmoon.stay-awake`, запрет сна — `config/systemd/user/stay-awake-inhibit.service` |
| Спотлайт: все действия бывшего меню Ctrl+K (клавиши Omarchy) — набираешь «theme menu», «full screen», «lock»…, справа маковские клавиши, Enter выполняет. Сам Ctrl+K отключён (в Ghostty он по-прежнему ^K) | `parseBindings` в `SpotlightModel.js`, `hl.unbind("SUPER + K")` в `config/hypr/bindings.lua`, `_G.terminal_key_action` в `config/hypr/terminal-keys.lua` |
| Порядок приложений в спотлайте | Сначала недавно запущенные из спотлайта, при равенстве по алфавиту; с запросом сперва те, чьё имя начинается с запроса | `~/.local/state/neronmoon-spotlight-recent.json` |
| SSH-ключи, `~/.ssh/config`, known_hosts с мака | Лежат в `private/ssh/` (мимо git), `setup.sh` кладёт их в `~/.ssh`; маковские строки (colima, DevSpace, сама ВМ) убраны, `UseKeychain` пропускается. Ключи добавляются в ssh-agent при первом использовании | `private/ssh/`, `ssh-agent.socket` |
| Шелл с мака: алиасы `work`, `ps`, `cat` (bat), `phpdbg`, `wire`, `dalias`, PATH для opencode/strix/bun/cargo, `ulimit -n 65535` | Рабочие алиасы и ключи API (`gclone`, `balconyk8s`, `audncode`) — в `private/bash.sh` | `config/bash/mac.sh`, `~/.config/omarchy-private/bash.sh` |
| git: алиасы с мака (`publish`, `undo`, `amend`, `hist`…), `push.default=current`; имя, почта и рабочий конфиг для `~/Code/work` | Имя и почта — в `private/gitconfig` | `config/git/config`, `~/.config/omarchy-private/gitconfig` |
| Только на родной установке: `powertop`; `setup.sh` предупреждает, если ядро старше 7.3 (сон на M1 Pro/Max). Экран и от батареи остаётся на 120 Гц: 60 Гц в простое тратили на ~0,9 Вт больше, а переключение при отключении зарядки моргало экраном | `setup.sh` |
| Спотлайт: команда «Toggle System Appearance» (`dark`, `light`, `тема`…) — светлая ↔ тёмная тема, помнит последнюю тему каждого вида (светлая по умолчанию — white) | `config/bin/appearance-toggle`, список команд — `SYSTEM_COMMANDS` в `config/omarchy/plugins/neronmoon.spotlight/SpotlightModel.js` |
| Плавающий режим по умолчанию | создаёт `setup.sh` в `~/.local/state/omarchy/workspace-layouts/` |
| Только плавающие окна: Ctrl+T (плитка), Ctrl+J, Ctrl+L / Ctrl+Option+L (раскладка стола) и кнопка «плитка» в заголовке убраны; Ctrl+O теперь просто «поверх всех»; окно, которое что-то сделало обычным, тут же снова плавающее | `config/hypr/floating.lua`, `SKIP` в `config/hypr/mac-titlebar.lua` |
| Тень окон мягкая и падает вниз, сверху почти не видна | `config/hypr/looknfeel.lua` (`soft_shadow`) |
| Курсор мельче: 20 вместо 24 (действует в новых окнах; полностью — после перелогина) | `config/hypr/looknfeel.lua` (`XCURSOR_SIZE`, `HYPRCURSOR_SIZE`) |
| Telegram в цветах маковского: светлая колонка папок с тёмными значками, серый фон чата, синие исходящие с белым текстом. Применяется в самом Telegram: отправить файл в «Избранное», кликнуть по нему, «Применить» | `config/telegram/mac.tdesktop-theme` (исходник в `config/telegram/mac/`) |
| Шрифт везде на ступень мельче (`omarchy display text size 11` вместо 12): оболочка Omarchy, GTK-приложения (`text-scaling-factor` 0.9091), Ghostty 9 pt, foot/Alacritty/Kitty 8 pt | `config/omarchy/shell.toml`, `setup.sh`, конфиги терминалов |
| Шрифты как на маке: SF Pro в интерфейсе, баре и меню Omarchy (там — SF Pro Text на ступень легче, «SF Pro Shell», `system/fontconfig/make-sf-pro-shell.py`: оболочка везде просит жирный), GTK-приложениях и на сайтах (`system-ui`, `-apple-system`, sans-serif), SF Mono для моноширинного, New York для `ui-serif`. Шрифты, которые программа называет сама (Fira Code в Ghostty, JetBrainsMono Nerd в foot и для иконок бара), не меняются | `system/fontconfig/49-zz-apple.conf` (ссылка из `/etc/fonts/conf.d`), `system/apple-fonts/` (PKGBUILD), `setup.sh` |
| qBittorrent и AWS CLI v2 из репозитория | `setup.sh` |
| Docker без sudo: пользователь в группе `docker` | `setup.sh` |
| `/tmp` на диске, а не в оперативной памяти: на tmpfs временные файлы сборок съедали RAM. Очищается при загрузке, а раз в день удаляется всё, что не открывали и не меняли 2 дня | `setup.sh` (`systemctl mask tmp.mount`), `system/tmpfiles/tmp.conf` → `/etc/tmpfiles.d/tmp.conf` |
| PMP (сопроцессор управления питанием M1 Max) включён: в devicetree ядра он выключен, а без него хуже сон и простой. Патч devicetree накладывает хук Omarchy при сборке m1n1. Откат: удалить `/usr/lib/omarchy-mac-boot/dtb-overlays/t6001-j316c/neronmoon-pmp.dtbo` и запустить `sudo update-m1n1`; если Linux не грузится — из macOS смонтировать системный ESP (`nvme0n1p4`) и вернуть `m1n1/boot.bin.pre-pmp` на место `m1n1/boot.bin` | `system/dtb-overlays/t6001-j316c/neronmoon-pmp.dts`, `setup.sh` |
| Глубокий сон (suspend-to-RAM, как в macOS) вместо s2idle при закрытой крышке. Работает только на ядре с драйвером сна M1 Max (`aurora-silicon/linux` PR 6147 и 6634) и с `apple_sleep.deep=1` в строке ядра; служба при загрузке и перед каждым сном грузит драйвер Secure Enclave (`xart_guard=2`: не трогает записи xART, общие с macOS), включает `untested_commit` и `mem_sleep=deep`. На другом ядре ничего не делает. Откат: `sudo systemctl disable apple-deep-sleep` | `system/deep-sleep/`, `setup.sh` |
| ProMotion: на ядре `aurora-silicon` (PR 3361, прошивка дисплея 13.5) режим 120 Гц всегда адаптивный, как на macOS: кадры показываются с частотой приложения. `misc.vrr = 1` опускает нижнюю границу в простое до 24 Гц (при 0 она 120 Гц). Экономию от этой границы на M1 Max замер не показал (±0,1 Вт) | `config/hypr/monitors.lua` |
| Встроенный экран мака в 10 бит (`bitdepth = 10`, формат XRGB2101010): Omarchy на Apple Silicon переводит цвета в охват панели из EDID (`cm = "edid"`), и в 8 битах Hyprland показывал предупреждение «wide color gamut is enabled but the display is not in 10-bit mode» | `config/hypr/monitors.lua` |
| Батарея в баре без процентов; молния на иконке всегда, пока подключена зарядка, даже на полной батарее и при удержании порога (штатный виджет на полной показывает обычную батарею) | клон `config/omarchy/plugins/neronmoon.power` (`batteryIcon` в `Model.js`), `showPercentage: false` в `config/omarchy/shell.json` |
| На зарядке профиль питания `balanced`, а не `performance` (Omarchy по умолчанию): с ним все ядра всегда на максимальной частоте, и ноутбук греется даже в простое | `setup.sh` (`omarchy powerprofiles set ac balanced`) |
| Каждое окно помнит свою раскладку: ушёл из Telegram на русской, вернулся — снова русская; у каждого терминала своя. Новое окно берёт текущую. Помнится до перелогина | `config/hypr/layout-memory.lua` |
| Часовой пояс — Нячанг, Вьетнам (`Asia/Ho_Chi_Minh`, UTC+7) | `setup.sh` |
| `htop` открывает `btop` | `config/bash/mac.sh` |
| Штатные веб-приложения Omarchy (WhatsApp, Basecamp, HEY, ChatGPT, Discord, X, YouTube, Netflix, Spotify, Google Photos/Maps/Messages/Contacts, Zoom) удалены; ссылки `tg://` открывает `org.telegram.desktop.desktop` через обёртку, копии `userapp-Telegram Desktop-*.desktop`, которые пишет сам Telegram, удаляются | `setup.sh` |
| Рабочие веб-приложения (Time и т. п.): адреса не в репозитории, а в `~/.config/omarchy-private/webapps` строками `Имя\|адрес\|иконка`, `setup.sh` создаёт их через `omarchy-webapp-install` | `setup.sh` |
| Time переключает тему вслед за системой: в тёмной — `stimedark` (фирменная тёмная тема Time), в светлой — светлая тема, что стояла до этого (запоминается в браузере; если нет — `stime`). Расширение Vivaldi меняет тему в настройках аккаунта Mattermost, открытая вкладка перекрашивается сама. Расширение загружается только в профиль Time, в основном Vivaldi его нет | `config/browser-extensions/mattermost-follow-theme`, подключение — `--load-extension` в `config/bin/vivaldi` |
| Time (и любое веб-приложение `--app=`) работает в отдельном профиле Vivaldi `~/.config/vivaldi-webapps/<адрес>`: его окно не попадает в сессию и стек закрытых вкладок основного браузера, поэтому Cmd+Shift+T не возвращает окно Time и не открывает вкладки внутри него. Класс окна прежний (`vivaldi-<адрес>__-Default`). Ссылки из Time открываются в основном Vivaldi: расширение `open-links-in-browser` передаёт их через native messaging в `vivaldi-open-in-browser`. В новом профиле нужно один раз войти в Time | `config/bin/vivaldi`, `config/bin/vivaldi-open-in-browser`, `config/browser-extensions/open-links-in-browser` |
| Option+T — Time (как Option+E для Telegram): `webapp-toggle Time` берёт адрес из `~/.config/omarchy-private/webapps` | `config/hypr/app-toggle.lua`, `config/bin/webapp-toggle` |
| Фокус как на маке: окно становится активным по клику, а не когда под ним курсор; прокрутка и наведение работают в окне под курсором без смены фокуса (`follow_mouse = 2`) | `config/hypr/input.lua` |
| Прокрутка трекпадом — 0,25 от macOS 1:1 везде, в Vivaldi, других браузерах на Chromium и в Telegram тоже (их отдельное правило от macos-trackpad было вдвое быстрее) | `config/hypr/input.lua` |
| Трекпад как на маке: перетаскивание тремя пальцами (`drag_3fg`: тремя пальцами за заголовок двигаешь окно, выделяешь текст), естественная прокрутка. Жест остался один: четыре пальца вверх — все открытые окна живыми миниатюрами, как Mission Control (плагин `neronmoon.expose`; клик по окну — перейти к нему, Esc или клик мимо — закрыть). Остальные жесты Omarchy выключены | `config/hypr/input.lua` |
| Средний клик не вставляет выделенный текст (`misc.middle_click_paste = false`), как на маке: тап тремя пальцами — это средний клик, и при перетаскивании тремя пальцами выделение вставлялось само | `config/hypr/input.lua` |
| Курсор не прыгает в окно, когда оно получает фокус (клик в доке, Cmd+Tab, обзор окон): `cursor.no_warps = true` | `config/hypr/input.lua` |
| Если второй палец слегка задел трекпад, курсор не останавливается: касание считается только с размера 230 (у libinput 150), задевание — около 200. Отпускается палец только ниже 100: тонкие пальцы при перетаскивании тремя пальцами сжимаются до 150–200 и раньше выпадали, а курсор вставал. Ладонью считается пятно от 1050 (у libinput 1600): основание ладони в правом нижнем углу даёт 1120–1490 и раньше считалось пальцем. Действует после перелогина | `system/local-overrides.quirks` → `/etc/libinput/`, `setup.sh` |
| Курсор и прокрутка трекпада по кривым ускорения самого macOS (github.com/iam4x/omarchy-macbookpro-m1-trackpad): медленное движение не тормозится, как у libinput. Скорость — `tracking_speed` / `scroll_speed` в `~/.config/hypr/macos-trackpad-settings.lua` (на маковской шкале, 1 — по умолчанию); курсор у нас на ступень медленнее (`tracking_speed = 0.6875`, ставит `setup.sh`), прокрутка ещё втрое медленнее (`scroll_factor = 0.35`), а в Ghostty прокрутка трекпадом — ещё вдвое (`mouse-scroll-multiplier = precision:0.5`) | модуль ставит `setup.sh` (в git его нет: у проекта нет лицензии), подключение и `scroll_factor` — `config/hypr/input.lua` |
| Перетаскивание тремя пальцами срабатывает сразу: штатный libinput 80 мс гадает, свайп это или перетаскивание, а быстрый старт превращает в свайп (и ничего не происходит). Плюс первое движение после паузы не прыгает. libinput собран с патчами и закреплён в `IgnorePkg`: после обновления libinput в репозитории поднять версию в PKGBUILD и запустить `libinput-patched`. Действует после перелогина. Тремя пальцами тащит, даже если двигается только один палец (два других стоят), и курсор идёт за ним с полной скоростью. Два пальца двигаются, а третий стоит — это лежащий большой палец, и тогда это прокрутка, а не перетаскивание. Перетаскивание идёт и подхватывается снова (0,7 с после отпускания) только тремя пальцами: штатный libinput продолжал его двумя, и прокрутка сразу после перетаскивания или поднятый посреди него палец давали перетаскивание двумя пальцами | `system/libinput/PKGBUILD`, `config/bin/libinput-patched` |
| Размытия (blur) нет совсем, даже у «стеклянного» дока: курсор на этом железе рисуется в каждом кадре (у дисплея Apple нет аппаратного курсора), и с размытием кадр 3456×2234 отрисовывался ~8 мс — дольше, чем есть при 120 Гц, курсор лагал. Без него ~4.6 мс | `no_blur` в `config/hypr/looknfeel.lua` |
| Окна непрозрачные (Omarchy делает их чуть прозрачными, 0,985): прозрачное окно при каждой перерисовке тянет перерисовку того, что под ним | `setup.sh` |
| Обои в теме rose-pine — просто белые (`config/omarchy/backgrounds/rose-pine/white.png`), без видео темы | `setup.sh` |
| Аппаратный курсор на экране мака: курсор двигается без перерисовки кадра. У дисплея Apple (DCP) нет плоскости курсора, поэтому aquamarine берёт под курсор оверлейную плоскость 128×128, а Hyprland рисует курсор с отступом 32 px внутри неё (DCP отказывает, если на экране остаётся меньше 32×32 плоскости). Собираются пакеты Omarchy с двумя нашими патчами; включает их файл окружения, без него они ведут себя как штатные. Выключить — удалить `config/uwsm/env.d/30-cursor-plane` и перелогиниться. Обновление aquamarine/Hyprland от Omarchy просто выключит аппаратный курсор: тогда поднять версии в `cursor-plane-build` и запустить его. Движение одного курсора уходит на экран отдельной фиксацией курсорной плоскости, без отрисовки кадра (`AQ_DRM_CURSOR_COMMIT=1`): курсор не ждёт видеокарту. Выключить только это — убрать строку `AQ_DRM_CURSOR_COMMIT` из того же файла | `system/cursor-plane/*.patch`, `config/bin/cursor-plane-build`, `config/uwsm/env.d/30-cursor-plane` |
| Hyprland работает с приоритетом реального времени (SCHED_RR 10): сам Hyprland 0.57 его больше не просит, и обычным процессом опаздывал к развёртке экрана. По замеру от пальца до экрана курсор сдвигался ~75 раз в секунду на 120 Гц, с приоритетом ~90. Выдаёт rtkit при входе в сессию; лимит непрерывной работы — 5 с вместо 200 мс у rtkit по умолчанию (из-за короткого лимита ядро убивало Hyprland, поэтому Omarchy realtime и выключила). Проверить: `chrt -p $(pgrep -x Hyprland)` → `SCHED_RR` | `config/bin/hyprland-rt`, `config/hypr/autostart.lua`, `system/hyprland-rt/rtkit-daemon.conf`, `setup.sh` |
| Кадры уходят на экран из потока фиксаций aquamarine, а позицию аппаратного курсора он берёт прямо перед отправкой, а не в начале отрисовки (`render.async_commit`) | `config/hypr/looknfeel.lua` |
| Видео на обоях (owe) встаёт на паузу, пока на рабочем столе есть окна; на пустом столе играет. Игравшее за окнами видео заставляло Hyprland рисовать кадр и заново размывать весь экран на каждом кадре обоев | `config/owe/config.toml` |
| `sudo cursor-latency 30` — замер от пальца до экрана: пока идёт, водить пальцем короткими движениями с паузами; печатает задержку от касания до первого сдвига курсора, сколько раз в секунду курсор сдвигается на экране и самую длинную паузу. Сравнивать прогоны между собой (замер сам слегка тормозит драйвер дисплея) | `config/bin/cursor-latency` |
| Прокрутка трекпада в ВМ на четверть медленнее (мак её уже разогнал): `scroll_factor` у устройств `qemu-virtio-pinch-touchpad` и `qemu-virtio-tablet`; на родной установке этих устройств нет и строки ничего не делают | `config/hypr/input.lua` |
| Cmd+T в Time ничего не делает (в веб-приложении Chrome он открывал бы новую вкладку в отдельном окне Chrome); в остальных окнах Cmd+T как обычно | `config/hypr/app-toggle.lua` (класс окна Time берётся из `~/.config/omarchy-private/webapps`) |
| Док выезжает, если довести курсор до нижнего края в любом месте, а не только под иконками (полоса 12 px вдоль всего края). Копия стандартного дока Omarchy: обновления дока в неё сами не приходят | плагин `config/omarchy/plugins/neronmoon.dock` (`edgeStrip` в `DockWindow.qml`), `omarchy.dock` выключен в `config/omarchy/shell.json` |
| Иконки в доке обрезаны маской со скруглёнными углами, как у Time | `AppIcon` в `config/omarchy/plugins/neronmoon.dock/DockWindow.qml` |
| Док увеличивает иконки под курсором, как на маке: та, что под курсором, растёт до 1.4×, соседние меньше и раздвигаются. Над ней — подпись с названием приложения | `magnifyScale`/`magnifyShift` и `tip` в `config/omarchy/plugins/neronmoon.dock/DockWindow.qml` |
| В доке нет кнопки «все приложения» (сетки): только сами приложения. Настройки дока — командой `omarchy dock` | `AppsSlot { visible: false }` в `config/omarchy/plugins/neronmoon.dock/DockWindow.qml` |
| Приложения открываются там, где их закрыли, и сразу нужного размера: место и размер окна запоминаются по приложению (при закрытии и раз в 3 с) и задаются правилом окна до первого кадра. Только первое окно приложения, второе и диалоги открываются как обычно. Запоминаются и окна, спрятанные через Option+буква или свёрнутые в док. Приложение, которое ещё ни разу не закрывали, открывается своего размера (не на весь экран), место выбирает Omarchy | `config/hypr/window-memory.lua` (подключён в `config/hypr/hyprland.lua`), состояние в `~/.local/state/hypr-window-geometry` |
| WoW Forever (`wow-arm64.exe`) открывается на весь экран, поверх верхней панели, и считается игрой (не гаснет экран, тачпад работает во время нажатий клавиш) | `config/hypr/games.lua` (подключён в `config/hypr/hyprland.lua`) |
| Анимации Hyprland включены, в 4 раза быстрее стандартных Omarchy (те же кривые, все `speed` делятся на 4) | `config/hypr/looknfeel.lua` |
| «Не беспокоить» из спотлайта («dnd», «не беспокоить»); пока включено, на баре перед часами луна, клик по ней выключает. Колокольчик убран из индикаторов Omarchy | `config/omarchy/plugins/neronmoon.dnd`, `SYSTEM_COMMANDS` в `SpotlightModel.js` |
| Выход из сеанса, перезагрузка и выключение из спотлайта («logout», «выйти», «reboot», «перезагрузка», «shutdown», «выключить»): закрывает приложения и выходит из сеанса, перезагружает или выключает машину через `omarchy-system` | `SYSTEM_COMMANDS` в `config/omarchy/plugins/neronmoon.spotlight/SpotlightModel.js` |
| Alt (Option) сам по себе не открывает меню Vivaldi (`vivaldi.keyboard.shortcuts.alt_opens_menu = false`; на Linux по умолчанию открывает) | `setup.sh` |
| Vivaldi не показывает всплывающее «Sign in to … with google.com»: FedCM выключен флагом `--disable-features=FedCm` (действует после перезапуска Vivaldi) | `config/bin/vivaldi` |
| Личные распакованные расширения Vivaldi (например, рабочий заголовок ко всем запросам на домены компании) загружаются и в основной браузер, и в веб-приложения. Их содержимое не в репозитории: `private/browser-extensions/<имя>/` → `setup.sh` копирует в `~/.config/omarchy-private/browser-extensions/`. Подхватываются при запуске Vivaldi | `config/bin/vivaldi`, `setup.sh` |
| Cursor: официальный AppImage под эту архитектуру, распакованный в `~/.local/share/cursor`, команда `cursor`, Option+X. Повторный запуск `cursor-install` обновляет | `config/bin/cursor-install` |
| Настройки, клавиши, сниппеты и расширения Cursor с мака. Клавиши переведены: маковский Cmd здесь Ctrl, маковский Ctrl — Super (`meta`). Прокси, его пароль и рабочие хосты сюда не попали. 12 расширений из `extensions.txt` нет в магазине Cursor для Linux (macros, тема CodeSchool2 и др.): они упакованы с мака в `private/cursor-vsix/` — эта папка только локальная, в git не уходит, и `cursor-settings` ставит их оттуда | `config/cursor/`, `config/bin/cursor-settings` |
| RSCode (VS Code, переписанный на Rust): наш форк neronmoon/rscode (ветка `neronmoon`): архив релиза, а бинарник собран из `~/code/rscode` (`system/rscode-neronmoon`, сборке нужен Zig 0.17 в `~/.local/opt`; `neronmoon/build.sh` и `neronmoon/shot.sh` в форке — быстрая сборка и скриншот на невидимом мониторе). В форке: `window.zoomLevel` масштабирует весь интерфейс, как в VS Code (у нас −0.92 ≈ шрифт 11 в интерфейсе; применяется к новым окнам), статус-бар в `compact` 22 px без зазора, команда `rscode`, и `code` как у VS Code: открывает файлы или папку и сразу отдаёт терминал (`config/bin/code`). Свои настройки и клавиши в `config/rscode/`: те же, что у Cursor, но без того, чего в RSCode нет (`cursor.*`, Composer, Cursor Tab, `cursorMove` → `runCommands`), Cmd+E → Enter переключает два последних файла (`quickOpenPreviousEditor`, как в VS Code; команду добавили в форке); без строки поиска в заголовке (`commandCenter` выключен; заголовок `custom` + `customTitleBarVisibility: never` — остаётся тонкая строка меню; `native` убирает её совсем, но тогда статус-бар становится вдвое выше), плотность `compact`, шрифт 13 в редакторе, терминале и чате (с масштабом это ≈11). Сниппеты — общие с Cursor. Магазина расширений и CLI у RSCode нет, поэтому расширения из `extensions.txt` копируются из установленного Cursor (кроме `anysphere.*` и тяжёлых из `config/rscode/extensions-skip.txt`: Angular Language Service ~2.9 GB и Vue/Volar с его tsserver ~1.3 GB на frocket, IntelliCode); TypeScript и JavaScript — на TypeScript 7 (`tsgo`, нативный сервер на Go, `js/ts.experimental.useTsgo`), его расширение скачивается из VS Code Marketplace (`config/rscode/extensions-vsix.txt`); заметки Scratchpads общие с Cursor. `rscode-check` запускает отдельный временный RSCode и проверяет, что все команды из клавиш есть, темы на месте, и какие расширения не стартуют (сейчас `golang.go`, `laravel-intellisense`) | `system/rscode-neronmoon/PKGBUILD`, `config/rscode/`, `config/bin/rscode-settings`, `config/bin/code`, `config/bin/rscode-check` |
| Beekeeper Studio: последний Linux ARM64 AppImage, распакованный в `~/.local/share/beekeeper-studio`, команда `beekeeper-studio`. Повторный запуск `beekeeper-studio-install` обновляет. Форк приватный: токен берётся из `GH_TOKEN`/`GITHUB_TOKEN` или из входа `gh auth login`; `BEEKEEPER_STUDIO_REPO` меняет `neronmoon/beekeeper-studio` | `setup.sh`, `config/bin/beekeeper-studio-install` |
| k8sman (IDE для Kubernetes, Flutter + Go, ~250 МБ): своя сборка под Linux ARM64 из GitHub Actions (github.com/neronmoon/k8sman-arm64: upstream сабмодулем, раз в день подтягивает новый релиз), распакована в `~/.local/opt/k8sman`, команда `k8sman` и ярлык в меню. Повторный запуск `k8sman-install` обновляет; кластеры берёт из `~/.kube/config` | `config/bin/k8sman-install`, `setup.sh` |
| Кластеры Skyeng в kubectl и k8sman: `sel3-common-k8s` (прод) и `sel3-infra-k8s` (инфра). Вход по LDAP на https://sel3-common-k8s-auth.skyeng.link и https://sel3-infra-k8s-auth.skyeng.link (нужен VPN), выполнить показанные там команды `kubectl config …`, затем `kube-oidc convert`: устаревший `auth-provider: oidc` (k8sman его не понимает) становится exec-плагином `kube-oidc token`, который сам продлевает токен через Dex. Секреты (client secret, refresh token) — в `~/.local/state/kube-oidc/`, в `~/.kube/config` их нет. `kube-oidc status` — до когда действует токен; если продление отказало — заново вход на странице и `convert` | `config/bin/kube-oidc`, `kubectl` — `setup.sh` |
| Один рабочий стол: виджета столов на баре нет, клавиши Super+1…0 (+Shift, +Shift+Alt), Super+Ctrl+Tab, Super+Shift+Alt+стрелки (стол на другой монитор), Super+колесо и свайпы тремя/четырьмя пальцами влево-вправо отключены; окно или экран, попавшие на другой стол, возвращаются на первый | `config/hypr/workspaces.lua`, `left` бара в `config/omarchy/shell.json` |
| Общие инструкции для всех агентов (Claude Code, Codex и др.): на сложных задачах сначала ускорять итерацию и писать свои тулзы под повторяющееся. Omarchy ссылается на `~/.agents/AGENTS.md` из `~/.claude/CLAUDE.md` и других агентов, а тот — ссылка сюда | `config/agents/AGENTS.md`, ссылка — `setup.sh` |
| Память для Claude Code — OpenViking: сервер `openviking.service` (127.0.0.1:1933) и локальные эмбеддинги `llama-embed.service` (llama.cpp + Qwen3-Embedding-0.6B, ~2 ГБ памяти, засыпает после 15 мин простоя). Разбор сессий — бесплатные модели OpenRouter цепочкой: `z-ai/glm-5.3:free` → `nvidia/nemotron-3-ultra-550b-a55b:free` → `openrouter/free` (`vlm.extra_request_body.models`, больше трёх OpenRouter не принимает). Конфиг в репозитории без ключа; `~/.openviking/ov.conf` собирает `openviking-config` из него и ключа OpenRouter в `~/.config/omarchy-private/openrouter-key` (из `private/openrouter-key`). После правки `config/openviking/ov.conf` — `openviking-config && systemctl --user restart openviking` | `config/openviking/ov.conf`, `config/bin/openviking-config`, `config/systemd/user/{openviking,llama-embed}.service`, установка — `setup.sh` |

## Клавиши

В `config/hypr/input.lua` Cmd и Ctrl поменяны местами: физический Cmd работает как Ctrl во всех программах, а хоткеи Hyprland (SUPER) висят на физическом Ctrl. В таблице — физические клавиши мака.

| Клавиша | Действие |
|---|---|
| Option+S / X / E / A / D | редактор (по умолчанию RSCode) / Cursor / Telegram / Vivaldi / терминал: запустить, вывести наверх, спрятать |
| Cmd+Tab | переключатель приложений как на маке: держишь Cmd, Tab листает (Shift+Tab назад, Esc отмена), отпустил — переключился; быстрый Cmd+Tab — на предыдущее приложение. Плагин `config/omarchy/plugins/neronmoon.app-switcher` |
| Ctrl+Tab | следующая вкладка в программе (как Ctrl+Tab на маке) |
| Ctrl+Option+Shift+M | следующий редактор (RSCode → Cursor → IntelliJ) |
| Cmd+Shift+, / . / M | левая / правая половина / развернуть (повторное Cmd+Shift+M возвращает размер). Повторное нажатие на половине меняет ширину: ½ → ⅔ → ¾ → ¼ → ⅓ → ½, как «cycle sizes on half actions» в Rectangle |
| Cmd+Shift+] / [ | следующий / предыдущий экран |
| Option+Backspace / Delete / ←→ (+Shift) | удалить слово / слово вперёд / по словам (с выделением), как на маке |
| Cmd+Q | закрыть приложение целиком (все окна) |
| Cmd+Shift+3 / Cmd+Shift+4 | скриншот экрана / области, как на маке (окно — через Cmd+Shift+5): файл в `/tmp/screenshots`, справа внизу выезжает миниатюра (плагин `neronmoon.screenshot`, скрипт `config/bin/mac-screenshot`). Перетащи её в приложение — вставится файл (через портал документов, так что Telegram и Vivaldi из Flatpak его видят). Смахнёшь вправо (мышью или двумя пальцами) — снимок удаляется. Не трогаешь — через 5 с уезжает, файл остаётся. Перетаскивание в окно, которое не принимает файл (Ghostty), или клик — вставить снимок в активное окно (в Ghostty вставляется путь к файлу, и Claude Code прикрепляет его картинкой; скрипт `config/bin/screenshot-paste`), правый клик — открыть в редакторе omasnap |
| Клик по уведомлению | переход в приложение, которое его прислало: если приложение само не подняло окно за 0.7 с (Telegram, браузеры), фокус переходит на его последнее окно. Патч там же, где смахивание |
| Смахнуть уведомление вправо (мышью или двумя пальцами) | закрыть его, как на маке. Это клон штатного `omarchy.notifications` с патчем `config/omarchy/notifications-swipe.patch`, собирает его `config/bin/notifications-swipe` (сам клон в git не лежит). После обновления Omarchy запусти `notifications-swipe`, чтобы накатить патч на новую версию |
| Название активного приложения | слева на панели, жирным, как в строке меню мака (плагин `neronmoon.active-app`). Правая часть с часами прижата к краю и не сдвигается |
| Нагрузка процессора, память и сеть | слева на панели после названия приложения: загрузка CPU в процентах, память «занято/всего» в ГБ (планка RAM; занято — без дискового кэша, MemTotal − MemAvailable) и сеть — отдача ↑ над приёмом ↓, раз в 2 секунды (плагин `neronmoon.sysload`, VPN-туннели не считаются дважды). Клик открывает мини-монитор: графики CPU, памяти и сети за 2 минуты, пять приложений, которые больше всех грузят процессор (`config/bin/sysload-top`, работает только пока окошко открыто), и ссылка на btop |
| Ctrl+Cmd+Shift+3 / 4 | то же, только в буфер обмена |
| Cmd+Shift+5 | меню скриншотов и записи экрана |
| Cmd+←/→, Cmd+Backspace | начало/конец строки, стереть до начала строки (в терминале и в программах) |
| Cmd+K | в терминале очистить экран, в программах обычный Cmd+K |
| Caps Lock | раскладка us/ru (в ВМ мак шлёт F13 через hidutil, на родной установке — сам Caps Lock, Shift+Caps — Caps Lock) |
| Cmd+Space | смена раскладки |
| Ctrl+Space | поиск приложений, как Spotlight |

Заменённые стандартные клавиши Omarchy: Super+Shift+, (скрыть уведомления), Super+Shift+M (Music), Super+K (справка по клавишам), Super+←/→ (фокус), Super+Backspace (прозрачность), Super+Shift+O (Obsidian), Super+Tab (следующий рабочий стол), Super+1…0 и свайпы тремя/четырьмя пальцами (рабочие столы), Super+T / J / L / Alt+L (плитка и раскладки), Super+O (теперь только «поверх всех»), Ctrl+Space (прямой ввод для fcitx), Super+Space (меню Omarchy).

## Терминал (Ghostty вместо Rex)

У Rex нет приложения под Linux, поэтому терминал — Ghostty с клавишами из `~/.config/rex/init.lua` мака (`config/ghostty/config`, блок «macOS / Rex keys»).

| Клавиша | Действие |
|---|---|
| Cmd+T / Cmd+W / Cmd+N | новая вкладка / закрыть / новое окно |
| Cmd+1…8, Cmd+9 | вкладка по номеру, последняя вкладка |
| Cmd+Shift+← / → | подвинуть вкладку |
| Cmd+D / Cmd+Shift+D | сплит вправо / вниз |
| Cmd+] / Cmd+[ | следующий / предыдущий сплит по кругу |
| Ctrl+A D / Ctrl+A H | сплит вправо / вниз (префикс как в Rex и tmux), Ctrl+A Ctrl+A — сам Ctrl+A, Ctrl+A R — перечитать конфиг |
| Cmd+C / Cmd+V | копировать / вставить |
| Ctrl+буква | управляющий символ в шелл, как на маке: Ctrl+C, Ctrl+R, Ctrl+W, Ctrl+D… |
| Cmd+= / Cmd+- / Cmd+0 | размер шрифта |

Выглядит как Rex: тема Merino Dark из Rex (`config/ghostty/themes/`, вытащена из `themes.json` в Rex.app вместе с 256-цветной палитрой), шрифт Fira Code Retina (файлы шрифта в `system/fonts/`, их ставит `setup.sh`), отступы как в Rex, вкладки-«пилюли» на серой полосе, неактивные сплиты слегка сероватые, активным становится сплит под мышкой (`config/ghostty/tabs.css`). Тема Omarchy на Ghostty больше не влияет; вернуть — строка `config-file` в начале `config/ghostty/config`.

Терминал не шлёт уведомлений: агенты (Claude Code и др.) не всплывают с «ждёт ввода», а копирование проходит без тоста «Copied to clipboard» (`desktop-notifications = false`, `app-notifications = no-clipboard-copy` в `config/ghostty/config`).

Как это устроено: физический Ctrl в ВМ — это Super, а на Super+буква висят хоткеи Omarchy. `config/hypr/bind-registry.lua` запоминает все бинды, а `config/hypr/terminal-keys.lua` оборачивает Super+буква: в Ghostty нажатие уходит в терминал (Ghostty превращает его в Ctrl-символ), в остальных программах работает хоткей Omarchy.

## Известное

- Cmd+Tab ловит отпускание Cmd, читая клавиатуру напрямую (`/dev/input`): Hyprland не видит отпускание модификатора после Tab. Для этого `setup.sh` ставит udev-правило `system/71-keyboard-uaccess.rules` (доступ к клавиатурам для вошедшего пользователя).
- Flatpak-приложений нет и не ставить: Mesa во Flatpak не знает драйвер видеокарты (`aurora`), и они рисуют процессором. `config/uwsm/env.d/20-flatpak` остался на случай, если что-то придётся поставить.

- У Vivaldi нет лишнего заголовка Omarchy: в `config/hypr/rectangle.lua` он помечен как Chromium-браузер (Omarchy знает только Chrome/Chromium/Brave/Edge).
- Vivaldi — официальная сборка под ARM64 (`.deb` с repo.vivaldi.com, распакован в `~/.local/share/vivaldi`, обновление — повторный `vivaldi-install`), браузер по умолчанию; профиль в `~/.config/vivaldi`. Не Flathub: Mesa во Flatpak не умеет видеокарту Asahi (у Omarchy свой `mesa-aurora`), и Vivaldi рисовал всё процессором — отсюда тормоза прокрутки. Запускается через обёртку `config/bin/vivaldi` и ярлык `config/applications/vivaldi-stable.desktop` (именно такое имя: веб-приложения Omarchy открывает только в браузере, чей ярлык узнаёт по имени, иначе в Chrome; `com.vivaldi.Vivaldi.desktop` прячет ярлык старого Flatpak): лаунчер Omarchy берёт только первое слово из `Exec=`. Ссылки идут через `omarchy-browser.desktop` Omarchy, а он открывает браузер из `~/.config/mimeapps.list`, то есть Vivaldi. Веб-приложения (Time и др.) тоже открываются в Vivaldi, их окна — `vivaldi-<адрес>__-Default`; `setup.sh` правит под это `StartupWMClass` в их ярлыках.
- Superwhisper (голосовой ввод на Option+Space) удалён; при удалении pacman сносит `pipewire-pulse`, без которого нет звука, — `setup.sh` ставит его обратно.
- Telegram — пакет `telegram-desktop` из Arch ARM. Он собран под `libjxl` 0.12, а в системе новее, поэтому запускается через обёртку `config/bin/telegram-gpu` с `libjxl` 0.12, которую собирает `config/bin/telegram-libjxl-compat` в `~/.local/opt/telegram-compat`. Ярлык `config/applications/org.telegram.desktop.desktop` и D-Bus-сервис (его пишет `setup.sh`) ведут на обёртку. Когда пакет пересоберут, обёртку, ярлык, сервис и `telegram-compat` убрать. Из Flathub он рисовал процессором и тормозил.
- `button-layout` в gsettings не трогать: Omarchy держит его пустым (`':'`), иначе Telegram и другие Qt/GTK-приложения рисуют поверх заголовка Omarchy второй ряд своих кнопок.
- Обновлять систему только через `omarchy update`, прямой `pacman -Syu` Omarchy блокирует.

## Spotlight (Ctrl+Space)

Свой плагин `config/omarchy/plugins/neronmoon.spotlight` вместо поиска Omarchy, в духе Raycast:

- **приложения**: поиск Omarchy по ярлыкам, Enter запускает;
- **калькулятор**: `2+2*3`, `12,5/4`, Enter копирует результат;
- **валюты**: `100 usd`, `100$ в руб`, `5 000 rub to vnd`, `€20`. Без второй валюты показывает RUB/USD/EUR/VND. Курсы с open.er-api.com, обновляются раз в час при открытии. Enter копирует сумму;
- при открытии раскладка переключается на английскую, при закрытии возвращается прежняя;
- окно можно таскать мышкой за любое пустое место; положение хранится в `~/.local/state/neronmoon-spotlight.json`.

### Vault (Option+P, или «vault» в поиске)

Хранилище Bitwarden через `bwlite` (`config/bin/bwlite`): свой маленький клиент Bitwarden на Python. Он сам ходит на серверы Bitwarden (вход с 2FA, синхронизация, расшифровка, правка записей, TOTP, генерация паролей) и отдаёт Spotlight локальный API на `127.0.0.1:8087`. Запускается сокетом systemd при первом запросе (`bwlite.socket`) и сам выходит через 2 минуты простоя, если хранилище заблокировано. Память около 22 МБ, пока работает; в остальное время 0.

| Клавиша | Действие |
|---|---|
| Enter | скопировать пароль |
| Cmd+Enter | скопировать логин |
| Cmd+T | скопировать одноразовый код |
| Cmd+O | открыть адрес записи |
| Cmd+I | подробности |
| Cmd+E | изменить (форма) |
| Cmd+N | новая запись (форма) |
| Cmd+R | синхронизировать |
| Cmd+L | заблокировать |
| Cmd+Shift+X | удалить в корзину (с подтверждением) |

Последний поиск в хранилище запоминается: Option+P открывает его снова, текст выделен. Так «ldap», Cmd+Enter (логин), вставил, снова Option+P и Enter (пароль). Начнёшь печатать — запрос заменится.

Форма меняет всё: тип (логин или заметка, при создании), название, логин, пароль (Cmd+G генерирует через `/generate`), ключ TOTP, адреса (по одному в строке), папку (новая создаётся сама), заметки, свои поля строками «имя: значение» (скрытые поля остаются скрытыми), избранное. То, чего форма не показывает (организация, история паролей, passkeys), при сохранении не трогается. Tab переходит между полями, Cmd+Enter или Cmd+S сохраняет, Esc возвращает к списку.

Ключи хранятся только в памяти `bwlite`; на диске в `~/.local/state/bwlite/state.json` (права 600) лежит зашифрованное хранилище, токены и параметры KDF. API принимает только запросы с токеном из `~/.local/state/bwlite/auth`, с Host 127.0.0.1 и без Origin, так что веб-страницы и другие пользователи до него не достучатся. Пароли и коды копируются конвейером `curl | jq | wl-copy` и через QML не проходят. Блокировка: Cmd+L или через 8 часов простоя (`lock_timeout` в vault.json, в секундах).

Аккаунт: `~/.config/neronmoon-spotlight/vault.json` с `{"email": "..."}` (для своего сервера ещё `base_url`). Первый вход на машине идёт из Spotlight: мастер-пароль, потом код 2FA (приложение или письмо). Bitwarden запоминает устройство, дальше только разблокировка мастер-паролем.

## VPN

Значок на баре справа, после стрелки трея: «VPN» в рамке, как на маке. Бледный, когда отключён; когда подключён, в рамке «VPN: <профиль>»; мигает, пока идёт подключение. Клик по значку открывает список профилей. Клик по отключённому профилю показывает поле для кода, Enter подключает. Клик по подключённому профилю отключает его. Из спотлайта: «vpn» или «впн» (можно с именем профиля), Enter, код, Enter.

- Подключение идёт через NetworkManager и `networkmanager-openvpn`. Туннель раздельный, как на маке: через VPN идут только маршруты и DNS-домены, которые присылает сервер.
- DNS — Cloudflare: прописан в каждом профиле Wi-Fi/Ethernet и в `resolved.conf` (`system/resolved.conf`), новая сеть получает его при первом подключении (`system/nm-dispatcher/90-dns-per-connection`). Через VPN идут его домены, остальное — на Cloudflare. **Кнопки DNS в панели сети не нажимать**: Omarchy вместе с ними включает глобальный DNS NetworkManager, он перекрывает DNS VPN, и домены Skyeng перестают резолвиться. Если нажал — `bash setup.sh` вернёт как было. Сеть, где нужен DNS роутера: `nmcli c modify <сеть> ipv4.ignore-auto-dns no ipv4.dns "" ipv6.ignore-auto-dns no ipv6.dns ""`.
- Пароля у профилей Skyeng нет: в поле вводится код из аутентификатора, он и уходит серверу как пароль. Код нигде не сохраняется: `vpn` передаёт его в `nmcli` через файловый дескриптор.
- Если туннель оборвался (например, при смене сети), сам он не переподключится: нужен новый код. Придёт уведомление, а в попапе уже будет открыто поле для кода.
- Профили лежат в `~/.config/vpn/` и в git не попадают (там ключи):
  - `<Имя>.ovpn`: блоки `<connection>` из OpenVPN Connect заменены строками `remote host 1194 udp` и `remote host 1194 tcp-client`;
  - `profiles.json`: `{"Skyeng": {"username": "..."}}`.
- `vpn import` (его вызывает `setup.sh`) заводит в NetworkManager новые профили: без автоподключения, с паролем, который спрашивается каждый раз.
- Файлы: `config/bin/vpn`, `config/omarchy/plugins/neronmoon.vpn`, строки VPN в спотлайте (`matchVpn` в `SpotlightModel.js`, режим `vpncode` в `Spotlight.qml`).
