# Skyline Aurora 2.0.4-r13

Тестовая сборка [Tachyon](https://github.com/Dushnilin/tachyon) для OpenWrt 25.12.x с APK. Устанавливает приложение и панель маршрутизации. Прошивка роутера сохраняется.

| Модель | Архитектура OpenWrt | Пакет |
| --- | --- | --- |
| FriendlyElec NanoPi R3S | aarch64_generic | [NanoPi APK](https://github.com/Sasha174ru/skyline/releases/download/v2.0.4-r13/skyline-2.0.4-r13-nanopi-r3s-aarch64_generic.apk) |
| Xiaomi AX3000T, стандартная разметка или U-Boot mod | aarch64_cortex-a53 | [Xiaomi APK](https://github.com/Sasha174ru/skyline/releases/download/v2.0.4-r13/skyline-2.0.4-r13-ax3000t-aarch64_cortex-a53.apk) |

Для заводской прошивки Xiaomi и OpenWrt с opkg этот метод не подходит.

## Установка через Termius

Подключитесь по SSH как root из локальной сети. Сохраните резервную копию вне устройства и обеспечьте местный доступ. **Skyline заменяет пакет tachyon 2.x. При перезапуске возможен обрыв VPN, DNS и удалённого доступа.** Миграция с Tachyon 1.x и понижение версии заблокированы.

Одна команда для обеих моделей. Скрипт сам определит плату и архитектуру.

```sh
wget -O /tmp/skyline-setup.sh https://raw.githubusercontent.com/Sasha174ru/skyline/main/install.sh && sh /tmp/skyline-setup.sh -y
```

Для проверки модели, загрузки и SHA-256 без установки выполните

```sh
wget -O /tmp/skyline-setup.sh https://raw.githubusercontent.com/Sasha174ru/skyline/main/install.sh && sh /tmp/skyline-setup.sh --check
```

Проверка не тестирует доступность пакетов в репозиториях OpenWrt, запуск VPN и скорость сети.

## Что произойдёт

1. Скрипт скачает APK и проверит SHA-256. Если ядро отсутствует, он загрузит [tachyon-core 0.7.7](https://github.com/Dushnilin/tachyon-core/releases/tag/v0.7.7). Существующее работающее ядро сохранится.
2. Перед изменениями создаст локальную копию настроек в /root/skyline-backup.XXXXXX/config.tar.gz. В ней могут быть секреты. Это не полный образ системы. Автоматического отката установки нет.
3. Установит недостающие зависимости из репозиториев OpenWrt и локальные APK. Для неподписанных пакетов используется разовый флаг --allow-untrusted. Скрипт проверит хеш бинарного файла, вывод версии и состояние службы.
4. После установки откройте LuCI → Службы → Tachyon. Если служба не запускается, проверьте журнал командой `logread -e tachyon`.

Для временных файлов требуется 24 МиБ в /tmp. Перед установкой предусмотрена проверка запаса места на накопителе, включая копию настроек. На Xiaomi доступный объём зависит от разметки и других установленных пакетов. Реальное потребление зависит от сжатия и зависимостей.

## Состав выпуска

[Скачать выпуск, SHA256SUMS и исходники](https://github.com/Sasha174ru/skyline/releases/tag/v2.0.4-r13) · [Исходный код приложения](https://github.com/Sasha174ru/skyline/releases/download/v2.0.4-r13/Skyline-Aurora-r13-Source.zip) · [Описание исходной сборки R3S](README-ru.txt)

Для Xiaomi скрипт repack.py адаптирует метаданные пакета. Статический бинарный файл AArch64 и все данные пакета идентичны версии R3S. Установка на физических устройствах не проверена. Встроенный 60-секундный откат относится только к пробному применению настроек в работающем процессе. Скрипт из архива исходников относится к оригинальному Tachyon. Для Skyline используйте команду выше.

Лицензия приложения и установщика — GPL-2.0-only. Исходная сборка предоставлена как Skyline Aurora r13 на базе Tachyon 2.0.4.
