# DiscordOS 6.22 «Blurple»

DiscordOS — дистрибутив Linux на базе **Debian GNU/Linux 12 (bookworm)** с обычным рабочим
столом **XFCE**, своим оформлением и штатным установщиком Debian. При установке задаётся
один дополнительный вопрос — **«Install Discord?»**, и если он отмечен, вместе с системой с
установочного диска ставится настоящий официальный клиент Discord (пакет `discord` 1.0.177,
офлайн, без интернета).

Система устроена как обычный Linux-дистрибутив: никакого веб-десктопа в браузере, kiosk-режима
и автозапуска браузера на весь экран нет. Своё в дистрибутиве — только оформление DiscordOS
(обои, панель, меню загрузки, экран входа, имя системы) и вопрос установщика про Discord.

## Что внутри

- **База:** Debian 12 bookworm, amd64, BIOS и UEFI, загрузчик GRUB, live-режим через live-build.
- **Рабочий стол:** XFCE 4.18 (`xfce4`, `xfwm4`, `xfce4-panel`, `xfdesktop4`, `thunar`,
  `xfce4-terminal`, `mousepad`, `ristretto`, `xfce4-notifyd`, `xfce4-power-manager`,
  `xfce4-pulseaudio-plugin`).
- **Вход в систему:** lightdm. В live-режиме — автоматический вход пользователя `user`
  (стандартное поведение live-config). В установленной системе — обычный экран входа.
- **Сеть:** NetworkManager с апплетом в трее (`network-manager-gnome`).
- **Звук:** PulseAudio.
- **Браузер:** Chromium (без kiosk-режима и без подсказок-«переводчиков» — обычный браузер).
- **Шрифты:** DejaVu, Liberation.
- **Discord:** официальный `.deb` лежит на установочном диске (в пуле ISO) вместе с его
  библиотеками, поэтому ставится без сети. В live-образе он уже установлен; в установленной
  системе появляется только если в установщике отмечен вопрос «Install Discord?».

### Оформление DiscordOS

Всё оформление сделано штатными средствами Debian, без самодельных приложений:

- **`/etc/os-release`, `/etc/lsb-release`, `/etc/issue`** — система представляется как
  `DiscordOS 6.22 (Blurple)`, `ID=discordos`, `ID_LIKE=debian`, кодовое имя `blurple`
  (база — Debian 12 bookworm).
- **Hostname и пользователь:** `discordos`; в live-режиме полное имя пользователя — `DiscordOS User`.
- **Обои** `/usr/share/backgrounds/discordos/wallpaper.png` (1920×1080) — в live-режиме и
  установленной системе это фон рабочего стола XFCE.
- **Панель XFCE:** кнопка меню называется «DiscordOS» и несёт свою иконку
  `/usr/share/pixmaps/discordos.png`, в доке — ярлык Discord.
- **Экран входа lightdm** показывает фон DiscordOS.
- **Меню загрузки isolinux:** заголовок «DiscordOS 6.22 (Blurple)», свой фон и пункты
  «Run DiscordOS live (amd64)», «Run DiscordOS live (amd64 fail-safe mode)»,
  «Install DiscordOS on the disk», «Advanced install options», «Utilities».
- **Меню GRUB** установленной системы: пункт «DiscordOS GNU/Linux»
  (`GRUB_DISTRIBUTOR="DiscordOS"`) и фон DiscordOS (`GRUB_BACKGROUND`).

## Скачать

