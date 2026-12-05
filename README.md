# CodeDesignPlus.Environment.Dev

Local resources to run the CodeDesignPlus microservices in `Development`.

## 1. Install the tools (once)

| System | Command |
|---|---|
| Windows (elevated PowerShell) | `./script-environment.ps1` |
| Ubuntu | `./install-tools.sh` |

Installs, among others, the .NET 10 SDK, PowerShell 7, Docker, the Vault CLI, Node.js and k6.

## 2. Start the resources and seed Vault

```powershell
./up.ps1 -Microservice ..\CodeDesignPlus.Net.Microservice.Catalogs
```

```bash
./up.sh ../CodeDesignPlus.Net.Microservice.Catalogs
```

The script starts `resources/docker-compose.yaml` and waits until Vault, Mongo, RabbitMQ and Redis are healthy. Then it
runs `tools/vault/config-vault` of each microservice passed:

- the AppRole;
- the KV `security-codedesignplus-keyvalue/<microservice>`;
- the dynamic Mongo and RabbitMQ credentials.

Pass several microservices to seed them all.

Vault runs in dev mode and keeps everything in memory: **run the script again after restarting Docker**. Running it
twice does no harm.

Add `-Sonar` (`--sonar` in bash) to also start SonarQube.

## 3. Run a microservice against them

```powershell
./run.ps1 ..\CodeDesignPlus.Net.Microservice.Catalogs\src\entrypoints\CodeDesignPlus.Net.Microservice.Catalogs.Rest
```

.NET reads every environment variable with a double underscore (`VAULT__ADDRESS`, `RABBITMQ__HOST`,
`GRPCCLIENTS__USER`...) as configuration, and it wins over `appsettings.Development.json`. A machine with such
variables, for example pointing to a cluster, would run the microservice against those servers.

`run.ps1` starts `dotnet run` without those variables and with `ASPNETCORE_ENVIRONMENT=Development`, only for that
process. Your machine and your terminal keep their variables. Use `-Keep NAME` to keep one, and pass `--no-build` or
other `dotnet run` arguments at the end.

## Services

| Service | Address | Credentials |
|---|---|---|
| Vault | http://localhost:8200 | token `root` |
| RabbitMQ | amqp://localhost:5672, UI http://localhost:15672 | `admin` / `password` |
| Mongo | mongodb://localhost:27017 | `admin` / `password` |
| Redis | localhost:6379 | — |
| OpenTelemetry Collector | gRPC http://localhost:4317, HTTP http://localhost:4318 | — |
| Grafana (Loki, Tempo, Prometheus) | http://localhost:3000 | anonymous |
| RedisInsight | http://localhost:5540 | — |
| SonarQube (`sonar` profile) | http://localhost:9000 | — |

The collector sends traces to Tempo, logs to Loki through OTLP, and metrics to Prometheus.

## Versions

Images are pinned in `resources/docker-compose.yaml`. Bump them on purpose, then check that `up.ps1` still finishes and
that a log and a trace reach Grafana.
