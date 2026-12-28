# Dynamic Island

A compact panel for Serpantinum 2.8.0 and later. Control the current track, drop files for later, open a shared note or switch to a chat without leaving the desktop. The interface follows Serpantinum by default and falls back to English. Choose English, Russian, Ukrainian or German under **Settings → Style → Language** to override the shell language.

![Dynamic Island showing playback controls on the Serpantinum desktop](preview.png)

## Install

The plugin ID is `mrquster.dynamic-island`. To install directly from this repository, review the code and run

```sh
serpantinum plugin install MrQuster/serpantinum-dynamic-island
```

Enable **Dynamic Island** in Serpantinum's plugin settings. Use one installation at a time. For development, run `serpantinum plugin link .` in a local checkout instead of installing a second copy.

The compact island uses the shell theme and stays behind fullscreen applications. Click the clock or media capsule to expand it. Shortcuts open on the focused display. Chat and Notes focus the input immediately. Click outside the panel on either display or press Escape to release the keyboard. After opening a panel by shortcut, the collapse timer waits for the first pointer visit. Move the pointer away for two seconds to collapse it. Returning cancels the timer. An open settings dropdown, model picker or player list pauses auto-collapse. Closing the list starts a fresh countdown if the pointer is outside. The Style settings control placement, size, animation speed and the collapse delay. Use the pencil for notes, the calendar for events and the gear for settings.

## Permissions and data

| Permission | What uses it |
| --- | --- |
| `media` | MPRIS players, local artwork, metadata, playback controls and seeking. |
| `audio` | Optional volume and mute indicators (off by default), the visualizer and fallback playback metadata from PipeWire. |
| `notifications` | Optional notification display and actions. Notifications and text previews are off by default. |
| `exec` | Bundled Python helpers for client discovery, model lists, chat, activity, optional download indicators, creating a private notes file and KDE Connect. |
| `network` | Requests through configured online AI clients, the Antigravity model catalog and KDE Connect transfers. Local Ollama uses the loopback endpoint at `127.0.0.1:11434`. |

- **Notes** opens Serpantinum's Quick Actions notebook. Edits, pins and confirmed deletions apply to both views. The plugin accesses the native `quickactions/notes.json` file and the shell's loaded Notes panel. There is no dedicated Notes API in 2.8.0. Keep backups of important notes. The calendar and pinned file paths use plugin settings. Notes and shelf contents are not added to AI prompts.
- **Client activity** is off by default. To enable it, allow commands and turn on monitoring in the AI settings. It checks process names for the current user and local session status or timestamps, including read-only queries against Codex and OpenCode databases. A recent session is only an estimate of activity.
- **Chat** requires separately installed and configured clients. Messages and thread context go to the selected client. The island keeps drafts in memory until reload. Clients may keep their own logs and use account quota. The older Antigravity `agentapi` handoff requires explicit confirmation because the prompt is visible in process arguments.
- **Files** remain at their original paths when placed on the shelf. The receiving app handles copy or move on drag-out. Phone transfers require an available paired device, a selected file and an explicit send action.
- **Requirements** include Python 3 for helpers, the chosen CLI for chat and `kdeconnect-cli` for phone transfers. The plugin does not install clients or download executable code.

## По-русски

Плагин для Serpantinum 2.8.0 и новее, API 1. Для установки из GitHub используйте команду выше. Для разработки из постоянного каталога плагина выполните

```sh
serpantinum plugin validate .
serpantinum plugin link .
```

Включите Dynamic Island в настройках плагинов. Используйте только одну установленную копию.

## Управление

