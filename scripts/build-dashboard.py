#!/usr/bin/env python3
"""
Kindle 3 Modern Dashboard Builder (v1.3 Interactive)
Generates a 10-page interactive E-Ink bundle:
  - dashboard.png (Page 1: Weather, Book, 4 Indices, HK News [A-D], World News [E-H])
  - page2.png     (Page 2: FX/Gold/BTC, HK/US Watchlist, HKO 4-Day Forecast)
  - article_a.png .. article_h.png (Full detail reader pages for keys A-H)
Packs into dashboard_bundle.tar and pushes to Kindle 3 in one SSH stream (or outputs for GitHub Actions).
"""

import argparse
import html
import json
import os
import re
import shutil
import subprocess
import tarfile
import urllib.request
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from email.utils import parsedate_to_datetime
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
TPL_P1 = REPO_ROOT / "dashboard" / "template.html"
TPL_P2 = REPO_ROOT / "dashboard" / "page2_template.html"
TPL_ART = REPO_ROOT / "dashboard" / "article_template.html"
WORK_DIR = REPO_ROOT / "dashboard" / ".build"
DEFAULT_OUTPUT_PNG = REPO_ROOT / "dashboard" / "dashboard.png"
DEFAULT_BUNDLE_TAR = REPO_ROOT / "dashboard" / "dashboard_bundle.tar"
KEY_PATH = REPO_ROOT / ".keys" / "kindle_rsa"
KINDLE_IP = os.environ.get("KINDLE_IP", "192.168.1.122")

HKT = timezone(timedelta(hours=8))
UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"

GOOGLE_NEWS_HK_RSS = "https://news.google.com/rss?hl=zh-HK&gl=HK&ceid=HK:zh-Hant"
WORLD_NEWS_RSS = "https://rthk.hk/rthk/news/rss/c_expressnews_cinternational.xml"
HKO_CURRENT_URL = "https://data.weather.gov.hk/weatherAPI/opendata/weather.php?dataType=rhrread&lang=tc"
HKO_9DAY_URL = "https://data.weather.gov.hk/weatherAPI/opendata/weather.php?dataType=fnd&lang=tc"


def fetch_url(url: str, timeout: int = 10) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read()


def format_pub_date(pub_str: str) -> str:
    if not pub_str:
        return ""
    try:
        dt = parsedate_to_datetime(pub_str).astimezone(HKT)
        return dt.strftime("%m/%d %H:%M HKT")
    except Exception:
        return pub_str[:16]


def get_hko_weather():
    try:
        data = json.loads(fetch_url(HKO_CURRENT_URL).decode("utf-8"))
        temps = data.get("temperature", {}).get("data", [])
        station, temp_val = "香港天文台", "--"
        preferred = ["青衣", "荃灣可觀", "荃灣城門谷", "深水埗", "香港天文台"]
        temp_map = {item.get("place", ""): item.get("value", "--") for item in temps}
        for p in preferred:
            if p in temp_map:
                station, temp_val = p, str(temp_map[p])
                break

        hum_list = data.get("humidity", {}).get("data", [])
        humidity = str(hum_list[0].get("value", "--")) if hum_list else "--"

        rain_str = "0 mm"
        for r in data.get("rainfall", {}).get("data", []):
            if r.get("place") in ("葵青", "荃灣"):
                rain_str = f"{r.get('max', 0)} mm"
                break

        icons = data.get("icon", [])
        code = icons[0] if icons else 0
        icon_map = {
            50: "天色晴朗", 51: "間有陽光", 52: "短暫陽光", 53: "陽光驟雨",
            54: "驟雨陽光", 60: "多雲", 61: "密雲", 62: "微雨", 63: "有雨",
            64: "大雨", 65: "雷暴", 70: "天色良好", 71: "天色良好", 72: "天色良好",
            73: "天色良好", 74: "天色良好", 75: "天色良好", 76: "大致多雲",
            77: "天色大致良好", 80: "大風", 81: "乾燥", 82: "潮濕", 83: "霧",
            84: "薄霧", 85: "煙霞", 90: "酷熱", 91: "炎熱", 92: "清涼", 93: "寒冷",
        }
        return {
            "station": station,
            "temp": temp_val,
            "humidity": humidity,
            "rain": rain_str,
            "desc": icon_map.get(code, "多雲"),
        }
    except Exception as exc:
        print(f"[warn] HKO weather failed: {exc}")
        return {"station": "葵青", "temp": "--", "humidity": "--", "rain": "--", "desc": "離線"}


