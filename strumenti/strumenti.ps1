# =====================================================================
#  STRUMENTI DEANGELISBUS - lavorare da qualsiasi PC + copia su USB
#  Progetti: app Orari (repo orari-deangelisbus, ramo main)
#            gestionale (repo deangelisbus-gestionale, ramo master)
#            Sassi in Bus (repo sassinbus, ramo main, C:\SASSINBUS): qui solo aggiorna/salva/copia, pubblica dal suo menu
#  Avvio: doppio clic su "DeAngelisBus-Strumenti.bat"
#  NB: testi senza accenti di proposito (compatibilita' PowerShell 5).
#  28/11/2026: voci 11-13 per le modifiche con un ramo (test, GitHub, chiusura).
#  28/11/2026: gestionale in <BASE>\gestionale (app nella cartella principale del repo); voce 10 per il passaggio.
#  21/11/2026: chiavi Supabase nuove. Nei .env serve la chiave PUBLISHABLE (sb_publishable_...):
#              se trova la vecchia chiave anon (eyJ...) la sostituisce chiedendola una volta sola.
# =====================================================================
$ErrorActionPreference = 'Continue'
# Le cartelle si ricavano dalla posizione di questo script: <BASE>\orari-deangelisbus\strumenti
# Sul PC:        C:\DEANGELISBUS\orari-deangelisbus\strumenti
# Su chiavetta:  X:\DEANGELISBUS-USB-v21\orari-deangelisbus\strumenti  (qualsiasi lettera)
$ORARI       = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$BASE        = Split-Path $ORARI -Parent
$DRIVE       = (Split-Path $ORARI -Qualifier)
# "chiavetta" = qualsiasi unita' diversa da quella di Windows (alcune chiavette grandi risultano come dischi fissi)
$SU_USB      = ($DRIVE -ne $env:SystemDrive)
$URL_ORARI   = 'https://github.com/buonleo1-maker/orari-deangelisbus.git'
$URL_GEST    = 'https://github.com/buonleo1-maker/deangelisbus-gestionale.git'
$PROGETTO_SB = 'hmdpaypyljdgoehztbvi'
$PAGES_ORARI = 'orari-deangelisbus'
$PAGES_GEST  = 'amministrazione-deangelisbus-v2'
$PAGES_AUTISTI = 'deangelisbussrl-app'   # app autisti: stessa versione del gestionale, ramo di produzione 'main'
$env:GIT_MERGE_AUTOEDIT = 'no'           # le unioni non aprono la finestra della descrizione
$BACKUP_DA_TENERE = 1                    # copie del database tenute su PC/chiavetta (online restano 30 giorni + una al mese)
# Progetto separato Sassi in Bus (Ridola Viaggi + Deangelisbus S.r.l.): ha il suo menu, qui viene solo aggiornato, salvato e copiato
# Sul PC: C:\SASSINBUS  -  sulla chiavetta: <chiavetta>\DEANGELISBUS-USB-v21\sassinbus
$SASSINBUS   = if ($SU_USB) { Join-Path $BASE 'sassinbus' } else { Join-Path $env:SystemDrive 'SASSINBUS' }
# Cartelle da copiare sulla chiavetta oltre ai progetti (chiave di firma Android e materiale del Play Store)
$EXTRA_USB   = @(@((Join-Path $env:SystemDrive 'DEANGELISBUS\CHIAVI'), 'CHIAVI'), @((Join-Path $env:SystemDrive 'DEANGELISBUS\PLAYSTORE'), 'PLAYSTORE'), @((Join-Path $env:SystemDrive 'DEANGELISBUS\BACKUP-DATABASE'), 'BACKUP-DATABASE'))
# 28/11/2026: il gestionale ha la app nella cartella principale del repo e si tiene in <BASE>\gestionale
# (prima: <BASE>\2-SORGENTE-APP\2-SORGENTE-APP\2-SORGENTE-APP). Il passaggio si fa una volta per PC con la voce 10.
$GEST_NUOVA  = Join-Path $BASE 'gestionale'

function Titolo($t) { Write-Host ''; Write-Host ('=' * 64) -ForegroundColor DarkCyan; Write-Host "  $t" -ForegroundColor Cyan; Write-Host ('=' * 64) -ForegroundColor DarkCyan }
function Ok($t)     { Write-Host "  [OK] $t" -ForegroundColor Green }
function Avviso($t) { Write-Host "  [!]  $t" -ForegroundColor Yellow }
function Errore($t) { Write-Host "  [X]  $t" -ForegroundColor Red }
function Chiedi($t) { return (Read-Host "  $t") }
function SiNo($t)   { $r = Read-Host "  $t (s/n)"; return ($r -match '^[sSyY]') }

# ---------- dove sono i progetti su questo PC ----------
function Trova-RepoGestionale {
  # Cerca il repository del gestionale sotto BASE (fino a 2 livelli), SALTANDO archivi, backup e copie vecchie.
  # La cartella nuova <BASE>\gestionale, se c'e', ha sempre la precedenza.
  if ((Test-Path "$GEST_NUOVA\.git") -and (Test-Path "$GEST_NUOVA\src\components\AdminShell.tsx")) { return $GEST_NUOVA }
  $escludi = '(?i)archivio|backup|bkp|old|copia|vecchi|solo-pagine|node_modules|usb-v21|dist'
  $cand = @()
  $cand += Get-ChildItem $BASE -Directory -Force -ErrorAction SilentlyContinue |
           Where-Object { $_.Name -ne 'orari-deangelisbus' -and $_.Name -notmatch $escludi }
  $cand += $cand | ForEach-Object { Get-ChildItem $_.FullName -Directory -Force -ErrorAction SilentlyContinue |
           Where-Object { $_.Name -notmatch $escludi } }
  foreach ($c in $cand) {
    $d = $c.FullName
    if (-not (Test-Path (Join-Path $d '.git'))) { continue }
    $url = (git -C $d remote get-url origin 2>$null)
    if ($url -notmatch 'deangelisbus-gestionale') { continue }
    # deve contenere davvero l'app (in radice o nella sottocartella 2-SORGENTE-APP)
    if ((Test-Path "$d\2-SORGENTE-APP\src\components\AdminShell.tsx") -or (Test-Path "$d\src\components\AdminShell.tsx")) { return $d }
  }
  return $null
}
function Trova-AppGestionale($repo) {
  if (-not $repo) { return $null }
  $sotto = "$repo\2-SORGENTE-APP"
  $a = Test-Path "$sotto\src\components\AdminShell.tsx"
  $b = Test-Path "$repo\src\components\AdminShell.tsx"
  if ($a -and $b) {
    Avviso "Trovate DUE copie del gestionale:"
    Write-Host "     1) $sotto"
    Write-Host "     2) $repo"
    $s = Chiedi "Quale uso? (1 = quella su GitHub, consigliata)"
    if ($s -eq '2') { return $repo } else { return $sotto }
  }
  if ($a) { return $sotto }
  if ($b) { return $repo }
  return $null
}
function Stato-Postazione {
  $script:REPO_GEST = Trova-RepoGestionale
  $script:APP_GEST  = Trova-AppGestionale $script:REPO_GEST
}

