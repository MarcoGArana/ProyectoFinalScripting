# Fase 3 — Notificación (Python)
# Lee fase2_reporte.json y envía alerta por Telegram

import json
import sys
import requests
from pathlib import Path

# --- CONFIGURACIÓN ---
API_KEY = "######"
CHAT_ID = "######"

SCRIPT_DIR = Path(__file__).parent
JSON_FILE = SCRIPT_DIR / "fase2_reporte.json"

# --- MAPA DE EMOJIS ---
STATUS_EMOJI = {
    "NORMAL": "🟢",
    "WARNING": "🟡",
    "CRITICAL": "🔴"
}

ALERT_LABEL = {
    "NORMAL": "Informativo",
    "WARNING": "Advertencia",
    "CRITICAL": "Crítico"
}

METRIC_LABEL = {
    "cpu": "CPU",
    "ram": "RAM",
    "disk": "Disco",
    "logs": "Logs"
}


def load_report(path):
    """Carga el reporte JSON de la Fase 2"""
    if not path.exists():
        print(f"Error: No se encontró {path}")
        sys.exit(1)

    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def format_metric(name, data):
    """Formatea en base a cada metrica del reporte para el mensaje"""
    emoji = STATUS_EMOJI.get(data.get("status", "NORMAL"), "⚪")
    label = METRIC_LABEL.get(name, name)

    if name == "cpu":
        value = data.get("value", 0)
        return f"{label}: {value}% {emoji}"

    elif name == "ram":
        percent = data.get("used_percent", 0)
        used = data.get("used", 0)
        total = data.get("total", 0)
        return f"{label}: {percent}% ({used:.0f}/{total:.0f} MiB) {emoji}"

    elif name == "disk":
        percent = data.get("used_percent", 0)
        used = data.get("used", "?")
        size = data.get("size", "?")
        return f"{label}: {percent}% ({used}/{size}) {emoji}"

    elif name == "logs":
        total = data.get("total", 0)
        critical = data.get("critical", 0)
        warning = data.get("warning", 0)
        return f"{label}: {total:.0f} eventos (CRIT: {critical}, WARN: {warning}) {emoji}"

    return f"{label}: {data} {emoji}"


def build_message(report):
    """Construye el mensaje de alerta"""
    overall = report.get("overall_status", "UNKNOWN")
    timestamp = report.get("timestamp", "N/A")
    emoji = STATUS_EMOJI.get(overall, "⚪")
    label = ALERT_LABEL.get(overall, "Desconocido")

    lines = [
        f"{emoji} {label.upper()} - {timestamp}",
        "━" * 12
    ]

    metrics = report.get("metrics", {})
    for name in ["cpu", "ram", "disk", "logs"]:
        if name in metrics:
            lines.append(format_metric(name, metrics[name]))

    lines.append("━" * 30)

    return "\n".join(lines)


def send_telegram(message):
    """Envía el mensaje por Telegram"""
    if not API_KEY or not CHAT_ID:
        print("Error: API_KEY y CHAT_ID deben estar configurados")
        print("Mensaje que se enviaría:")
        print(message)
        return False

    url = f"https://api.telegram.org/bot{API_KEY}/sendMessage"
    payload = {
        "chat_id": CHAT_ID,
        "text": message,
        "parse_mode"  : "HTML"
    }

    try:
        response = requests.post(url, json=payload, timeout=10)
        response.raise_for_status()
        print("Alerta enviada exitosamente")
        return True
    except requests.exceptions.RequestException as e:
        print(f"Error al enviar: {e}")
        return False


def main():
    report = load_report(JSON_FILE)
    message = build_message(report)
    send_telegram(message)


if __name__ == "__main__":
    main()
