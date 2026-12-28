# پنل سنایی تک‌پورت (Sanaei 3x-ui Single-Port)

اجرای پنل رسمی [3x-ui](https://github.com/MHSanaei/3x-ui) **بدون هیچ تغییری در کدش**،
طوری که پنل، سرور اشتراک و اینباندهای WebSocket همه از **یک پورت عمومی** رد شوند.
مخصوص **شل** است: جایی که محدودیت پورت داری و فقط یک پورت HTTP پشت HTTPS خود شل می‌گیری.
روی سرور/وی‌پی‌اس معمولی که محدودیت پورت نیست، نیازی به این روش نیست و نصب عادی سنایی کافی است.

## چطور کار می‌کند؟

```
اینترنت ──HTTPS──▶ (فرانت سرور شما) ──▶ پورت 8080 ──▶ Caddy ──┬─ /مسیر-مخفی-پنل/*  ─▶ 3x-ui :2053
                                                              ├─ /مسیر-مخفی-اشتراک/* ─▶ اشتراک :2096
                                                              ├─ /ws1 /hu1 ─▶ اینباند :10001
                                                              ├─ /ws2 ─▶ اینباند :10002
                                                              ├─ /ws3 ─▶ اینباند :10003
                                                              └─ بقیه ─▶ "It works!"
```

- هر دو کانتینر (3x-ui رسمی + Caddy) داخل یک Pod با Podman بدون روت اجرا می‌شوند.
- فقط پورت 8080 روی `127.0.0.1` منتشر می‌شود؛ بقیه پورت‌ها داخلی‌اند.
- مسیر پنل و اشتراک تصادفی ساخته می‌شود و در `~/sanaei/.secrets` ذخیره می‌شود.
- ریشه سایت «It works!» نشان می‌دهد تا چیزی لو نرود.

## پیش‌نیاز

- لینوکس با Podman (بدون نیاز به روت)
- یک زیردامنه شل که HTTPS آن به پورت 8080 وصل شود (در پنل شل، زیردامنه را به پورت 8080 وصل کنید)

## نصب

```bash
git clone https://github.com/illay0569/sanaei-single-port.git
cd sanaei-single-port
bash install.sh
```

خروجی اسکریپت آدرس پنل را نشان می‌دهد، مثلاً:

```
http://127.0.0.1:8080/AbCdEfGh12345678/
```

با دامنه خودتان بازش کنید: `https://your-domain.example/AbCdEfGh12345678/`

> ⚠️ ورود پیش‌فرض `admin/admin` است؛ بلافاصله بعد از اولین ورود عوضش کنید.

پورت را می‌شود عوض کرد: `SANAEI_PORT=9090 bash install.sh`

## ساخت اینباند

داخل پنل، اینباند VLESS بسازید با این تنظیمات:

| فیلد | مقدار |
|---|---|
| Listen IP | `127.0.0.1` |
| Port | `10001` (یا 10002 / 10003 برای اینباندهای بعدی) |
| Protocol | VLESS |
| Transmission | WebSocket |
| Path | `/ws1` (متناظر با پورت: 10001→`/ws1`، 10002→`/ws2`، 10003→`/ws3`) |
| TLS | خاموش (HTTPS را فرانت سرور شما تأمین می‌کند) |

در لینک اشتراک/کانفیگ کاربر، آدرس سرور دامنه شما و پورت `443` است.

## محدودیت‌ها

- **Reality و gRPC** پشت فرانت HTTPS کار نمی‌کنند؛ فقط WebSocket و HTTPUpgrade.
- اگر فرانت سرور شما WebSocket را رد نمی‌کند، این روش جواب نمی‌دهد.
- مسئولیت ترافیک کاربران با صاحب سرور است؛ برای استفاده شخصی و افراد مطمئن.

## مدیریت

```bash
podman ps --pod                 # وضعیت
podman logs sanaei-3xui         # لاگ پنل
podman restart sanaei-3xui      # ری‌استارت پنل
cat ~/sanaei/.secrets           # مسیرهای مخفی (خصوصی نگه دارید)
```

آپدیت پنل: ایمیج رسمی را دوباره بگیرید و کانتینر را با همان ولوم‌ها بسازید؛
داده‌ها در `~/sanaei/db` می‌مانند.

---

## English summary

Runs the official, unmodified [3x-ui](https://github.com/MHSanaei/3x-ui) image
behind Caddy in a rootless Podman pod, so the panel, subscription server and
WebSocket inbounds share **one public port** (8080). Random secret paths for
panel/subscription; everything else answers `It works!`. Reality/gRPC do not
work behind an HTTPS front — WebSocket/HTTPUpgrade only. Install with
`bash install.sh`, then change the default `admin/admin` login immediately.