# ---------- controlli ----------
function Controlla-Programmi {
  $ok = $true
  if (Get-Command git -ErrorAction SilentlyContinue) { Ok ("Git: " + (git --version)) } else { Errore "Git non installato: scaricalo da https://git-scm.com"; $ok = $false }
  if (Get-Command node -ErrorAction SilentlyContinue) { Ok ("Node.js: " + (node --version)) } else { Errore "Node.js non installato: scarica la versione LTS da https://nodejs.org"; $ok = $false }
  return $ok
}
$script:CHIAVE_PUB = $null   # chiave publishable chiesta in questa sessione (riusata per tutti i progetti)
function Chiedi-ChiavePublishable {
  if ($script:CHIAVE_PUB) { return $script:CHIAVE_PUB }
  Write-Host "  Serve la chiave PUBLISHABLE di Supabase (Settings > API Keys > Publishable key, inizia con sb_publishable_)." -ForegroundColor White
  for ($i = 0; $i -lt 3; $i++) {
    $k = (Chiedi "Incolla qui la chiave publishable").Trim()
    if ($k -match '^sb_publishable_[A-Za-z0-9_-]+$') { $script:CHIAVE_PUB = $k; return $k }
    Errore "Non e' una chiave publishable (deve iniziare con sb_publishable_). Non usare la secret!"
  }
  return $null
}
function File-Env($cartella) {
  return @('.env', '.env.local', '.env.production') | ForEach-Object { Join-Path $cartella $_ } | Where-Object { Test-Path $_ }
}
function Migra-ChiaveEnv($cartella, $nome) {
  # sostituisce SOLO il valore di VITE_SUPABASE_ANON_KEY se e' ancora la vecchia chiave anon (eyJ...); il resto del file resta uguale
  foreach ($f in @(File-Env $cartella)) {
    $t = [IO.File]::ReadAllText($f)
    if ($t -notmatch '(?m)^\s*VITE_SUPABASE_ANON_KEY\s*=\s*["'']?eyJ') { continue }
    Avviso "$nome - $(Split-Path $f -Leaf) usa ancora la VECCHIA chiave anon: la sostituisco con quella publishable."
    $k = Chiedi-ChiavePublishable
    if (-not $k) { Errore "$nome - chiave non inserita: $(Split-Path $f -Leaf) lasciato com'era."; return }
    $t2 = [regex]::Replace($t, '(?m)^(\s*VITE_SUPABASE_ANON_KEY\s*=\s*["'']?)eyJ[A-Za-z0-9_.-]+', ('${1}' + $k))
    [IO.File]::WriteAllText($f, $t2, (New-Object System.Text.UTF8Encoding $false))
    Ok "$nome - $(Split-Path $f -Leaf) aggiornato con la chiave publishable"
  }
}
function Controlla-Env($cartella, $nome) {
  # accetta .env, .env.local o .env.production (Vite li legge tutti)
  Migra-ChiaveEnv $cartella $nome
  $f = File-Env $cartella | Select-Object -First 1
  if (-not $f) { Errore "$nome - manca il file .env (o .env.local) in $cartella"; return $false }
  $t = Get-Content $f -Raw
  if ($t -notmatch 'VITE_SUPABASE_URL\s*=\s*["'']?https://' -or $t -notmatch 'VITE_SUPABASE_ANON_KEY\s*=\s*["'']?sb_publishable_' -or $t -notmatch $PROGETTO_SB) {
    Errore "$nome - il file $(Split-Path $f -Leaf) non e' corretto (servono VITE_SUPABASE_URL e VITE_SUPABASE_ANON_KEY = chiave sb_publishable_ del progetto $PROGETTO_SB)"; return $false
  }
  Ok "$nome - file $(Split-Path $f -Leaf) presente e corretto (chiave publishable)"; return $true
}
function Scrivi-Env($cartella, $chiave) {
  $testo = "VITE_SUPABASE_URL=https://$PROGETTO_SB.supabase.co`r`nVITE_SUPABASE_ANON_KEY=$chiave`r`n"
  [IO.File]::WriteAllText((Join-Path $cartella '.env'), $testo, (New-Object System.Text.UTF8Encoding $false))
}

# ---------- 1. prima installazione ----------
function Prima-Installazione {
  Titolo "PRIMA INSTALLAZIONE SU QUESTO PC"
  if (-not (Controlla-Programmi)) { Avviso "Installa i programmi mancanti, chiudi e riapri, poi ripeti."; return }

  if (-not (git config --global user.name)) {
    git config --global user.name (Chiedi "Nome per i commit (es. Leo Buonamassa)")
    git config --global user.email (Chiedi "Email del tuo account GitHub")
  }
  Ok ("Identita' Git: " + (git config --global user.name) + " <" + (git config --global user.email) + ">")

  if (-not (Test-Path $BASE)) { New-Item -ItemType Directory $BASE | Out-Null }

  if (Test-Path "$ORARI\.git") { Ok "App Orari gia' presente in $ORARI" }
  else { Write-Host "  Scarico l'app Orari..."; git clone $URL_ORARI $ORARI }

  Stato-Postazione
  if ($script:REPO_GEST) { Ok "Gestionale gia' presente in $($script:REPO_GEST)" }
  else {
    $dest = $GEST_NUOVA
    Avviso "Il gestionale (come repository Git) non e' presente in ${BASE}: lo scarico da GitHub."
    if (Test-Path $dest) { Avviso "La cartella $dest esiste ma non e' il gestionale: la rinomino in $dest-vecchia"; Move-Item $dest "$dest-vecchia" }
    Write-Host "  Scarico il gestionale (ramo master)..."
    git clone -b master $URL_GEST $dest
    Stato-Postazione
  }

  # file .env (non stanno su GitHub)
  $chiave = $null
  foreach ($c in @($ORARI, $script:APP_GEST)) {
    if ($c -and (Test-Path "$c\.env")) { $m = Select-String -Path "$c\.env" -Pattern '^VITE_SUPABASE_ANON_KEY=(sb_publishable_\S+)'; if ($m) { $chiave = $m.Matches[0].Groups[1].Value } }
  }
  foreach ($p in @(@($ORARI, 'App Orari'), @($script:APP_GEST, 'Gestionale'))) {
    if ($p[0] -and -not (Test-Path "$($p[0])\.env")) {
      if (-not $chiave) { $chiave = Chiedi-ChiavePublishable }
      if ($chiave) { Scrivi-Env $p[0] $chiave; Ok "$($p[1]) - creato il file .env" } else { Errore "$($p[1]) - .env non creato (manca la chiave)" }
    }
  }
  foreach ($p in @(@($ORARI, 'App Orari'), @($script:APP_GEST, 'Gestionale'))) { if ($p[0]) { Migra-ChiaveEnv $p[0] $p[1] } }

  foreach ($p in @(@($ORARI, 'App Orari'), @($script:APP_GEST, 'Gestionale'))) {
    if ($p[0]) { Write-Host "  Installo le librerie di $($p[1]) (qualche minuto)..."; Push-Location $p[0]; npm.cmd install --no-audit --no-fund; Pop-Location }
  }

  Write-Host "  Controllo l'accesso a Cloudflare..."
  Push-Location $ORARI
  npx.cmd wrangler whoami 2>$null | Out-Null
  if ($LASTEXITCODE -ne 0) { Avviso "Si apre il browser: accedi a Cloudflare e premi Allow"; npx.cmd wrangler login }
  Pop-Location
  Ok "Postazione pronta."
}

