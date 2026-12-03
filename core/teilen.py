#!/usr/bin/python3 -I
"""teilen.py – das Setup im Heimnetz anbieten (./setup teilen). Läuft im Vordergrund, bis Strg+C
oder höchstens 30 Minuten; danach ist nichts mehr offen.

  teilen.py <installer-datei> <ip> <port> <code>

Ausgeliefert wird nur die Installer-Datei unter http://<ip>:<port>/<code> – jede andere Adresse
bekommt 404. Der zufällige Code verhindert, dass Fremde im Netz das Setup zufällig finden.
"""
import http.server
import os
import sys
import threading

DAUER = int(os.environ.get("KI_TEILEN_MINUTEN", "30")) * 60


def main() -> None:
    datei, ip, port, code = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4]
    with open(datei, "rb") as f:
        inhalt = f.read()
    pfade = {f"/{code}", f"/{code}/", f"/{code}/ki-setup.sh"}

    class Anfrage(http.server.BaseHTTPRequestHandler):
        def do_GET(self) -> None:  # noqa: N802 (Name von http.server vorgegeben)
            if self.path not in pfade:
                self.send_error(404)
                return
            self.send_response(200)
            self.send_header("Content-Type", "text/x-shellscript; charset=utf-8")
            self.send_header("Content-Length", str(len(inhalt)))
            self.end_headers()
            self.wfile.write(inhalt)
            print(f"  › {self.client_address[0]} hat das Setup geholt", flush=True)

        def log_message(self, *args) -> None:
            pass

    server = None
    for p in range(port, port + 10):
        try:
            server = http.server.ThreadingHTTPServer(("0.0.0.0", p), Anfrage)
            port = p
            break
        except OSError:
            continue
    if server is None:
        sys.exit(f"Kein freier Port zwischen {port} und {port + 9}.")
    adresse = f"http://{ip}:{port}/{code}"
    print(f"\nDas Setup wird im Heimnetz angeboten – bis Strg+C, höchstens {DAUER // 60} Minuten.\n")
    print("Anderer Rechner mit frischem Ubuntu Server – als normaler Benutzer eingeben:")
    print(f"    curl -fsSL {adresse} | bash\n")
    print("Schon eingerichteter Rechner – Neuerungen holen:")
    print(f"    ki update {adresse}\n", flush=True)
    threading.Timer(DAUER, server.shutdown).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
    print("Angebot beendet.")
    os._exit(0)


if __name__ == "__main__":
    main()
