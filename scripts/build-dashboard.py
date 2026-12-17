#!/usr/bin/env python3
"""
Kindle 3 Modern Dashboard Builder (v1.0)
Fetches live HKO Weather (Kwai Chung), 4 Market Indices (Nasdaq, S&P 500, Dow, HSI),
RTHK HK & World News, and Kindle 3 live battery + currently reading book,
renders dashboard/template.html -> 600x800 PNG via headless Edge, and pushes to Kindle 3.
"""

import html
import json
import os
import re
import subprocess
import sys
import urllib.request
import xml.etree.ElementTree as ET
from datetime import datetime
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
TEMPLATE_PATH = REPO_ROOT / "dashboard" / "template.html"
RENDERED_HTML = REPO_ROOT / "dashboard" / "rendered.html"
OUTPUT_PNG = REPO_ROOT / "dashboard" / "dashboard.png"
KEY_PATH = REPO_ROOT / ".keys" / "kindle_rsa"
KINDLE_IP = os.environ.get("KINDLE_IP", "192.168.1.122")

UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"


def fetch_url(url: str, timeout: int = 8) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read()


def get_hko_weather():
    """Fetch live Hong Kong Observatory weather for Kwai Chung / Tsuen Wan / Tsing Yi."""
    url = "https://data.weather.gov.hk/weatherAPI/opendata/weather.php?dataType=rhrread&lang=tc"
    try:
        data = json.loads(fetch_url(url).decode("utf-8"))
        temps = data.get("temperature", {}).get("data", [])
        station = "香港天文台"
        temp_val = "--"
        # Priority order closest to Kwai Chung
        preferred = ["青衣", "荃灣可觀", "荃灣城門谷", "深水埗", "香港天文台"]
        temp_map = {item.get("place", ""): item.get("value", "--") for item in temps}
        for p in preferred:
            if p in temp_map:
                station = p
                temp_val = str(temp_map[p])
                break

        hum_list = data.get("humidity", {}).get("data", [])
        humidity = str(hum_list[0].get("value", "--")) if hum_list else "--"

        rain_list = data.get("rainfall", {}).get("data", [])
        rain_str = "0 mm"
        for r in rain_list:
            if r.get("place") in ("葵青", "荃灣"):
                mx = r.get("max", 0)
                rain_str = f"{mx} mm"
                break

        # Map icon code to concise Traditional Chinese label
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
        desc = icon_map.get(code, "多雲")
        return {
            "station": station,
            "temp": temp_val,
            "humidity": humidity,
            "rain": rain_str,
            "desc": desc,
        }
    except Exception as exc:
        print(f"[warn] HKO weather failed: {exc}")
        return {"station": "葵青", "temp": "--", "humidity": "--", "rain": "--", "desc": "離線"}


def get_index_quote(symbol: str, label: str):
    """Fetch index price and daily % change from Yahoo Finance v8 chart API."""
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
        return {
            "label": label,
            "val": f"{price:,.0f}" if price >= 10000 else f"{price:,.1f}",
            "chg": f"{sign}{chg_pct:.2f}%",
            "up": chg_pct >= 0,
        }
    except Exception as exc:
        print(f"[warn] Quote {symbol} failed: {exc}")
        return {"label": label, "val": "--", "chg": "--", "up": True}


def get_rss_headlines(url: str, limit: int = 4):
    """Fetch top Traditional Chinese headlines from RTHK RSS."""
    try:
        raw = fetch_url(url)
        root = ET.fromstring(raw)
        titles = []
        for item in root.findall(".//item"):
            t = item.findtext("title")
            if t:
                t = re.sub(r"\s+", " ", t).strip()
                titles.append(t)
            if len(titles) >= limit:
                break
        return titles or ["暫無新聞更新"]
    except Exception as exc:
        print(f"[warn] RSS {url} failed: {exc}")
        return ["無法連線取得新聞"]


def get_kindle_live_state():
    """Query live battery % and most recently read book from Kindle 3 via SSH."""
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
        bat = "70%"
        book_path = ""
        for line in res.stdout.splitlines():
            if line.startswith("BAT="):
                v = line.split("=", 1)[1].strip()
                if v:
                    bat = v
            elif line.startswith("BOOK="):
                book_path = line.split("=", 1)[1].strip()

        book_name = "Kindle 原生書庫"
        book_meta = "按 Vol / Q 繼續閱讀"
        if book_path:
            base = os.path.basename(book_path)
            clean = re.sub(r"-asin_.*", "", base)
            clean = re.sub(r"\.mbp$", "", clean, flags=re.IGNORECASE).replace("_", " ").strip()
            if clean:
                book_name = clean
                book_meta = "Kindle 最近閱讀紀錄"
            else:
                book_name = "個人傳送書籍 (PDOC)"
                book_meta = "按 Vol / Q 回到目前書頁"
        return bat, book_name, book_meta
    except Exception as exc:
        print(f"[warn] Kindle SSH telemetry failed: {exc}")
        return "--%", "Kindle 原生書庫", "按 Vol / Q 返回閱讀"