# ---------- 2. aggiorna (inizio lavoro) ----------
function Aggiorna-Repo($cartella, $nome) {
  if (-not $cartella -or -not (Test-Path "$cartella\.git")) { Avviso "$nome non trovato su questo PC (usa la voce 1)"; return }
  Write-Host "  $nome..." -ForegroundColor White
  $lock = Get-ChildItem $cartella -Recurse -Filter package-lock.json -Depth 2 -ErrorAction SilentlyContinue | Where-Object { $_.FullName -notmatch 'node_modules|usb-v21' }
  $prima = ($lock | ForEach-Object { (Get-FileHash $_.FullName).Hash }) -join ''
  $modifiche = git -C $cartella status --porcelain
  if ($modifiche) { Avviso "$nome ha modifiche non salvate: le salvo prima di aggiornare? (altrimenti il pull potrebbe fermarsi)"; if (SiNo "Salvo ora") { Salva-Repo $cartella $nome } }
  git -C $cartella pull --no-edit
  if ($LASTEXITCODE -ne 0) { Errore "$nome - aggiornamento non riuscito: leggi il messaggio qui sopra"; return }
  $dopo = ($lock | ForEach-Object { (Get-FileHash $_.FullName).Hash }) -join ''
  if ($prima -ne $dopo) { Write-Host "  Librerie cambiate: reinstallo..."; foreach ($l in $lock) { Push-Location $l.DirectoryName; npm.cmd install --no-audit --no-fund; Pop-Location } }
  Ok "$nome aggiornato"
}
function Aggiorna-Tutto {
  Titolo "AGGIORNA TUTTO (da fare quando inizi a lavorare)"
  Stato-Postazione
  Aggiorna-Repo $ORARI 'App Orari'
  Aggiorna-Repo $script:REPO_GEST 'Gestionale'
  if (Test-Path "$SASSINBUS\.git") { Aggiorna-Repo $SASSINBUS 'Sassi in Bus' }
  # i .env non passano da GitHub: qui si sistemano se hanno ancora la chiave vecchia
  if (Test-Path $ORARI) { Migra-ChiaveEnv $ORARI 'App Orari' }
  if ($script:APP_GEST) { Migra-ChiaveEnv $script:APP_GEST 'Gestionale' }
  Scarica-Backup -Silenzioso
}

# ---------- 3. salva (fine lavoro) ----------
# push che funziona anche su un ramo nuovo (la prima volta serve -u origin <ramo>)
function Push-Repo($cartella) {
  $ramo = git -C $cartella branch --show-current
  git -C $cartella rev-parse --abbrev-ref '@{u}' 2>$null | Out-Null
  if ($LASTEXITCODE -eq 0) { git -C $cartella push } else { git -C $cartella push -u origin $ramo }
}
function Salva-Repo($cartella, $nome) {
  if (-not $cartella -or -not (Test-Path "$cartella\.git")) { Avviso "$nome non trovato su questo PC"; return }
  $modifiche = git -C $cartella status --porcelain
  if (-not $modifiche) {
    Push-Repo $cartella 2>$null | Out-Null
    Ok "$nome - niente da salvare"; return
  }
  Write-Host "  $nome - file modificati:" -ForegroundColor White
  $modifiche | ForEach-Object { Write-Host "     $_" }
  if ($modifiche -match '(^|[\\/ ])\.env(\.local|\.production)?$') { Errore "$nome - c'e' un file .env nell'elenco: NON lo carico. Controlla il .gitignore."; return }
  if ($modifiche -match '\.bak-legacy$') { Errore "$nome - ci sono copie *.bak-legacy (contengono la chiave vecchia): cancellale prima di salvare."; return }
  if (-not (SiNo "Salvo queste modifiche su GitHub")) { return }
  $msg = Chiedi "Descrizione breve (es. nuovi orari Montescaglioso)"
  if (-not $msg) { $msg = "Aggiornamento del " + (Get-Date -Format 'dd/MM/yyyy HH:mm') }
  git -C $cartella add -A
  $env_in = git -C $cartella diff --cached --name-only | Where-Object { $_ -match '(^|/)\.env(\.local|\.production)?$' }
  if ($env_in) { git -C $cartella reset -q; Errore "$nome - un .env stava per essere caricato: annullato. Aggiungi .env al .gitignore."; return }
  git -C $cartella commit -m $msg
  Push-Repo $cartella
  if ($LASTEXITCODE -eq 0) { Ok "$nome salvato su GitHub" } else { Errore "$nome - push non riuscito: leggi il messaggio qui sopra" }
}
function Salva-Tutto {
  Titolo "SALVA TUTTO SU GITHUB (da fare prima di cambiare PC)"
  Stato-Postazione
  Salva-Repo $ORARI 'App Orari'
  Salva-Repo $script:REPO_GEST 'Gestionale'
  if (Test-Path "$SASSINBUS\.git") { Salva-Repo $SASSINBUS 'Sassi in Bus' }
}

