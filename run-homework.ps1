# Запуск домашнього завдання 7 (варіант A)
# Після встановлення Docker Desktop запусти: .\run-homework.ps1

$ErrorActionPreference = "Stop"
$ContainerName = "hw7-app"
$HostPort = 8080
$ReportFile = Join-Path $PSScriptRoot "README.md"

function Require-Docker {
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
        Write-Host "Docker не знайдено. Встанови Docker Desktop і перезапусти термінал." -ForegroundColor Red
        exit 1
    }
    docker info *> $null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Docker встановлено, але не запущено. Увімкни Docker Desktop і спробуй знову." -ForegroundColor Red
        exit 1
    }
}

function Cleanup-Container {
    docker rm -f $ContainerName 2>$null | Out-Null
}

Require-Docker
Cleanup-Container

$RunCmd = "docker run -d --name $ContainerName -p ${HostPort}:${HostPort} python:3.12-slim python -m http.server $HostPort"
Write-Host "Запуск контейнера..."
$ContainerId = Invoke-Expression $RunCmd
Start-Sleep -Seconds 2

$PsOutput = docker exec $ContainerName ps aux 2>&1
$TopOutput = docker top $ContainerName 2>&1
$InspectPid = docker inspect -f "{{.State.Pid}}" $ContainerName 2>&1

Write-Host "Зупинка контейнера..."
$StopOutput = docker stop $ContainerName 2>&1

$LogsOutput = docker logs $ContainerName 2>&1
$InspectExit = docker inspect -f "ExitCode={{.State.ExitCode}}, Status={{.State.Status}}, FinishedAt={{.State.FinishedAt}}" $ContainerName 2>&1

$report = @"
# Домашнє завдання 7 — Варіант A: Аналіз життєвого циклу контейнера

**Автор:** Наринська Неллі  
**Дата:** $(Get-Date -Format "yyyy-MM-dd")

---

## 1. Запуск контейнера

Команда:

``````bash
$RunCmd
``````

Результат:

``````
ID контейнера: $ContainerId
``````

Запущено Python HTTP-сервер у контейнері `python:3.12-slim`. Порт **$HostPort** проброшено на хост (`-p ${HostPort}:${HostPort}`).

---

## 2. Процес PID 1

### docker exec ps aux

``````
$PsOutput
``````

### docker top

``````
$TopOutput
``````

### PID процесу на хості

``````
$InspectPid
``````

### Пояснення

У контейнері **PID 1** — це процес **`python -m http.server $HostPort`**.

Чому саме він:
- Docker запускає одну головну команду з `docker run` — вона стає **init-процесом** (PID 1) у просторі імен контейнера.
- Поки PID 1 працює, контainer у стані **running**.
- Дочірні процеси (якщо з'являться) залежать від PID 1; коли він завершується — завершується й контейнер.

---

## 3. Зупинка контейнера

Команда:

``````bash
docker stop $ContainerName
``````

Результат:

``````
$StopOutput
``````

Стан після зупинки:

``````
$InspectExit
``````

### Який сигнал отримує процес

``docker stop`` надсилає процесу PID 1 сигнал **SIGTERM (15)** — «коректно завершись».

### Що буде, якщо процес ігнорує SIGTERM

1. Docker чекає **10 секунд** (за замовчуванням).
2. Якщо процес не завершився — надсилає **SIGKILL (9)**.
3. SIGKILL не можна ігнорувати — процес примусово завершується, контейнер переходить у **exited**.

---

## 4. Логи

Команда:

``````bash
docker logs $ContainerName
``````

Результат:

``````
$LogsOutput
``````

### Звідки беруться логи

- Docker перехоплює **stdout** і **stderr** головного процесу (PID 1).
- Зберігає їх у файловій системі Docker на хості (драйвер логування `json-file` за замовчуванням).
- ``docker logs`` читає ці збережені потоки — це не окремий «файл логів» всередині контейнера, а вивід процесу, який Docker зібрав.

---

## Висновок

| Питання | Відповідь |
|--------|-----------|
| Що визначає життя контейнера? | Життя **PID 1** (головного процесу). |
| Чому контейнер завершився? | ``docker stop`` надіслав **SIGTERM** → Python HTTP-сервер коректно завершився → PID 1 зник → контейнер **exited**. |

---

*Звіт згенеровано скриптом ``run-homework.ps1``.*
"@

Set-Content -Path $ReportFile -Value $report -Encoding UTF8
Write-Host "Done! Report saved: $ReportFile" -ForegroundColor Green