def get_hko_forecast(days: int = 4):
    try:
        data = json.loads(fetch_url(HKO_9DAY_URL).decode("utf-8"))
        rows = []
        for f in data.get("weatherForecast", [])[:days]:
            d = f.get("forecastDate", "")
            date_lbl = f"{d[4:6]}/{d[6:8]}" if len(d) == 8 else d
            wk = f.get("week", "").replace("星期", "週")
            tmin = f.get("forecastMintemp", {}).get("value", "--")
            tmax = f.get("forecastMaxtemp", {}).get("value", "--")
            desc = f.get("forecastWeather", "").strip()
            rows.append({
                "date": f"{date_lbl} {wk}",
                "temp": f"{tmin}–{tmax}°C",
                "desc": desc,
            })
        return rows
    except Exception as exc:
        print(f"[warn] HKO 9-day forecast failed: {exc}")
        return [{"date": "--", "temp": "--", "desc": "無法取得未來預報"}]


def get_quote(symbol: str, label: str, decimals: int = None):
    url = f"https://query1.finance.yahoo.com/v8/finance/chart/{urllib.request.quote(symbol)}?interval=1d&range=2d"
    try:
        data = json.loads(fetch_url(url).decode("utf-8"))
        meta = data["chart"]["result"][0]["meta"]
        price = meta.get("regularMarketPrice")
        prev = meta.get("chartPreviousClose") or meta.get("previousClose")
        if price is None:
            raise ValueError("No price")
        chg_pct = ((price - prev) / prev * 100.0) if prev else 0.0
        sign = "+" if chg_pct >= 0 else ""
        if decimals is not None:
            val_str = f"{price:,.{decimals}f}"
        elif price >= 10000:
            val_str = f"{price:,.0f}"
        elif price >= 100:
            val_str = f"{price:,.1f}"
        else:
            val_str = f"{price:,.2f}"
        return {
            "label": label,
            "val": val_str,
            "chg": f"{sign}{chg_pct:.2f}%",
            "up": chg_pct >= 0,
        }
    except Exception as exc:
        print(f"[warn] Quote {symbol} failed: {exc}")
        return {"label": label, "val": "--", "chg": "--", "up": True}


def parse_google_desc(desc_html: str):
    """Extract clean related headlines / snippets from Google News RSS HTML description."""
    if not desc_html:
        return "<p>此新聞來自 Google 新聞精選焦點，暫無額外摘要內容。</p>"
    # Extract <a> text and <font> source pairs from Google News list items
    links = re.findall(r"<a[^>]*>(.*?)</a>(?:&nbsp;&nbsp;<font[^>]*>(.*?)</font>)?", desc_html, flags=re.S)
    clean_items = []
    seen = set()
    for title_raw, src_raw in links:
        t = html.unescape(re.sub(r"<[^>]+>", "", title_raw)).strip()
        s = html.unescape(re.sub(r"<[^>]+>", "", src_raw or "")).strip()
        if t and t not in seen:
            seen.add(t)
            clean_items.append((t, s))
    if not clean_items:
        plain = html.unescape(re.sub(r"<[^>]+>", " ", desc_html))
        plain = re.sub(r"\s+", " ", plain).strip()
        return f"<p>{html.escape(plain)}</p>" if plain else "<p>暫無摘要內容。</p>"

    out = [f"<p>{html.escape(clean_items[0][0])}</p>"]
    if len(clean_items) > 1:
        out.append('<div class="related-title">相關報道與不同媒體角度</div>')
        for t, s in clean_items[1:6]:
            src_txt = f" ({html.escape(s)})" if s else ""
            out.append(f'<div class="related-item">{html.escape(t)}{src_txt}</div>')
    return "".join(out)


