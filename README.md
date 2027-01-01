# DiscordOS 6.22

DiscordOS — дистрибутив Linux на базе **Debian GNU/Linux 12 (bookworm)** с обычным рабочим
столом **XFCE**. Ставится на диск штатным установщиком Debian; при установке задаётся один
дополнительный вопрос — **«Install Discord?»**, и если он отмечен, вместе с системой с
установочного диска ставится настоящий официальный клиент Discord (пакет `discord` 1.0.177,
офлайн, без интернета).

Больше в дистрибутиве нет ничего «своего»: ни веб-десктопа в браузере, ни kiosk-режима,
ни автозапуска браузера на весь экран. Всё, что есть в системе, — это пакеты Debian.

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
  библиотеками, поэтому ставится без сети.

## Скачать

Образ и контрольная сумма — в релизе [`v3.6.2`](https://github.com/Maxim-Metal-Cat/DiscordOS/releases/tag/v3.6.2):

| Файл | Размер | SHA-256 |
|---|---|---|
| `DiscordOS-3.6.2-amd64.iso` | 1016 МиБ (1 065 353 216 байт) | `b47450296fb9ecc5aa61ac1e088ce41fd2b2018c4200fe791c5f2fe59f846fc8` |
| `DiscordOS-3.6.2-amd64.iso.sha256` | | |

Проверка целостности:

```bash
sha256sum -c DiscordOS-3.6.2-amd64.iso.sha256
```

Запись на флешку (Linux): `sudo dd if=DiscordOS-3.6.2-amd64.iso of=/dev/sdX bs=4M
status=progress oflag=sync` (вместо `sdX` — ваша флешка; данные на ней будут стёрты).
В VMware/VirtualBox/QEMU образ подключается как CD/DVD-диск.

## Как выглядит и как установить

1. Загрузитесь с ISO. В меню isolinux/GRUB выберите **Start installer** (третий пункт;
   первые два — «Live system» и «Live fail-safe» для запуска без установки).
2. Дальше — стандартный **Debian Installer** (текстовый, как у netinst-образов): язык, раскладка,
   сеть (можно пропустить), разметка диска, пользователь, GRUB.
3. После разметки установщик спросит **«Install Discord?»** (по умолчанию — да).
   - Отмечено — на установленную систему ставится настоящий Discord из пула установочного диска.
   - Снято — ставится только система.
4. Перезагрузка → GRUB → экран входа lightdm → ваш пользователь → рабочий стол XFCE.
   Discord (если он ставился) — в меню приложений, ярлык `discord.desktop`.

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
  (`sha256sum`), кладёт `.deb` в пул ISO и считает `.sha256` образа.
- **smoke** — ISO загружается в QEMU (BIOS, 3072 МБ, без kiosk-режима) и снимаются скриншоты
  экрана до рабочего стола XFCE; скриншоты выкладываются артефактом `iso-boot-screenshots`.
- **install-test** — полная установка на чистый 8-ГиБ виртуальный диск в QEMU в
  авторежиме (preseed): «Start installer» → диск размечается и система ставится → Discord
  ставится из пула ISO → перезагрузка в установленную систему → ACPI-выключение.
  После этого тест монтирует диск и проверяет 17 пунктов: лог установщика
  (`discordos-installer: ok`), пакет `discord` 1.0.177 в dpkg, ярлык
  `/usr/share/applications/discord.desktop`, восстановленный `systemctl`, пакеты
  `lightdm`, `xfce4`, `chromium` в установленной системе, сессия `/usr/bin/xfce4-session`,
  отсутствие автовхода `user` в `lightdm.conf`, отсутствие kiosk-файлов, пользователь
  `discordos`, GRUB и ядро. Последний прогон: run `53160344414` — 17/17 PASS.

Что в CI **не** проверяется:

- ручное прохождение установщика с клавиатуры (выбор языка, разметка диска, ввод пароля);
- нажатие галочки «Install Discord?» в интерактивном режиме (в CI preseed отвечает заранее);
- запуск самого клиента Discord и вход в аккаунт (нужен аккаунт Discord и сеть);
- вход в систему с паролем на экране lightdm: CI снимает сам экран входа (скриншот 04
  ниже), но пароль не вводит;
- поведение live-сессии дольше ~10 минут: после этого срабатывает штатное засыпание экрана
  XFCE (на скриншотах smoke кадры становятся чёрными).

## Скриншоты

Все четыре сделаны из этой самой сборки (ISO 3.6.2) в QEMU в CI: `smoke` (загрузка live-образа) и
`install-test` (установка на диск).

| | |
|---|---|
| ![Меню загрузки](screenshots/01-boot-menu.png) **Меню загрузки** — isolinux: «Live system», «Live system (amd64 fail-safe mode)», «Start installer» | ![Рабочий стол XFCE](screenshots/02-live-desktop.png) **Live-режим** — рабочий стол XFCE |
| ![Установщик](screenshots/03-installer.png) **Установщик Debian** — идёт установка на диск | ![Экран входа lightdm](screenshots/04-login-screen.png) **Установленная система** — экран входа lightdm перед рабочим столом XFCE |

## Структура репозитория

```
.
├── screenshots/                     — скриншоты этой сборки для README
├── iso/
│   ├── build-in-container.sh        — сборка ISO в debian:bookworm (live-build)
│   ├── package-lists/               — состав системы: XFCE, lightdm, Chromium, зависимости Discord
│   ├── installer/discordos-installer/ — udeb установщика с вопросом «Install Discord?»
│   ├── hooks/normal/                — хук, добавляющий udeb в .disk/udeb_include
│   ├── bootloaders/                 — меню syslinux и GRUB
│   ├── preseed.cfg                  — ответы для автоматической установки (/preseed.cfg на диске)
│   ├── smoke-<secret-hidden>.sh              — загрузка ISO в QEMU со скриншотами
│   └── install-<secret-hidden>.sh            — автоматическая установка на диск в QEMU и проверка результата
├── .github/workflows/iso.yml        — сборка ISO, smoke-тест и тест установки в GitHub Actions
└── README.md
```

## Известные ограничения

- Установщик текстовый (Debian Installer без графического интерфейса).
- Образ только для amd64.
- В live-режиме Discord не установлен — он ставится только в установленную систему по галочке.
- В установленной системе для входа используется пользователь, созданный в установщике;
  в live-режиме — пользователь `user` без пароля (автовход lightdm).

## Дисклеймер

DiscordOS — фанатский проект, не связан с Discord Inc. Discord® — торговая марка Discord Inc.
Официальный клиент Discord распространяется самой Discord Inc. по её условиям; в ISO он
скачивается с discord.com при сборке.