def render_png(html_path: Path, png_path: Path):
    """Render 600x800 PNG using Windows built-in Microsoft Edge headless."""
    edge_candidates = [
        r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
        r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
    ]
    edge = next((p for p in edge_candidates if os.path.exists(p)), None)
    if not edge:
        raise RuntimeError("Microsoft Edge not found on this machine.")

    file_url = html_path.resolve().as_uri()
    profile_dir = REPO_ROOT / "dashboard" / ".edge_tmp"
    profile_dir.mkdir(parents=True, exist_ok=True)
    cmd = [
        edge,
        "--headless",
        "--no-sandbox",
        "--disable-gpu",
        "--disable-extensions",
        "--disable-background-networking",
        "--hide-scrollbars",
        "--force-device-scale-factor=1",
        "--window-size=600,800",
        "--virtual-time-budget=2000",
        f"--user-data-dir={profile_dir.resolve()}",
        f"--screenshot={png_path.resolve()}",
        file_url,
    ]
    res = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=25)
    if not png_path.exists() or png_path.stat().st_size < 1000:
        raise RuntimeError(f"Edge screenshot failed: {res.stderr}")


def push_png_to_kindle(png_path: Path):
    """Push 600x800 PNG directly to /mnt/us/modern_os/dashboard.png via SSH."""
    ssh_cmd = [
        "ssh",
        "-o", "StrictHostKeyChecking=no",
        "-o", "HostKeyAlgorithms=+ssh-rsa",
        "-o", "PubkeyAcceptedAlgorithms=+ssh-rsa",
    ]
    if KEY_PATH.exists():
        ssh_cmd += ["-i", str(KEY_PATH)]
    raw = png_path.read_bytes()
    res = subprocess.run(
        ssh_cmd + [f"root@{KINDLE_IP}", "cat > /mnt/us/modern_os/dashboard.png"],
        input=raw, capture_output=True, timeout=15
    )
    if res.returncode != 0:
        raise RuntimeError(f"Failed pushing PNG: {res.stderr.decode(errors='replace')}")


def main():
    now = datetime.now()
    weekdays = ["一", "二", "三", "四", "五", "六", "日"]
    date_str = f"{now.strftime('%Y/%m/%d')} (週{weekdays[now.weekday()]})"
    time_str = now.strftime("%H:%M")

    print("Fetching live HKO weather, 4 market indices, RTHK news, and Kindle telemetry...")
    weather = get_hko_weather()
    indices = [
        get_index_quote("^HSI", "恒生指數"),
        get_index_quote("^IXIC", "NASDAQ"),
        get_index_quote("^GSPC", "S&P 500"),
        get_index_quote("^DJI", "DOW JONES"),
    ]
    hk_news = get_rss_headlines("https://rthk.hk/rthk/news/rss/c_expressnews_clocal.xml", limit=4)
    world_news = get_rss_headlines("https://rthk.hk/rthk/news/rss/c_expressnews_cinternational.xml", limit=4)
    bat_str, book_title, book_meta = get_kindle_live_state()

    bat_num_m = re.search(r"(\d+)", bat_str)
    bat_num = min(100, max(5, int(bat_num_m.group(1)))) if bat_num_m else 50

    market_html = ""
    for idx in indices:
        cls = "idx-up" if idx["up"] else "idx-down"
        market_html += (
            f'<div class="idx-box">'
            f'<div class="idx-name">{html.escape(idx["label"])}</div>'
            f'<div class="idx-val">{html.escape(idx["val"])}</div>'
            f'<div class="idx-chg {cls}">{html.escape(idx["chg"])}</div>'
            f'</div>'
        )

    hk_html = "".join(f'<li class="news-item">{html.escape(t)}</li>' for t in hk_news)
    world_html = "".join(f'<li class="news-item">{html.escape(t)}</li>' for t in world_news)

    tpl = TEMPLATE_PATH.read_text(encoding="utf-8")
    replacements = {
        "{{DATE_STR}}": date_str,
        "{{TIME_STR}}": time_str,
        "{{BAT_STR}}": bat_str,
        "{{BAT_NUM}}": str(bat_num),
        "{{KINDLE_IP}}": KINDLE_IP,
        "{{WEATHER_STATION}}": weather["station"],
        "{{TEMP_C}}": weather["temp"],
        "{{WEATHER_DESC}}": weather["desc"],
        "{{HUMIDITY}}": weather["humidity"],
        "{{RAIN_MM}}": weather["rain"],
        "{{CURRENT_BOOK}}": html.escape(book_title),
        "{{BOOK_META}}": html.escape(book_meta),
        "{{MARKET_CARDS}}": market_html,
        "{{HK_NEWS_ITEMS}}": hk_html,
        "{{WORLD_NEWS_ITEMS}}": world_html,
        "{{UPDATED_AT}}": time_str,
    }
    for k, v in replacements.items():
        tpl = tpl.replace(k, v)

    RENDERED_HTML.write_text(tpl, encoding="utf-8")
    render_png(RENDERED_HTML, OUTPUT_PNG)
    print(f"Rendered {OUTPUT_PNG} ({OUTPUT_PNG.stat().st_size} bytes)")

    if "--no-push" not in sys.argv:
        push_png_to_kindle(OUTPUT_PNG)
        print("PUSH_DASHBOARD_OK")


if __name__ == "__main__":
    main()
