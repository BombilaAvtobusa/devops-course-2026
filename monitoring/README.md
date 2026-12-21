# Мониторинг учебной ВМ

Скопируйте каталог на ВМ с Docker Engine и Docker Compose. Запустите `sudo docker compose up -d` и проверьте `sudo docker compose ps`.

Для доступа с управляющего узла пробросьте порты 3000 и 9090 через SSH. Например, `ssh -N -L 14300:127.0.0.1:3000 -L 14900:127.0.0.1:9090 devops@<vm>`. Откройте Grafana на `http://127.0.0.1:14300` и Prometheus на `http://127.0.0.1:14900`.

В Grafana настройте собственный пароль администратора. Импортируйте `dashboard.json` и укажите источник Prometheus с UID `prometheus-lab`, который Compose настраивает через `datasources.yml`.

`sudo docker compose down` остановит учебный стек. Именованные тома сохранят историю Prometheus и настройки Grafana.