# ---------- 4/5. pubblica ----------
function Pubblica($cartella, $nome, $progetto, $ramo) {
  Titolo "PUBBLICA $nome"
  if (-not $cartella) { Errore "$nome non trovato su questo PC"; return }
  if (-not (Controlla-Env $cartella $nome)) { Errore "Pubblicazione annullata: senza .env corretto il sito online smetterebbe di funzionare."; return }
  if ($progetto -eq $PAGES_GEST) {
    $ramoAtt = git -C $cartella branch --show-current
    if ($ramoAtt -and $ramoAtt -ne 'master') {
      Avviso "Sei sul ramo '$ramoAtt', non su master: pubblicheresti una modifica non ancora controllata e unita."
      Avviso "Di solito si pubblica dopo la voce 13 (Chiudi la modifica)."
      if (-not (SiNo "Pubblico lo stesso questo ramo")) { return }
    }
  }
  if (-not (SiNo "Compilo e pubblico $nome online")) { return }
  Push-Location $cartella
  npm.cmd run build
  if ($LASTEXITCODE -ne 0) { Pop-Location; Errore "Compilazione non riuscita: niente e' stato pubblicato."; return }
  if ($progetto -eq $PAGES_GEST) { $ramo = 'master' }   # 25/11/2026: produzione del gestionale = ramo master
  if ($ramo) { npx.cmd wrangler pages deploy dist --project-name=$progetto --branch=$ramo --commit-dirty=true }
  else       { npx.cmd wrangler pages deploy dist --project-name=$progetto --commit-dirty=true }
  $esito = $LASTEXITCODE
  if ($esito -eq 0 -and $progetto -eq $PAGES_GEST) {
    # l'app autisti e' la stessa versione: la pubblico anche li', sul ramo di produzione
    Write-Host "  Pubblico anche l'APP AUTISTI ($PAGES_AUTISTI)..." -ForegroundColor Cyan
    npx.cmd wrangler pages deploy dist --project-name=$PAGES_AUTISTI --branch=main --commit-dirty=true
    if ($LASTEXITCODE -eq 0) { Ok "APP AUTISTI pubblicata" } else { Errore "App autisti non pubblicata: leggi il messaggio qui sopra" }
  }
  Pop-Location
  if ($esito -eq 0) { Ok "$nome pubblicato. Ricorda di salvare su GitHub (voce 3)." } else { Errore "Pubblicazione non riuscita: leggi il messaggio qui sopra" }
}