- Откройте островок через меню Serpantinum. При воспроизведении он показывает трек. Для выбора плеера и управления нужны метаданные и команды MPRIS. Для некоторых других источников доступны только сведения о музыкальном потоке PipeWire. Островки на всех экранах синхронно обновляют обложку, в том числе при смене трека с тем же путём к файлу. Плагин не скачивает обложки сам и зависит от данных плеера и кэша оболочки. Строка песни возможна при наличии синхронизированного текста у оболочки.
- В разделе «Настройки → Вид → Язык» можно выбрать русский, английский, украинский, немецкий или язык Serpantinum. По умолчанию островок использует тему оболочки и её формат часов. В компактном режиме он скрывается за полноэкранными приложениями. В разделе внешнего вида можно отключить «Часы в простое», чтобы вернуть полоску, или скрыть весь островок в простое. Закрепления остаются видны. При воспроизведении или активности помощника показывается соответствующая панель. Через 2 секунды после ухода курсора панель сворачивается. Возврат указателя отменяет отсчёт. Пока открыт список в настройках, выбор модели или плеера, островок остаётся раскрытым. Если после закрытия списка указатель снаружи, отсчёт начинается заново. Если курсор снаружи, каждое изменение текста начинает отсчёт заново. Во время перетаскивания и ввода через IME таймер приостановлен. После открытия командой отсчёт начнётся только после первого наведения и ухода указателя. Команды открывают островок на активном экране. В чате и заметках сразу можно печатать. Чтобы вернуть клавиатуру приложению, нажмите Esc или щёлкните за пределами островка на любом экране. В разделе внешнего вида можно отключить автосворачивание или выбрать задержку от 1 до 10 секунд. Размер, положение, фон, акцент, форма и скорость анимации настраиваются. Тот же параметр управляет переходами внутри островка. Режим без анимации сразу завершает сдвиг страниц.
- Наведите указатель или перетащите локальные файлы на островок, чтобы открыть полку. На полке хранятся ссылки на пути. Закреплённые пути переживают перезапуск. Управляющие символы в именах из старых закреплений отображаются в виде кодов, например %09 для табуляции. Новые файлы с такими именами не принимаются. Снятие с полки не удаляет оригинал. Для перетаскивания из полки по умолчанию запрашивается копирование. Перемещение можно выбрать в настройках. Итоговое действие зависит от принимающего приложения. В режиме переноса получатель может выбрать копирование. Полка убирает ссылки только после подтверждённого переноса всего набора: все исходные пути наблюдались в начале и затем исчезли. Если переместилась лишь часть, приложение отказалось, файл уже отсутствовал или приёмник не подтвердил действие, все ссылки и пины остаются. Устаревшую ссылку можно убрать вручную.
- Вкладка «Заметки» показывает записи Serpantinum из раздела быстрых действий. В списке доступны названия, даты, поиск по названию и закрепления. Откройте запись для редактирования и предпросмотра Markdown. Плагин сохраняет изменения после паузы в 650 мс или при уходе с вкладки. Удаление с подтверждением действует в обеих панелях. Календарь остаётся в настройках плагина.
- Для записей с предыдущей версии есть кнопка «Импорт из островка». Она переносит тексты без дублей и оставляет резервную копию в старых настройках. При конфликте можно сохранить черновик отдельной записью. Несохранённый черновик доступен в памяти до перезагрузки плагина.
- В Serpantinum 2.8.0 используется штатный файл quickactions/notes.json из каталога состояния, определённого оболочкой. Если его ещё нет, запуск команд и Python 3 позволяют создать файл с правами 0600. Без этого разрешения создайте первую запись в штатной панели. Существующий файл сохраняет свои права. Данные хранятся локально без шифрования. Плагин не передаёт записи помощникам или внешним сервисам.
- Уведомления, их предпросмотр и индикаторы загрузок можно включить отдельно. Для ответа нужны поддержка со стороны приложения и подтверждение функции в SDK. В Serpantinum 2.8.0 SDK не сообщает о поддержке встроенного ответа, поэтому поле скрыто. Загрузки распознаются по временным файлам, это не общий менеджер загрузок. Индикатор использует только метаданные из каталога загрузок XDG (не более 128 временных файлов за опрос); если каталог отключён, он не сканирует домашнюю папку. Завершение распознаётся только при замене временного имени итоговым с сохранением идентичности обычного файла. При недостаточной информации завершение не показывается.
- Для телефона нужен kdeconnect-cli и уже сопряжённое доступное устройство. Выберите телефон, даже если он один, затем файл и «Отправить файл». Перед передачей повторно проверяется доступность выбранного ID; положительный ответ CLI означает передачу KDE Connect, а не подтверждение доставки телефоном.

## Чат и приватность

Для внешних помощников, телефона и отслеживания загрузок нужны Python 3 в PATH сеанса и разрешение запуска команд. В манифесте также указаны разрешения на мультимедиа, звук, уведомления и сеть. Выдавайте только права для нужных функций.