Образ и контрольная сумма — в релизе [`v6.22`](https://github.com/Maxim-Metal-Cat/DiscordOS/releases/tag/v6.22):

| Файл | Размер | SHA-256 |
|---|---|---|
| `DiscordOS-6.22-amd64.iso` | 1021 МиБ (1 070 596 096 байт) | `42706040484272fd9887ef3786909f7e2153b97d8fd73d9a9d10900b862245e4` |
| `sha256.txt` | 91 байт | |

Проверка целостности:

```bash
sha256sum -c sha256.txt
```

Запись на флешку (Linux): `sudo dd if=DiscordOS-6.22-amd64.iso of=/dev/sdX bs=4M
status=progress oflag=sync` (вместо `sdX` — ваша флешка; данные на ней будут стёрты).
В VMware/VirtualBox/QEMU образ подключается как CD/DVD-диск.

## Как выглядит и как установить

1. Загрузитесь с ISO. В меню isolinux/GRUB выберите **Install DiscordOS on the disk**
   (третий пункт; первые два — «Run DiscordOS live (amd64)» и его fail-safe режим для запуска
   без установки).
2. Дальше — стандартный **Debian Installer** (текстовый, как у netinst-образов): язык, раскладка,
   сеть (можно пропустить), разметка диска, пользователь, GRUB. Hostname установленной системы
   по умолчанию — `discordos`.
3. После разметки установщик спросит **«Install Discord?»** (по умолчанию — да).
   - Отмечено — на установленную систему ставится настоящий Discord из пула установочного диска.
   - Снято — ставится только система (если Discord был в образе, он из установленной системы удаляется).
4. Перезагрузка → GRUB «DiscordOS GNU/Linux» → экран входа lightdm → ваш пользователь →
   рабочий стол XFCE. Discord (если он ставился) — в меню приложений, ярлык `discord.desktop`.

Автоматическая установка без вопросов (как в CI) использует `preseed.cfg` с установочного диска:

```
boot: install preseed/file=/cdrom/preseed.cfg auto=true priority=critical
```

Этот preseed создаёт пользователя `discordos` (`discordos`/`discordos`), ставит систему на
первый диск и отвечает «да» на вопрос об установке Discord (`discordos/install-discord boolean true`).
Отказ от Discord — `discordos/install-discord boolean false`.

## Если Discord не ставили при установке

Ничего страшного: система — обычный Debian, и клиент можно поставить позже командой из
интернета: `sudo apt install discord` (после подключения репозитория Discord) или скачав
`Discord.deb` с discord.com и установив его через `sudo apt install ./Discord.deb`.

## Что проверяется автоматически

Сборка и тесты идут в GitHub Actions (`.github/workflows/iso.yml`, workflow «ISO»):

- **build** — `live-build` в контейнере `debian:bookworm` собирает ISO
  `DiscordOS-6.22-amd64.iso`, скачивает официальный `Discord.deb` и сверяет его SHA-256
  (`sha256sum`), кладёт `.deb` в пул ISO и считает контрольную сумму образа.
- **smoke** — ISO загружается в QEMU (BIOS, 3072 МБ) и снимаются скриншоты экрана до рабочего
  стола XFCE; скриншоты выкладываются артефактом `iso-boot-screenshots`.
- **install-test** — полная установка на чистый 8-ГиБ виртуальный диск в QEMU в авторежиме
  (preseed): «Install DiscordOS on the disk» → диск размечается и система ставится → Discord
  ставится из пула ISO → перезагрузка в установленную систему → ACPI-выключение.
  После этого тест монтирует диск и проверяет 31 пункт: лог установщика
  (`discordos-installer: ok`), пакет `discord` 1.0.177 в dpkg, ярлык
  `/usr/share/applications/discord.desktop`, восстановленный `systemctl`, пакеты
  `lightdm`, `xfce4`, `chromium` в установленной системе, сессия `/usr/bin/xfce4-session`,
  отсутствие автовхода `user` в `lightdm.conf`, отсутствие kiosk-файлов, пользователь
  `discordos`, GRUB и ядро, а также брендинг: `os-release`/`lsb-release` с DiscordOS 6.22,
  hostname `discordos`, обои и иконка DiscordOS, фон рабочего стола XFCE, заголовок панели
  «DiscordOS», ярлык Discord в доке, фон экрана входа lightdm, `GRUB_DISTRIBUTOR=DiscordOS`,
  фон GRUB и пункт меню «DiscordOS» в `grub.cfg`, отсутствие оставшегося apt-репозитория
  установщика. Последний прогон: run `53168056340` — 31/31 PASS.

Что в CI **не** проверяется:

- ручное прохождение установщика с клавиатуры (выбор языка, разметка диска, ввод пароля);
- нажатие галочки «Install Discord?» в интерактивном режиме (в CI preseed отвечает заранее);
- запуск самого клиента Discord и вход в аккаунт (нужен аккаунт Discord и сеть);
- вход в систему с паролем на экране lightdm: CI снимает сам экран входа (скриншот 04
  ниже), но пароль не вводит;
- поведение live-сессии дольше ~10 минут: после этого срабатывает штатное засыпание экрана
  XFCE (на скриншотах smoke кадры становятся чёрными).

## Скриншоты

Все снимки сделаны из этой самой сборки (ISO 6.22) в QEMU в CI: `smoke` (загрузка live-образа)
и `install-test` (установка на диск и перезагрузка в установленную систему).

| | |
|---|---|
| ![Меню загрузки](screenshots/01-boot-menu.png) **Меню загрузки** — isolinux: «Run DiscordOS live (amd64)», «Run DiscordOS live (amd64 fail-safe mode)», «Install DiscordOS on the disk» | ![Рабочий стол XFCE](screenshots/02-live-desktop.png) **Live-режим** — рабочий стол XFCE с обоями и панелью DiscordOS и ярлыком Discord в доке |
| ![Установщик](screenshots/03-installer.png) **Установщик Debian** — идёт установка на диск | ![Экран входа lightdm](screenshots/04-login-screen.png) **Установленная система** — экран входа lightdm на фоне DiscordOS перед рабочим столом XFCE |
| ![Меню GRUB установленной системы](screenshots/05-grub-menu.png) **GRUB установленной системы** — пункт «DiscordOS GNU/Linux» с фоном DiscordOS | |

## Структура репозитория

```
.
├── screenshots/                     — скриншоты этой сборки для README
├── iso/
│   ├── build-in-container.sh        — сборка ISO в debian:bookworm (live-build)
│   ├── package-lists/               — состав системы: XFCE, lightdm, Chromium, зависимости Discord
│   ├── includes.chroot/             — файлы, которые кладутся в образ: os-release, обои, иконка,
│   │                                  настройки XFCE, lightdm, live-config
│   ├── installer/discordos-installer/ — udeb установщика с вопросом «Install Discord?»
│   ├── hooks/normal/                — хук, добавляющий udeb в .disk/udeb_include и правящий grub.cfg
│   ├── bootloaders/                 — меню и фоны syslinux и GRUB
│   ├── preseed.cfg                  — ответы для автоматической установки (/preseed.cfg на диске)
│   ├── smoke-test.sh                — загрузка ISO в QEMU со скриншотами
│   └── install-test.sh              — автоматическая установка на диск в QEMU и проверка результата
├── .github/workflows/iso.yml        — сборка ISO, smoke-тест и тест установки в GitHub Actions
└── README.md
```

## Известные ограничения

- Установщик текстовый (Debian Installer без графического интерфейса).
- Образ только для amd64.
- В live-режиме Discord уже установлен вместе с системой; в установленную систему он ставится
  только если отмечен вопрос «Install Discord?».
- В установленной системе для входа используется пользователь, созданный в установщике;
  в live-режиме — пользователь `user` без пароля (автовход lightdm).

## Дисклеймер

DiscordOS — фанатский проект, не связан с Discord Inc. Discord® — торговая марка Discord Inc.
Официальный клиент Discord распространяется самой Discord Inc. по её условиям; в ISO он
скачивается с discord.com при сборке.
