# Cambio on a server

1. Copy `server.js`, the `web` folder, `Dockerfile` and `compose.yml` to the server.
2. Next to them create a `.env` file:

```
CAMBIO_HOST=panel.yourdomain.com     # the address you open the panel at (with the port, if any)
KONTA_DATA=/data
CAMBIO_KEY=long-random-key           # enter it in the app: Settings, Panel and phone, Key
CAMBIO_CODE=another-random-code      # opens the panel on your phone
```

   With Tailscale, `CAMBIO_OWNER=` with the owner's login is enough instead of the key and code (`tailscale serve` adds the header).
3. `mkdir data && chown 1000:1000 data && docker compose up -d --build`
4. Put HTTPS (Tailscale, Caddy, nginx) in front of the panel, pointing to `127.0.0.1:8377`. Without HTTPS an iPhone does not allow notifications.

---

# Cambio na serwerze (po polsku)

1. Skopiuj na serwer `server.js`, folder `web` oraz `Dockerfile` i `compose.yml`.
2. Obok utwórz plik `.env`:

```
CAMBIO_HOST=panel.twojadomena.pl     # adres, pod którym otwierasz panel (z portem, jeśli jest)
KONTA_DATA=/data
CAMBIO_KEY=dlugi-losowy-klucz        # wpisujesz go w aplikacji: Ustawienia, Panel i telefon, Klucz
CAMBIO_CODE=inny-losowy-kod          # tym kodem otwierasz panel w telefonie
```

   Z Tailscale zamiast klucza i kodu wystarczy `CAMBIO_OWNER=` z loginem właściciela (nagłówek dodaje `tailscale serve`).
3. `mkdir data && chown 1000:1000 data && docker compose up -d --build`
4. Ustaw przed panelem HTTPS (Tailscale, Caddy, nginx) do `127.0.0.1:8377`. Bez HTTPS iPhone nie pozwoli na powiadomienia.