Чат использует установленные и настроенные пользователем программы Codex (ChatGPT через CLI), Claude Code, OpenCode, Gemini CLI, Ollama и Antigravity (agy). Поддержка флагов зависит от версии CLI. Вход выполняется отдельно. Для Ollama нужна уже установленная локальная модель. Плагин перечисляет модели через `ollama list`, сверяет локальные метаданные через `/api/show` и отправляет текст только на `/api/generate` по адресу 127.0.0.1:11434. Для автовыбора рассматриваются первые 128 допустимых имён; другую локальную модель можно указать явно. Для обоих запросов нужен сервер с поддержкой явного суффикса источника `:local`; на более старой версии обновите Ollama. Подмена выбранного тега облачным псевдонимом между вызовами не переключает источник. Облачные теги и псевдонимы с remote_host/remote_model пропускаются. Команды pull и run не используются: исчезнувшая модель даст ошибку без загрузки. Ожидается доверенный локальный сервер. Для строгого запрета облака на самом сервере см. [Ollama FAQ](https://docs.ollama.com/faq).

В чате нажмите на название помощника вверху, выберите клиента и нажмите на модель. Выбор сохранится отдельно для каждого клиента. Для возврата к настройкам клиента выберите «Авто». Кнопка с круговой стрелкой обновляет список. Можно выбрать строку стрелками и подтвердить клавишей Enter. Ранее введённая вручную модель остаётся доступной как сохранённая.

Codex использует видимые модели из локального каталога. OpenCode показывает избранные и недавние модели из своего локального списка. Claude Code и Gemini CLI предлагают короткие имена моделей, которые обрабатывает сам клиент. Ollama показывает только установленные модели, подтверждённые на локальном сервере. При пустом списке откройте соответствующий клиент и обновите каталог или используйте «Авто».

Для Antigravity нужен отдельный клиент [agy](https://antigravity.google/cli) в PATH сеанса или ~/.local/bin. Войдите через agy login, если потребуется. Только при открытии или обновлении списка Antigravity и наличии разрешений «Запуск команд» и «Сеть» выполняется agy models. Доступные варианты определяет клиент. Для старого значения Helium используется Gemini Helium (High). Список моделей не отправляет сообщений.

Чат через agy передаёт сообщение и контекст выбранного диалога через stdin в отдельном временном каталоге, в режиме plan с флагом sandbox. Ответ появляется после завершения запроса. Оборванные ответы не попадают в контекст следующей реплики. Для старых установок с agentapi без agy остаётся передача задачи в родное приложение только при наличии окружения Antigravity и явном двойном подтверждении. В этом режиме текст задачи виден в аргументах процесса. Не отправляйте секреты. Остановка запроса островка не отменяет задачу, уже переданную другому приложению.

Внешняя активность определяется по доступным локальным признакам, включая процессы, отметки времени и состояние сеансов. Недавняя активность не гарантирует, что агент сейчас выполняет задачу. По умолчанию слежение за клиентами ИИ и индикатор громкости отключены. Их можно включить в разделах «ИИ» и «Система». Диалоги и черновики островка живут в памяти до выгрузки плагина. Внешние инструменты могут сохранять собственную историю.

## IPC и тесты

```sh
serpantinum plugin ipc mrquster.dynamic-island toggle
serpantinum plugin ipc mrquster.dynamic-island chat
serpantinum plugin ipc mrquster.dynamic-island settings
serpantinum plugin ipc mrquster.dynamic-island status
python3 -B -m unittest discover -s tests -v
```

Другие команды IPC — open, close, notes, calendar, phone, playPause, previous и next.

## Testing

Use Qt 6 Quick Test with Qt Quick Controls, Effects, QtTest and Qt.labs.folderlistmodel installed. Set `QMLTESTRUNNER` to your Qt 6 runner if it has a different name. Override `SERPANTINUM_SDK` if the shell sources live elsewhere.

```sh
serpantinum plugin validate .
export QMLTESTRUNNER="${QMLTESTRUNNER:-/usr/lib/qt6/bin/qmltestrunner}"
python3 -B -m unittest discover -s tests
imports="$(mktemp -d)"
ln -s "${SERPANTINUM_SDK:-$HOME/.local/share/serpantinum/current/src/quickshell}" "$imports/qs"
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software "$QMLTESTRUNNER" -import "$imports" -input tests
```

The local checks use synthetic inputs. Playback on physical displays, client availability and sending a file to a phone depend on the desktop session.

## License

[MIT](LICENSE)