# ---------- 6. copia su USB ----------
function Copia-Usb {
  Titolo "COPIA DI SICUREZZA SU CHIAVETTA USB"
  if ($SU_USB) { Avviso "Stai gia' lavorando dalla chiavetta: la copia serve solo quando lavori dal disco del PC."; return }
  Stato-Postazione
  $usb = Get-CimInstance Win32_LogicalDisk -Filter "DriveType=2" -ErrorAction SilentlyContinue
  if (-not $usb) { Errore "Nessuna chiavetta USB trovata. Inseriscila e riprova."; return }
  $usb | ForEach-Object { Write-Host ("     {0}  {1}  (liberi {2:N1} GB)" -f $_.DeviceID, $_.VolumeName, ($_.FreeSpace / 1GB)) }
  $lettera = Chiedi "Lettera della chiavetta (es. D)"
  $lettera = $lettera.Trim().TrimEnd(':').ToUpper()
  if (-not (Test-Path "$($lettera):\")) { Errore "Unita' $($lettera): non trovata"; return }
  $dest = "$($lettera):\DEANGELISBUS-COPIA"
  $escludi = @('node_modules', 'dist', '.wrangler', 'build', '.gradle')
  $elenco = @(@($ORARI, 'orari-deangelisbus'), @($script:REPO_GEST, 'gestionale'))
  if (Test-Path $SASSINBUS) { $elenco += ,@($SASSINBUS, 'sassinbus') }
  foreach ($x in $EXTRA_USB) { if (Test-Path $x[0]) { $elenco += ,$x } }
  foreach ($p in $elenco) {
    if (-not $p[0]) { continue }
    Write-Host "  Copio $($p[1])..."
    robocopy $p[0] "$dest\$($p[1])" /MIR /XD $escludi /R:1 /W:1 /NFL /NDL /NJH /NP | Out-Null
    if ($LASTEXITCODE -lt 8) { Ok "$($p[1]) copiato in $dest\$($p[1])" } else { Errore "$($p[1]) - copia con errori (codice $LASTEXITCODE)" }
  }
  Set-Content "$dest\ULTIMA-COPIA.txt" ("Copia del " + (Get-Date -Format 'dd/MM/yyyy HH:mm') + " dal PC " + $env:COMPUTERNAME)
  Avviso "La chiavetta e' solo una COPIA DI SICUREZZA: si lavora sempre sul PC e si salva su GitHub."
}

# ---------- 7. controllo generale ----------
function Controllo {
  Titolo "CONTROLLO DI QUESTA POSTAZIONE ($env:COMPUTERNAME)"
  Controlla-Programmi | Out-Null
  Stato-Postazione
  if (Test-Path "$ORARI\.git") {
    Ok "App Orari: $ORARI (ramo $(git -C $ORARI branch --show-current))"
    Controlla-Env $ORARI 'App Orari' | Out-Null
    git -C $ORARI fetch -q 2>$null; $st = git -C $ORARI status -sb | Select-Object -First 1; Write-Host "       $st"
  } else { Avviso "App Orari non presente (usa la voce 1)" }
  if ($script:REPO_GEST) {
    Ok "Gestionale: repo $($script:REPO_GEST) (ramo $(git -C $script:REPO_GEST branch --show-current))"
    if ($script:APP_GEST) { Ok "Gestionale: app da compilare in $($script:APP_GEST)"; Controlla-Env $script:APP_GEST 'Gestionale' | Out-Null }
    git -C $script:REPO_GEST fetch -q 2>$null; $st = git -C $script:REPO_GEST status -sb | Select-Object -First 1; Write-Host "       $st"
  } else { Avviso "Gestionale non presente (usa la voce 1)" }
  if (Test-Path "$SASSINBUS\.git") {
    Ok "Sassi in Bus: $SASSINBUS (ramo $(git -C $SASSINBUS branch --show-current)) - menu proprio in $SASSINBUS\strumenti"
    git -C $SASSINBUS fetch -q 2>$null; $st = git -C $SASSINBUS status -sb | Select-Object -First 1; Write-Host "       $st"
  } else { Avviso "Sassi in Bus non presente su questo PC (git clone https://github.com/buonleo1-maker/sassinbus.git $SASSINBUS)" }
  Write-Host "  (Se accanto al ramo compare 'behind' devi aggiornare; se compare 'ahead' devi salvare.)"
}

# ---------- 8. collegamento sul Desktop ----------
function Collegamento-Desktop {
  if ($SU_USB) { Avviso "Stai usando la chiavetta: l'icona smetterebbe di funzionare quando la togli. Usa il .bat dalla chiavetta."; return }
  $bat = Join-Path $PSScriptRoot 'DeAngelisBus-Strumenti.bat'
  $lnk = Join-Path ([Environment]::GetFolderPath('Desktop')) 'DeAngelisBus Strumenti.lnk'
  $sh = New-Object -ComObject WScript.Shell
  $s = $sh.CreateShortcut($lnk); $s.TargetPath = $bat; $s.WorkingDirectory = $PSScriptRoot; $s.Save()
  Ok "Creato il collegamento sul Desktop: 'DeAngelisBus Strumenti'"
}


# ---------- 9. backup del database su PC/chiavetta ----------
$BACKUP_DIR = Join-Path $BASE 'BACKUP-DATABASE'
$BACKUP_KEY = Join-Path $BACKUP_DIR 'chiave-backup.txt'
function Leggi-Env($chiave) {
  foreach ($f in @("$ORARI\.env", "$ORARI\.env.local")) {
    if (Test-Path $f) { $r = Get-Content $f | Where-Object { $_ -like "$chiave=*" } | Select-Object -First 1; if ($r) { return ($r -replace "^$chiave=", '').Trim() } }
  }
  return $null
}
function Scarica-Backup([switch]$Silenzioso) {
  if (-not $Silenzioso) { Titolo "SCARICA I BACKUP DEL DATABASE ($BACKUP_DIR)" }
  New-Item -ItemType Directory -Force $BACKUP_DIR | Out-Null
  if (-not (Test-Path $BACKUP_KEY)) {
    if ($Silenzioso) { return }
    Write-Host "  Serve la chiave dei backup (una volta sola per postazione). Su Supabase, SQL Editor, esegui:"
    Write-Host "    select decrypted_secret from vault.decrypted_secrets where name = 'backup_download_key';" -ForegroundColor Cyan
    $sec = Read-Host "  Incolla qui la chiave (non viene mostrata)" -AsSecureString
    $k = ([Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))).Trim()
    if (-not $k) { Avviso "Nessuna chiave: annullato"; return }
    [IO.File]::WriteAllText($BACKUP_KEY, $k)
    if (Test-Path $BACKUP_KEY) { Ok "Chiave salvata in $BACKUP_KEY (non verra' piu' chiesta)" } else { Avviso "Non riesco a salvare la chiave: la chiedero' di nuovo la prossima volta" }
  }
  $url = Leggi-Env 'VITE_SUPABASE_URL'; $anon = Leggi-Env 'VITE_SUPABASE_ANON_KEY'
  if (-not $url) { $url = "https://$PROGETTO_SB.supabase.co" }
  $chiave = if (Test-Path $BACKUP_KEY) { ([IO.File]::ReadAllText($BACKUP_KEY)).Trim() } else { $k }
  $h = @{ 'x-backup-key' = $chiave }; if ($anon) { $h['apikey'] = $anon }
  try { $r = Invoke-RestMethod -Method Post -Uri "$url/functions/v1/backup-dati" -Headers $h -ContentType 'application/json' -Body '{"azione":"elenco-pc"}' -TimeoutSec 120 }
  catch {
    if ($Silenzioso) { Avviso "Backup database: copie non scaricate ($($_.Exception.Message))"; return }
    Errore "Impossibile leggere l'elenco dei backup: $($_.Exception.Message)"
    if ("$($_.Exception.Message)" -match '403') { Avviso "Chiave non valida: la cancello, riprova con la voce 9."; Remove-Item $BACKUP_KEY -Force -ErrorAction SilentlyContinue }
    return
  }
  $nuove = 0
  # solo le copie piu' recenti (le precedenti restano online su Supabase)
  $tenere = @($r.copie | Sort-Object { [datetime]$_.creato_il } -Descending | Select-Object -First $BACKUP_DA_TENERE)
  foreach ($c in $tenere) {
    $dest = Join-Path $BACKUP_DIR $c.file
    if ((Test-Path $dest) -and ((Get-Item $dest).Length -eq [int64]$c.dimensione)) { continue }
    try { Invoke-WebRequest -Uri $c.url -OutFile $dest -UseBasicParsing -TimeoutSec 300; $nuove++ } catch { Avviso "Non scaricato: $($c.file)" }
  }
  foreach ($c in $tenere) {   # struttura del database (file .sql) delle copie tenute
    if (-not $c.struttura -or -not $c.struttura.url) { continue }
    $dest = Join-Path $BACKUP_DIR $c.struttura.file
    if (Test-Path $dest) { continue }
    try { Invoke-WebRequest -Uri $c.struttura.url -OutFile $dest -UseBasicParsing -TimeoutSec 120 } catch { Avviso "Non scaricato: $($c.struttura.file)" }
  }
  # cancello dal PC/chiavetta le copie precedenti (solo se quella nuova c'e' davvero)
  $daTenere = @($tenere | ForEach-Object { $_.file; if ($_.struttura) { $_.struttura.file } })
  $presenti = @($tenere | Where-Object { Test-Path (Join-Path $BACKUP_DIR $_.file) })
  $tolte = 0
  if ($presenti.Count -eq $tenere.Count -and $tenere.Count -gt 0) {
    Get-ChildItem $BACKUP_DIR -File | Where-Object { ($_.Name -like 'backup-*.json.gz' -or $_.Name -like 'struttura-*.sql') -and ($daTenere -notcontains $_.Name) } |
      ForEach-Object { Remove-Item $_.FullName -Force; $tolte++ }
  }
  $tot = (Get-ChildItem $BACKUP_DIR -Filter '*.json.gz' -ErrorAction SilentlyContinue).Count
  Ok "Backup database: $nuove copie nuove scaricate, $tolte file vecchi tolti, $tot copia in $BACKUP_DIR"
  if (-not $Silenzioso -and $r.copie.Count -gt 0) { Write-Host "  Ultima copia: $($r.copie[0].creato_il) ($([math]::Round($r.copie[0].dimensione/1KB)) KB)" }

  # File caricati nel gestionale (preventivi liberi, report): copiati in BACKUP-DATABASE\FILE.
  # Si aggiungono soltanto: dal PC/chiavetta non viene mai cancellato nulla.
  $fileDir = Join-Path $BACKUP_DIR 'FILE'
  $fileNuovi = 0; $fileErr = 0
  foreach ($a in @($r.allegati)) {
    if (-not $a -or -not $a.url -or -not $a.percorso) { continue }
    $rel = ($a.percorso -replace '/', '\')
    if ($rel -match '\.\.' -or $rel -match ':') { continue }   # percorsi strani: saltati
    $dest = Join-Path $fileDir $rel
    if ((Test-Path $dest) -and ((Get-Item $dest).Length -eq [int64]$a.dimensione)) { continue }
    try {
      New-Item -ItemType Directory -Force (Split-Path $dest -Parent) | Out-Null
      Invoke-WebRequest -Uri $a.url -OutFile $dest -UseBasicParsing -TimeoutSec 300; $fileNuovi++
    } catch { $fileErr++; Avviso "File non scaricato: $($a.percorso)" }
  }
  $fileTot = if (Test-Path $fileDir) { @(Get-ChildItem $fileDir -File -Recurse).Count } else { 0 }
  Ok "File del gestionale: $fileNuovi nuovi scaricati, $fileTot in totale in $fileDir"
  Copia-Backup-Cloud
}

# Terza copia dei backup nella cartella di Google Drive sul PC (app Google Drive per desktop).
# Non serve la chiavetta. La chiave di download (chiave-backup.txt) NON viene copiata nel cloud.
function Cartelle-Cloud {
  $c = @()
  $gd = @()
  foreach ($d in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)) { $gd += (Join-Path $d.Root 'Il mio Drive'); $gd += (Join-Path $d.Root 'My Drive') }
  $gd += (Join-Path $env:USERPROFILE 'Il mio Drive'); $gd += (Join-Path $env:USERPROFILE 'My Drive'); $gd += (Join-Path $env:USERPROFILE 'Google Drive')
  foreach ($p in $gd) { if ((Test-Path $p) -and ($c -notcontains $p)) { $c += $p } }
  return $c
}

function Copia-Backup-Cloud {
  $ultima = @(Get-ChildItem $BACKUP_DIR -Filter 'backup-*.json.gz' -File -ErrorAction SilentlyContinue)
  if ($ultima.Count -eq 0) { Avviso "Copia sul cloud saltata: nessun backup del database su questo PC."; return }
  $cloud = @(Cartelle-Cloud)
  if ($cloud.Count -eq 0) { Avviso "Copia su Google Drive saltata: Google Drive per desktop non trovato su questo PC (i backup restano su Supabase e sul PC)."; return }
  foreach ($radice in $cloud) {
    $dest = Join-Path $radice 'DEANGELISBUS-BACKUP'
    robocopy $BACKUP_DIR $dest /MIR /XF 'chiave-backup.txt' /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -lt 8) { Ok "Backup copiati anche su Google Drive: $dest" } else { Avviso "Copia in $dest con errori (codice $LASTEXITCODE)" }
  }
}