def get_google_news_hk(limit: int = 4):
    try:
        raw = fetch_url(GOOGLE_NEWS_HK_RSS)
        root = ET.fromstring(raw)
        items = []
        for item in root.findall(".//item"):
            t = item.findtext("title")
            if not t:
                continue
            t = re.sub(r"\s+", " ", t).strip()
            src = "Google 新聞"
            if " - " in t:
                headline, src = t.rsplit(" - ", 1)
                headline, src = headline.strip(), src.strip()
            else:
                headline = t
            if any(bad in src.upper() for bad in ("RTHK", "香港電台")):
                continue
            desc = item.findtext("description") or ""
            pub = format_pub_date(item.findtext("pubDate") or "")
            items.append({
                "category": "香港新聞",
                "headline": headline,
                "src": src,
                "pub": pub,
                "body_html": parse_google_desc(desc),
            })
            if len(items) >= limit:
                break
        return items or [{"category": "香港新聞", "headline": "暫無新聞更新", "src": "Google 新聞", "pub": "", "body_html": "<p>暫無內容</p>"}]
    except Exception as exc:
        print(f"[warn] Google News HK RSS failed: {exc}")
        return [{"category": "香港新聞", "headline": "無法連線取得香港新聞", "src": "離線", "pub": "", "body_html": "<p>無法連線取得香港新聞</p>"}]


def get_world_news(limit: int = 4):
    try:
        raw = fetch_url(WORLD_NEWS_RSS)
        root = ET.fromstring(raw)
        items = []
        for item in root.findall(".//item"):
            t = item.findtext("title")
            if not t:
                continue
            headline = re.sub(r"\s+", " ", t).strip()
            desc = item.findtext("description") or ""
            desc_plain = html.unescape(re.sub(r"<[^>]+>", " ", desc))
            desc_plain = re.sub(r"\s+", " ", desc_plain).strip()
            paras = [p.strip() for p in re.split(r"(?<=。)\s*", desc_plain) if p.strip()]
            if len(paras) >= 2:
                # Group into readable 2-sentence paragraphs
                grouped = []
                for i in range(0, len(paras), 2):
                    grouped.append("".join(paras[i:i + 2]))
                body_html = "".join(f"<p>{html.escape(g)}</p>" for g in grouped[:4])
            else:
                body_html = f"<p>{html.escape(desc_plain or headline)}</p>"
            pub = format_pub_date(item.findtext("pubDate") or "")
            items.append({
                "category": "國際新聞",
                "headline": headline,
                "src": "國際快訊",
                "pub": pub,
                "body_html": body_html,
            })
            if len(items) >= limit:
                break
        return items or [{"category": "國際新聞", "headline": "暫無新聞更新", "src": "國際快訊", "pub": "", "body_html": "<p>暫無內容</p>"}]
    except Exception as exc:
        print(f"[warn] World News RSS failed: {exc}")
        return [{"category": "國際新聞", "headline": "無法連線取得國際新聞", "src": "離線", "pub": "", "body_html": "<p>無法連線取得國際新聞</p>"}]


