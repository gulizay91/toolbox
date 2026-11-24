POWERSHELL := powershell.exe -NoProfile -ExecutionPolicy Bypass

.PHONY: setup wsl zsh rabbitmq git-config nuget docker-elastic-kibana docker-mariadb docker-consul docker-redis docker-eventstore oh-my-posh consul redisinsight claude-statusline terminal-stats keep-awake \
	docker-elastic-kibana-stop docker-mariadb-stop docker-consul-stop docker-redis-stop docker-eventstore-stop \
	docker-elastic-kibana-down docker-mariadb-down docker-consul-down docker-redis-down docker-eventstore-down

# Git + .NET 8 SDK + .NET 10 SDK + Docker Desktop + Python. Must run from an elevated (Administrator) shell.
setup:
	$(POWERSHELL) -File default-setup.ps1

# Everything below is optional - each developer picks what they actually need.
wsl:
	$(POWERSHELL) -File scripts/wsl-ubuntu.ps1

zsh:
	$(POWERSHELL) -File scripts/oh-my-zsh.ps1

rabbitmq:
	$(POWERSHELL) -File scripts/rabbitmq.ps1

git-config:
	$(POWERSHELL) -File scripts/git-config.ps1

nuget:
	$(POWERSHELL) -File scripts/nuget-sources.ps1

docker-elastic-kibana:
	$(POWERSHELL) -File scripts/docker-elastic-kibana.ps1

docker-mariadb:
	$(POWERSHELL) -File scripts/docker-mariadb.ps1

docker-consul:
	$(POWERSHELL) -File scripts/docker-consul.ps1

docker-redis:
	$(POWERSHELL) -File scripts/docker-redis.ps1

docker-eventstore:
	$(POWERSHELL) -File scripts/docker-eventstore.ps1

oh-my-posh:
	$(POWERSHELL) -File scripts/oh-my-posh.ps1

consul:
	$(POWERSHELL) -File scripts/consul.ps1

redisinsight:
	$(POWERSHELL) -File scripts/redisinsight.ps1

claude-statusline:
	$(POWERSHELL) -File scripts/claude-statusline.ps1

terminal-stats:
	$(POWERSHELL) -File scripts/terminal-stats.ps1

keep-awake:
	$(POWERSHELL) -File scripts/keep-awake.ps1

# Stop containers, keep them (fast to start again). Runs docker directly, no PowerShell needed.
docker-elastic-kibana-stop:
	docker stop elasticsearch kibana

docker-mariadb-stop:
	docker stop mariadb-local

docker-consul-stop:
	docker stop consul-local

docker-redis-stop:
	docker stop redis-local

docker-eventstore-stop:
	docker stop eventstore-local

# Remove containers entirely (elasticsearch keeps its data, it's on the esdata1 volume).
docker-elastic-kibana-down:
	docker compose -f docker/elastic-kibana-local.yml down

docker-mariadb-down:
	docker compose -f docker/mariadb-local.yml down

docker-consul-down:
	docker compose -f docker/consul-local.yml down

docker-redis-down:
	docker compose -f docker/redis-local.yml down

docker-eventstore-down:
	docker compose -f docker/eventstore-local.yml down