# ---------- 11/12/13. modifiche al gestionale con un ramo ----------
$URL_GEST_WEB = 'https://github.com/buonleo1-maker/deangelisbus-gestionale'
function Prepara-Gestionale {
  Stato-Postazione
  if (-not $script:REPO_GEST) { Errore "Gestionale non trovato su questo PC (usa la voce 1 o la 10)"; return $null }
  return $script:REPO_GEST
}
function Nome-Ramo($testo) {
  $t = ($testo.ToLower() -replace '[^a-z0-9]+', '-').Trim('-')
  if ($t.Length -gt 40) { $t = $t.Substring(0, 40).Trim('-') }
  return $t
}
function Inizia-Modifica {
  Titolo "INIZIA UNA MODIFICA AL GESTIONALE"
  $g = Prepara-Gestionale; if (-not $g) { return }
  $ramo = git -C $g branch --show-current
  $mod = git -C $g status --porcelain
  if ($ramo -ne 'master') {
    Avviso "Sei gia' sulla modifica '$ramo'. Di solito prima la finisci (voce 12, poi 13)."
    if (-not (SiNo "Vuoi comunque iniziarne una nuova partendo da master")) { return }
    if ($mod) { Errore "Sul ramo '$ramo' ci sono file non salvati: salvali con la voce 12 prima di cambiare."; return }
  }
  if ($mod) {
    Avviso "Ci sono file gia' modificati su master: li porto nella nuova modifica."
    $mod | ForEach-Object { Write-Host "     $_" }
  } else {
    git -C $g switch -q master
    git -C $g pull --no-edit
    if ($LASTEXITCODE -ne 0) { Errore "Aggiornamento da GitHub non riuscito: leggi il messaggio qui sopra"; return }
  }
  $testo = Chiedi "Cosa vuoi modificare? Poche parole (es. stampa turni firefox)"
  $nuovo = Nome-Ramo $testo
  if (-not $nuovo) { Avviso "Nessun nome: annullato."; return }
  git -C $g show-ref --verify --quiet "refs/heads/$nuovo"
  if ($LASTEXITCODE -eq 0) { Errore "Esiste gia' una modifica di nome '$nuovo': scegli un altro nome."; return }
  git -C $g switch -c $nuovo
  if ($LASTEXITCODE -ne 0) { Errore "Ramo non creato: leggi il messaggio qui sopra"; return }
  Ok "Modifica '$nuovo' iniziata. Lavora nella cartella $g"
  Write-Host "  Quando hai finito e provato: voce 12 (Proponi la modifica)." -ForegroundColor White
}
function Proponi-Modifica {
  Titolo "PROPONI LA MODIFICA (test, salvataggio, GitHub)"
  $g = Prepara-Gestionale; if (-not $g) { return }
  $ramo = git -C $g branch --show-current
  if ($ramo -eq 'master') { Errore "Sei su master: prima inizia una modifica con la voce 11."; return }
  Write-Host "  Modifica: $ramo" -ForegroundColor White
  # 1. test automatici
  Write-Host "  Lancio i test automatici..."
  Push-Location $script:APP_GEST
  npm.cmd test
  $test = $LASTEXITCODE
  Pop-Location
  if ($test -ne 0) { Errore "Test NON superati: la modifica cambia un calcolo. Correggi (o aggiorna il test se la regola e' cambiata davvero) e rifai la voce 12."; return }
  Ok "Test superati"
  # 2. salvataggio con descrizione
  $mod = git -C $g status --porcelain
  if ($mod) {
    Write-Host "  File modificati:" -ForegroundColor White
    $mod | ForEach-Object { Write-Host "     $_" }
    if ($mod -match '(^|[\\/ ])\.env(\.local|\.production)?$') { Errore "C'e' un file .env nell'elenco: NON lo carico. Controlla il .gitignore."; return }
    Write-Host "  Descrizione: dove + cosa, es. 'Stampa turni: aggiunti bordi e logo in Firefox'" -ForegroundColor White
    $msg = (Chiedi "Descrizione").Trim()
    while ($msg.Length -lt 12 -or $msg -match '^(?i)(aggiorna|aggiornamento|fix|migliorie|modifiche)\.?$') {
      Avviso "Troppo generica: scrivi dove e cosa hai cambiato."
      $msg = (Chiedi "Descrizione").Trim()
    }
    git -C $g add -A
    $env_in = git -C $g diff --cached --name-only | Where-Object { $_ -match '(^|/)\.env(\.local|\.production)?$' }
    if ($env_in) { git -C $g reset -q; Errore "Un .env stava per essere caricato: annullato."; return }
    git -C $g commit -q -m $msg
    if ($LASTEXITCODE -ne 0) { Errore "Salvataggio non riuscito: leggi il messaggio qui sopra"; return }
    Ok "Salvato: $msg"
  }
  $nuovi = git -C $g rev-list --count "origin/master..HEAD" 2>$null
  if (-not $nuovi -or [int]$nuovi -eq 0) { Avviso "Questa modifica non contiene ancora niente di nuovo rispetto a master."; return }
  # 3. invio a GitHub e pagina della pull request
  Push-Repo $g
  if ($LASTEXITCODE -ne 0) { Errore "Invio a GitHub non riuscito: leggi il messaggio qui sopra"; return }
  Ok "Modifica inviata a GitHub ($nuovi salvataggi)"
  $url = "$URL_GEST_WEB/compare/master...${ramo}?expand=1"
  Write-Host "  Si apre GitHub. Se e' la prima volta per questa modifica:" -ForegroundColor White
  Write-Host "    1) scheda 'Files changed': rileggi le righe cambiate"
  Write-Host "    2) 'Create pull request', poi 'Merge pull request' e 'Confirm merge'"
  Write-Host "    3) torna qui e usa la voce 13 (Chiudi la modifica)"
  Write-Host "  (Se la pull request c'era gia', GitHub mostra quella: i nuovi salvataggi sono gia' dentro.)"
  Start-Process $url
}
function Chiudi-Modifica {
  Titolo "CHIUDI LA MODIFICA (dopo l'unione su GitHub)"
  $g = Prepara-Gestionale; if (-not $g) { return }
  $ramo = git -C $g branch --show-current
  if ($ramo -eq 'master') { Ok "Sei gia' su master: niente da chiudere."; return }
  if (git -C $g status --porcelain) { Errore "Sul ramo '$ramo' ci sono file non salvati: usa prima la voce 12."; return }
  git -C $g fetch -q --prune
  git -C $g switch -q master
  git -C $g pull --no-edit
  if ($LASTEXITCODE -ne 0) { Errore "Aggiornamento di master non riuscito: leggi il messaggio qui sopra"; return }
  git -C $g branch -d $ramo 2>$null | Out-Null
  if ($LASTEXITCODE -ne 0) {
    git -C $g switch -q $ramo
    Errore "La modifica '$ramo' non risulta ancora unita su GitHub: torno sul ramo, niente e' stato cancellato."
    Write-Host "  Apri la pull request su GitHub, fai 'Merge pull request', poi rifai la voce 13." -ForegroundColor White
    return
  }
  Ok "Modifica '$ramo' chiusa: sei su master aggiornato"
  if (SiNo "Pubblico ora il gestionale online (come la voce 5)") { Pubblica $script:APP_GEST 'GESTIONALE' $PAGES_GEST $null }
}