def get_kindle_live_state():
    ssh_cmd = [
        "ssh",
        "-o", "StrictHostKeyChecking=no",
        "-o", "ConnectTimeout=5",
        "-o", "HostKeyAlgorithms=+ssh-rsa",
        "-o", "PubkeyAcceptedAlgorithms=+ssh-rsa",
    ]
    if KEY_PATH.exists():
        ssh_cmd += ["-i", str(KEY_PATH)]
    remote = (
        "BAT=$(gasgauge-info -s 2>/dev/null | tr -d '\\r\\n'); "
        "BOOK=$(ls -t /mnt/us/documents/*.mbp 2>/dev/null | head -n 1); "
        "echo \"BAT=$BAT\"; echo \"BOOK=$BOOK\""
    )
    try:
        res = subprocess.run(
            ssh_cmd + [f"root@{KINDLE_IP}", remote],
            capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=10
        )
        bat, book_path = "70%", ""
        for line in res.stdout.splitlines():
            if line.startswith("BAT="):
                v = line.split("=", 1)[1].strip()
                if v:
                    bat = v
            elif line.startswith("BOOK="):
                book_path = line.split("=", 1)[1].strip()

        book_name, book_meta = "Kindle 原生書庫", "按 Vol / Q 繼續閱讀"
        if book_path:
            base = os.path.basename(book_path)
            clean = re.sub(r"-asin_.*", "", base)
            clean = re.sub(r"\.mbp$", "", clean, flags=re.IGNORECASE).replace("_", " ").strip()
            if clean:
                book_name, book_meta = clean, "Kindle 最近閱讀紀錄"
            else:
                book_name, book_meta = "個人傳送書籍 (PDOC)", "按 Vol / Q 回到目前書頁"
        return bat, f"Wi-Fi {KINDLE_IP}", book_name, book_meta
    except Exception as exc:
        print(f"[warn] Kindle SSH telemetry failed: {exc}")
        return "--%", f"Wi-Fi {KINDLE_IP}", "Kindle 原生書庫", "按 Vol / Q 返回閱讀"


def find_browser():
    candidates = [
        shutil.which("google-chrome"),
        shutil.which("chromium"),
        shutil.which("chromium-browser"),
        r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
        r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
        r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    ]
    for c in candidates:
        if c and os.path.exists(c):
            return c
    raise RuntimeError("No Chromium/Chrome/Edge browser found.")


def render_one(args):
    browser, html_path, png_path, profile_dir = args
    png_path.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        browser,
        "--headless",
        "--no-sandbox",
        "--disable-dev-shm-usage",
        "--disable-gpu",
        "--disable-extensions",
        "--disable-background-networking",
        "--hide-scrollbars",
        "--force-device-scale-factor=1",
        "--window-size=600,800",
        "--virtual-time-budget=1500",
        f"--user-data-dir={profile_dir.resolve()}",
        f"--screenshot={png_path.resolve()}",
        html_path.resolve().as_uri(),
    ]
    last_err = None
    for attempt in range(1, 3):
        if attempt > 1:
            shutil.rmtree(profile_dir, ignore_errors=True)
        profile_dir.mkdir(parents=True, exist_ok=True)
        try:
            res = subprocess.run(
                cmd,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=60,
            )
            if png_path.exists() and png_path.stat().st_size >= 1000:
                return png_path
            last_err = RuntimeError(f"Screenshot failed for {png_path.name}: {res.stderr}")
        except subprocess.TimeoutExpired as exc:
            last_err = exc
        if attempt < 2:
            print(f"[warn] Render {png_path.name} failed on attempt {attempt} ({last_err}); retrying...")
    raise last_err


def render_quote_cards(quotes):
    out = []
    for q in quotes:
        cls = "idx-up" if q["up"] else "idx-down"
        out.append(
            f'<div class="idx-box">'
            f'<div class="idx-name">{html.escape(q["label"])}</div>'
            f'<div class="idx-val">{html.escape(q["val"])}</div>'
            f'<div class="idx-chg {cls}">{html.escape(q["chg"])}</div>'
            f'</div>'
        )
    return "".join(out)


def render_news_list(items, keys):
    out = []
    for item, key in zip(items, keys):
        src_badge = f'<span class="news-src">{html.escape(item["src"])}</span>' if item.get("src") else ""
        out.append(
            f'<li class="news-item">'
            f'<span class="key-badge">{key}</span>'
            f'<div class="news-body">{html.escape(item["headline"])}{src_badge}</div>'
            f'</li>'
        )
    return "".join(out)


