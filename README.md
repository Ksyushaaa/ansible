# ANSİBLE CLUSTER DEPLOYMENT: WEB, BALANCER, MONITORING
## МЕТА ПРОЄКТУ

1.  **Розгортання:** Кластер з 1 LB (HAProxy) та 2 Web-серверами (Nginx).
2.  **Моніторинг:** Встановлення Prometheus, Grafana та Node Exporter.
3.  **Логування:** Встановлення централізованого стеку EFK (Elasticsearch, Fluentd, Kibana).

## СТРУКТУРА PLAYBOOK

Playbook розбитий на функціональні ролі для забезпечення чистоти та можливості повторного використання:

* **`common`:** Базове налаштування, безпека SSH, встановлення Node Exporter та Fluentd (агента).
* **`webserver`:** Встановлення Nginx та конфігурація тестової сторінки.
* **`loadbalancer`:** Встановлення та конфігурація HAProxy як балансувальника.
* **`monitoring`:** Встановлення центральних компонентів EFK, Prometheus та Grafana (виконується лише на LB-сервері).

## ВИМОГИ ДО ЗАПУСКУ

1.  **Ansible:** Встановлений на керуючій машині.
2.  **SSH Key:** Приватний ключ (`ansible_gcp_key`) має бути доступний.
3.  **GCP Firewall:** Відкриті порти TCP для зовнішнього доступу на LB-сервері:
    * `80` (Вебтрафік)
    * `3000` (Grafana)
    * `5601` (Kibana)
    * `9090` (Prometheus)
4.  **Права доступу:** Всі користувачі на VM мають налаштований доступ `sudo` **без пароля** (`NOPASSWD`).

## ІНСТРУКЦІЯ ЩОДО ЗАПУСКУ

Виконайте команду у кореневому каталозі проєкту:

```bash
ansible-playbook -i inventory.ini playbook.yml --private-key /path/to/your/.ssh/ansible_gcp_key
