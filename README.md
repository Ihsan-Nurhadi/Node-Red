# Node-RED VPS Deployment (Docker Compose)

Setup Node-RED menggunakan Docker Compose + Nginx reverse proxy untuk VPS:
- **IP VPS**: `110.232.92.134`
- **Port**: `3024` (container `1880`)
- **Domain**: `dev.nayakacloud.com`

## Isi Repository

- `docker-compose.yml` — Konfigurasi container Node-RED (`Asia/Jakarta`, volume `./data`)
- `nginx/dev.nayakacloud.com.conf` — Reverse proxy Nginx dengan dukungan WebSocket
- `install-nodered.sh` — Alternatif instalasi langsung tanpa Docker (Ubuntu/Debian)
- `.gitignore` — Mencegah folder `data/`, kredensial, dan file sensitif ikut ter-push

---

## 1. Push ke GitHub (dari komputer lokal)

Buat repository baru di GitHub (disarankan **Private**), lalu jalankan:

```bash
git init
git add .
git commit -m "Initial Node-RED Docker Compose setup"
git branch -M main
git remote add origin https://github.com/<USERNAME>/<REPO_NAME>.git
git push -u origin main
```

---

## 2. Clone & Jalankan di VPS (`110.232.92.134`)

SSH ke VPS, lalu jalankan:

```bash
git clone https://github.com/<USERNAME>/<REPO_NAME>.git node-red
cd node-red
mkdir -p data
sudo chown -R 1000:1000 data
docker compose up -d
```

Cek status & log:

```bash
docker compose ps
docker compose logs -f node-red
```

Akses awal: `http://110.232.92.134:3024`

> **Tips repo Private:** Gunakan Personal Access Token (PAT) saat `git clone`, atau setup Deploy Key (SSH) di GitHub.

---

## 3. Konfigurasi Nginx + SSL (`dev.nayakacloud.com`)

Pastikan DNS A record `dev.nayakacloud.com` sudah mengarah ke `110.232.92.134`, lalu:

```bash
sudo cp nginx/dev.nayakacloud.com.conf /etc/nginx/sites-available/dev.nayakacloud.com
sudo ln -s /etc/nginx/sites-available/dev.nayakacloud.com /etc/nginx/sites-enabled/
sudo nginx -t
sudo systemctl reload nginx
sudo certbot --nginx -d dev.nayakacloud.com
```

Setelah aktif, akses melalui `https://dev.nayakacloud.com`.

---

## 4. Amankan Editor Node-RED

1. Generate hash password:
   ```bash
   docker exec -it node-red node-red admin hash-pw
   ```
2. Edit `./data/settings.js`, uncomment bagian `adminAuth`, dan masukkan hash password.
3. Restart container:
   ```bash
   docker compose restart node-red
   ```

*(Opsional)* Setelah HTTPS aktif, ubah mapping port di `docker-compose.yml` dari `"3024:1880"` menjadi `"127.0.0.1:3024:1880"` lalu jalankan `docker compose up -d`.

---

## 5. Update dari GitHub di VPS

Setiap ada perubahan konfigurasi yang sudah di-push ke GitHub:

```bash
cd ~/node-red
git pull origin main
docker compose up -d
```