def push_bundle_to_kindle(tar_path: Path):
    ssh_cmd = [
        "ssh",
        "-o", "StrictHostKeyChecking=no",
        "-o", "HostKeyAlgorithms=+ssh-rsa",
        "-o", "PubkeyAcceptedAlgorithms=+ssh-rsa",
    ]
    if KEY_PATH.exists():
        ssh_cmd += ["-i", str(KEY_PATH)]
    raw = tar_path.read_bytes()
    res = subprocess.run(
        ssh_cmd + [f"root@{KINDLE_IP}", "tar -xf - -C /mnt/us/modern_os"],
        input=raw, capture_output=True, timeout=25
    )
    if res.returncode != 0:
        raise RuntimeError(f"Failed pushing bundle: {res.stderr.decode(errors='replace')}")


def main():
    parser = argparse.ArgumentParser(description="Build Kindle 3 Interactive Dashboard Bundle (v1.3)")
    parser.add_argument("--cloud", action="store_true", help="Cloud mode (skip Kindle LAN SSH)")
    parser.add_argument("--no-push", action="store_true", help="Skip pushing bundle to Kindle")
    parser.add_argument("--out", default=str(DEFAULT_OUTPUT_PNG), help="Primary dashboard.png output path")
    parser.add_argument("--bundle", default=str(DEFAULT_BUNDLE_TAR), help="Tar bundle output path")
    args = parser.parse_args()

    now = datetime.now(HKT)
    weekdays = ["一", "二", "三", "四", "五", "六", "日"]
    date_str = f"{now.strftime('%Y/%m/%d')} (週{weekdays[now.weekday()]})"
    time_str = now.strftime("%H:%M")

    print("Fetching live weather, markets, FX/stocks, 9-day forecast, and news...")
    weather = get_hko_weather()
    forecast = get_hko_forecast(days=4)

    indices = [
        get_quote("^HSI", "恒生指數"),
        get_quote("^IXIC", "NASDAQ"),
        get_quote("^GSPC", "S&P 500"),
        get_quote("^DJI", "DOW JONES"),
    ]
    fx_quotes = [
        get_quote("HKD=X", "USD/HKD", decimals=4),
        get_quote("JPY=X", "USD/JPY", decimals=2),
        get_quote("EURUSD=X", "EUR/USD", decimals=4),
        get_quote("GBPUSD=X", "GBP/USD", decimals=4),
        get_quote("GC=F", "黃金 GOLD", decimals=0),
        get_quote("BTC-USD", "比特幣 BTC", decimals=0),
    ]
    stock_quotes = [
        get_quote("0700.HK", "騰訊 0700", decimals=1),
        get_quote("9988.HK", "阿里 9988", decimals=1),
        get_quote("NVDA", "NVDA", decimals=1),
        get_quote("AAPL", "AAPL", decimals=1),
    ]

    hk_news = get_google_news_hk(limit=4)
    world_news = get_world_news(limit=4)

    if args.cloud:
        bat_str, bat_num, status_tag = "雲端同步", 100, "GitHub Actions"
        book_title, book_meta = "Kindle 原生書庫", "按 Vol / Q 回到目前書頁"
    else:
        bat_str, status_tag, book_title, book_meta = get_kindle_live_state()
        bat_num_m = re.search(r"(\d+)", bat_str)
        bat_num = min(100, max(5, int(bat_num_m.group(1)))) if bat_num_m else 50

    WORK_DIR.mkdir(parents=True, exist_ok=True)
    common = {
        "{{DATE_STR}}": date_str,
        "{{TIME_STR}}": time_str,
        "{{BAT_STR}}": bat_str,
        "{{BAT_NUM}}": str(bat_num),
        "{{STATUS_TAG}}": status_tag,
        "{{UPDATED_AT}}": time_str,
    }

    # 1. Render HTML for Page 1
    p1_html = TPL_P1.read_text(encoding="utf-8")
    p1_map = {
        **common,
        "{{WEATHER_STATION}}": weather["station"],
        "{{TEMP_C}}": weather["temp"],
        "{{WEATHER_DESC}}": weather["desc"],
        "{{HUMIDITY}}": weather["humidity"],
        "{{RAIN_MM}}": weather["rain"],
        "{{CURRENT_BOOK}}": html.escape(book_title),
        "{{BOOK_META}}": html.escape(book_meta),
        "{{MARKET_CARDS}}": render_quote_cards(indices),
        "{{HK_NEWS_ITEMS}}": render_news_list(hk_news, ["A", "B", "C", "D"]),
        "{{WORLD_NEWS_ITEMS}}": render_news_list(world_news, ["E", "F", "G", "H"]),
    }
    for k, v in p1_map.items():
        p1_html = p1_html.replace(k, v)
    (WORK_DIR / "p1.html").write_text(p1_html, encoding="utf-8")

    # 2. Render HTML for Page 2
    p2_html = TPL_P2.read_text(encoding="utf-8")
    forecast_html = "".join(
        f'<div class="f-row">'
        f'<div class="f-date">{html.escape(r["date"])}</div>'
        f'<div class="f-temp">{html.escape(r["temp"])}</div>'
        f'<div class="f-desc">{html.escape(r["desc"])}</div>'
        f'</div>'
        for r in forecast
    )
    p2_map = {
        **common,
        "{{FX_CARDS}}": render_quote_cards(fx_quotes),
        "{{STOCK_CARDS}}": render_quote_cards(stock_quotes),
        "{{FORECAST_ROWS}}": forecast_html,
    }
    for k, v in p2_map.items():
        p2_html = p2_html.replace(k, v)
    (WORK_DIR / "p2.html").write_text(p2_html, encoding="utf-8")

    # 3. Render HTML for Articles A-H
    art_tpl = TPL_ART.read_text(encoding="utf-8")
    all_articles = hk_news + world_news
    letters = ["A", "B", "C", "D", "E", "F", "G", "H"]
    tasks = []
    browser = find_browser()

    p1_png = Path(args.out)
    p2_png = WORK_DIR / "page2.png"
    tasks.append((browser, WORK_DIR / "p1.html", p1_png, WORK_DIR / "prof_p1"))
    tasks.append((browser, WORK_DIR / "p2.html", p2_png, WORK_DIR / "prof_p2"))

    art_pngs = []
    for idx, (art, letter) in enumerate(zip(all_articles, letters), start=1):
        ah = art_tpl
        amap = {
            "{{KEY_LETTER}}": letter,
            "{{CATEGORY}}": html.escape(art["category"]),
            "{{PUB_TIME}}": html.escape(art["pub"]),
            "{{HEADLINE}}": html.escape(art["headline"]),
            "{{SOURCE_NAME}}": html.escape(art["src"]),
            "{{IDX_NUM}}": str(idx),
            "{{ARTICLE_BODY}}": art["body_html"],
            "{{UPDATED_AT}}": time_str,
        }
        for k, v in amap.items():
            ah = ah.replace(k, v)
        ah_path = WORK_DIR / f"article_{letter.lower()}.html"
        ap_path = WORK_DIR / f"article_{letter.lower()}.png"
        ah_path.write_text(ah, encoding="utf-8")
        art_pngs.append(ap_path)
        tasks.append((browser, ah_path, ap_path, WORK_DIR / f"prof_{letter.lower()}"))

    print(f"Rendering {len(tasks)} PNG pages in parallel...")
    with ThreadPoolExecutor(max_workers=2) as pool:
        list(pool.map(render_one, tasks))

    # Pack into single uncompressed tar bundle for instant Kindle extraction
    bundle_path = Path(args.bundle)
    bundle_path.parent.mkdir(parents=True, exist_ok=True)
    with tarfile.open(bundle_path, "w") as tf:
        tf.add(p1_png, arcname="dashboard.png")
        tf.add(p2_png, arcname="page2.png")
        for ap in art_pngs:
            tf.add(ap, arcname=ap.name)

    print(f"Built bundle {bundle_path} ({bundle_path.stat().st_size} bytes, {2 + len(art_pngs)} PNGs)")

    if not args.no_push and not args.cloud:
        push_bundle_to_kindle(bundle_path)
        print("PUSH_BUNDLE_OK")


if __name__ == "__main__":
    main()
