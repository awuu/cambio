# Cambio na serwerze

1. Skopiuj na serwer `server.js`, folder `web` oraz `Dockerfile` i `compose.yml`.
2. Obok utwórz plik `.env`:

```
CAMBIO_HOST=panel.twojadomena.pl     # adres, pod którym otwierasz panel (z portem, jeśli jest)
KONTA_DATA=/data
CAMBIO_KEY=dlugi-losowy-klucz        # wpisujesz go w aplikacji: Ustawienia, Panel na telefon, Klucz
CAMBIO_CODE=inny-losowy-kod          # tym kodem otwierasz panel w telefonie
```

   Z Tailscale zamiast klucza i kodu wystarczy `CAMBIO_OWNER=` z loginem właściciela (nagłówek dodaje `tailscale serve`).
3. `mkdir data && chown 1000:1000 data && docker compose up -d --build`
4. Ustaw przed panelem HTTPS (Tailscale, Caddy, nginx) do `127.0.0.1:8377`. Bez HTTPS iPhone nie pozwoli na powiadomienia.