# ---------- 10. passaggio alla nuova cartella del gestionale (una volta per PC/chiavetta) ----------
function Passa-NuovaCartella {
  Titolo "PASSAGGIO ALLA NUOVA CARTELLA DEL GESTIONALE"
  Write-Host "  Nuova cartella: $GEST_NUOVA" -ForegroundColor White
  if (Test-Path "$GEST_NUOVA\.git") { Ok "Il gestionale e' gia' in ${GEST_NUOVA}: niente da fare."; return }
  if (-not (Controlla-Programmi)) { Avviso "Installa i programmi mancanti, chiudi e riapri, poi ripeti."; return }
  Stato-Postazione
  $vecchio = $script:REPO_GEST
  $appVecchia = $script:APP_GEST

  # 1. niente deve restare solo sul PC: salvo prima su GitHub
  if ($vecchio) {
    Ok "Gestionale attuale: $vecchio"
    if (git -C $vecchio status --porcelain) {
      Avviso "Nella cartella attuale ci sono modifiche non salvate: le salvo su GitHub prima del passaggio."
      Salva-Repo $vecchio 'Gestionale (cartella attuale)'
      if (git -C $vecchio status --porcelain) { Errore "Ci sono ancora modifiche non salvate: passaggio annullato, niente e' stato toccato."; return }
    }
    git -C $vecchio fetch -q 2>$null
    $avanti = git -C $vecchio rev-list --count '@{u}..HEAD' 2>$null
    if ($avanti -and [int]$avanti -gt 0) {
      Avviso "$avanti modifiche salvate solo su questo PC: le mando su GitHub."
      git -C $vecchio push
      if ($LASTEXITCODE -ne 0) { Errore "Invio a GitHub non riuscito: passaggio annullato, niente e' stato toccato."; return }
    }
    Ok "Tutto il lavoro della cartella attuale e' su GitHub"
  } else {
    Avviso "Non trovo un gestionale esistente su questo PC: lo scarico direttamente nella nuova cartella."
  }

  # 2. scarico il gestionale nella nuova cartella
  Write-Host "  Scarico il gestionale (ramo master) in $GEST_NUOVA..."
  git clone -b master $URL_GEST $GEST_NUOVA
  if ($LASTEXITCODE -ne 0 -or -not (Test-Path "$GEST_NUOVA\.git")) { Errore "Download non riuscito: leggi il messaggio qui sopra. La cartella attuale non e' stata toccata."; return }
  if (-not (Test-Path "$GEST_NUOVA\src\components\AdminShell.tsx")) {
    Errore "Su GitHub (ramo master) il gestionale non ha ancora la nuova struttura: la riorganizzazione non e' stata unita."
    Avviso "Tolgo la copia appena scaricata. Riprova dopo aver unito la pull request 'Riorganizzazione repo'."
    Remove-Item $GEST_NUOVA -Recurse -Force -ErrorAction SilentlyContinue
    return
  }
  Ok "Gestionale scaricato in $GEST_NUOVA"

  # 3. file .env (non sta su GitHub): lo prendo dalla cartella attuale
  $copiati = 0
  if ($vecchio) {
    $envs = @(Get-ChildItem $vecchio -Recurse -Depth 3 -Force -File -Include '.env', '.env.local', '.env.production' -ErrorAction SilentlyContinue |
              Where-Object { $_.FullName -notmatch '(?i)node_modules|usb-v21|archivio' } |
              Where-Object { (Get-Content $_.FullName -Raw) -match $PROGETTO_SB })
    # prima quelli della cartella dell'app che usavi, poi i piu' recenti
    $envs = @($envs | Sort-Object @{ Expression = { if ($appVecchia -and $_.DirectoryName -eq $appVecchia) { 0 } else { 1 } } }, @{ Expression = { $_.LastWriteTime }; Descending = $true })
    foreach ($nome in @('.env', '.env.local', '.env.production')) {
      $f = $envs | Where-Object { $_.Name -eq $nome } | Select-Object -First 1
      if ($f) { Copy-Item $f.FullName (Join-Path $GEST_NUOVA $nome); Ok "Copiato $nome da $($f.DirectoryName)"; $copiati++ }
    }
  }
  if ($copiati -eq 0) {
    Avviso "Non ho trovato il file .env nella cartella attuale: lo creo."
    $k = Chiedi-ChiavePublishable
    if ($k) { Scrivi-Env $GEST_NUOVA $k; Ok "Creato il file .env" } else { Errore "Senza chiave non posso creare il .env: rifai la voce 10 piu' tardi." }
  }
  Migra-ChiaveEnv $GEST_NUOVA 'Gestionale'
  if (-not (Controlla-Env $GEST_NUOVA 'Gestionale')) { Errore "Il .env della nuova cartella non e' corretto: la cartella attuale resta com'e'. Sistemalo e rifai la voce 10."; return }

  # 4. librerie e compilazione di prova
  Push-Location $GEST_NUOVA
  Write-Host "  Installo le librerie (qualche minuto, sulla chiavetta anche di piu')..."
  npm.cmd install --no-audit --no-fund
  if ($LASTEXITCODE -ne 0) { Pop-Location; Errore "Installazione librerie non riuscita: leggi il messaggio qui sopra. La cartella attuale resta com'e'."; return }
  Write-Host "  Compilazione di prova..."
  npm.cmd run build
  $build = $LASTEXITCODE
  Pop-Location
  if ($build -ne 0) { Errore "La compilazione nella nuova cartella non riesce: la cartella attuale resta com'e'. Copia il messaggio qui sopra e chiedi aiuto."; return }
  Ok "Compilazione di prova riuscita"

  # 5. metto da parte la cartella vecchia (NON la cancello)
  if ($vecchio) {
    $rel = $vecchio.Substring($BASE.Length).TrimStart('\')
    $top = $rel.Split('\')[0]
    $topPath = Join-Path $BASE $top
    if ($top -and $topPath -ne $GEST_NUOVA) {
      $arch = Join-Path $BASE ("ARCHIVIO-" + $top + "-" + (Get-Date -Format 'yyyy-MM-dd'))
      if (SiNo "Sposto la cartella vecchia $topPath in $arch (non viene cancellata)") {
        try { Move-Item $topPath $arch -ErrorAction Stop; Ok "Cartella vecchia spostata in $arch" }
        catch { Errore "Non riesco a spostarla (forse e' aperta in un editor o in un terminale): chiudili e rinominala a mano in $arch" }
      } else { Avviso "Lasciata dov'e': il menu usa comunque la nuova cartella. Spostala o cancellala tu quando vuoi." }
    }
  }
  Stato-Postazione
  Ok "Fatto. Da ora il gestionale e' in $GEST_NUOVA (apri l'editor su questa cartella)."
}

# ---------- avvio ----------
$sd = git config --global --get-all safe.directory 2>$null
if (-not ($sd -contains '*')) { git config --global --add safe.directory '*' }   # evita il blocco di Git su chiavette
if ($SU_USB) {
  Titolo "MODALITA' CHIAVETTA ($BASE)"
  Avviso "Lavori dalla chiavetta: prima scarico le ultime modifiche da GitHub."
  Aggiorna-Tutto
  Avviso "Ricorda: prima di togliere la chiavetta usa la voce 3 (Salva tutto)."
}

# ---------- menu ----------
while ($true) {
  $dove = if ($SU_USB) { "CHIAVETTA $DRIVE" } else { "PC $env:COMPUTERNAME" }
  Titolo "STRUMENTI DEANGELISBUS  -  $dove  ($BASE)"
  Write-Host "   1) Prima installazione su questo PC"
  Write-Host "   2) Aggiorna tutto          (INIZIO lavoro: scarica le modifiche da GitHub)"
  Write-Host "   3) Salva tutto su GitHub   (FINE lavoro, prima di cambiare PC)"
  Write-Host "   4) Pubblica l'app Orari    (orari.deangelisbus.it)"
  Write-Host "   5) Pubblica il gestionale  (amministrazione + app autisti)"
  Write-Host "   6) Copia di sicurezza su chiavetta USB"
  Write-Host "   7) Controllo di questa postazione"
  Write-Host "   8) Crea collegamento sul Desktop"
  Write-Host "   9) Scarica i backup del database (copie su questo PC/chiavetta)"
  if (-not (Test-Path "$GEST_NUOVA\.git")) {
    Write-Host "  10) Passa alla nuova cartella del gestionale ($GEST_NUOVA)  <-- da fare una volta" -ForegroundColor Yellow
  }
  Write-Host "  --- modifiche al gestionale ---"
  Write-Host "  11) Inizia una modifica      (crea il ramo)"
  Write-Host "  12) Proponi la modifica      (test + salva + apre GitHub)"
  Write-Host "  13) Chiudi la modifica       (dopo l'unione su GitHub; poi pubblica)"
  Write-Host "   0) Esci"
  $scelta = Chiedi "Scelta"
  switch ($scelta) {
    '1' { Prima-Installazione }
    '2' { Aggiorna-Tutto }
    '3' { Salva-Tutto }
    '4' { Pubblica $ORARI 'APP ORARI' $PAGES_ORARI 'main' }
    '5' { Stato-Postazione; Pubblica $script:APP_GEST 'GESTIONALE' $PAGES_GEST $null }
    '6' { Copia-Usb }
    '7' { Controllo }
    '8' { Collegamento-Desktop }
    '9' { Scarica-Backup }
    '10' { Passa-NuovaCartella }
    '11' { Inizia-Modifica }
    '12' { Proponi-Modifica }
    '13' { Chiudi-Modifica }
    '0' {
      if ($SU_USB) {
        Stato-Postazione
        $da = @($ORARI, $script:REPO_GEST) | Where-Object { $_ -and (git -C $_ status --porcelain) }
        if ($da) { Avviso "Ci sono modifiche non salvate su GitHub."; if (SiNo "Salvo prima di uscire") { Salva-Tutto } }
      }
      return
    }
    default { Avviso "Scelta non valida" }
  }
}
