#!/bin/bash
# Скрипт для навантажувального тестування HAProxy + Nginx з діагностикою системи

# ====================================================================
# КОНФІГУРАЦІЯ
# ====================================================================

LB_IP="34.141.63.69"
WEB1_IP="34.107.77.229"
WEB2_IP="34.40.14.245"
USER="newuser" 
WEBUSER1="webuser1"
WEBUSER2="webuser2"
KEY_PATH="/home/logi/.ssh/ansible_gcp_key" 

# Параметри навантажувального тесту (Stress Test)
REQUESTS=10000 
CONCURRENCY=100
TEST_DURATION_SEC=60 # Час, необхідний для діагностики

# ====================================================================
# ПЕРЕВІРКА ТА ВСТАНОВЛЕННЯ ЗАЛЕЖНОСТЕЙ
# ====================================================================

check_and_install_ab() {
    if ! command -v ab &> /dev/null
    then
        echo "Попередження: 'ab' (Apache Bench) не знайдено. Встановлюємо пакет 'apache2-utils'..."
        # Оновлення кешу та встановлення пакету.
        # Вимагає sudo, оскільки скрипт запускається локально.
        sudo apt update > /dev/null 2>&1
        if sudo apt install -y apache2-utils; then
            echo "'ab' успішно встановлено."
        else
            echo "Помилка: Не вдалося встановити 'apache2-utils'. Переконайтесь у наявності прав sudo."
            exit 1
        fi
    else
        echo "'ab' вже встановлено. Продовжуємо."
    fi
}

check_and_install_ab
# ====================================================================
# ФУНКЦІЇ ДІАГНОСТИКИ (виконуються на віддалених хостах)
# ====================================================================

run_diagnostic() {
    local host_ip="$1"
    local host_name="$2"
    local ssh_user="$3" # <-- Додаємо користувача як 3-й аргумент
    local log_file="${host_name}_diag.log"

    echo "--- Діагностика на $host_name ($host_ip) ---" | tee "$log_file"

    # iostat вимагає root-прав (використовуємо sudo)
    ssh -i "$KEY_PATH" "$ssh_user"@"$host_ip" "sudo iostat -x 1 $TEST_DURATION_SEC" >> "$log_file" 2>&1 &
    DIAG_PIDS+=($!)

    # vmstat не вимагає sudo, але використовуємо той самий канал SSH
    ssh -i "$KEY_PATH" "$ssh_user"@"$host_ip" "vmstat 1 $TEST_DURATION_SEC" >> "$log_file" 2>&1 &
    DIAG_PIDS+=($!)
}

# ====================================================================
# ОСНОВНА ЛОГІКА
# ====================================================================

echo "=== ФАЗА 1: ЗАПУСК ДІАГНОСТИЧНИХ АГЕНТІВ ==="
DIAG_PIDS=()

# 1. LB-SERVER (Публічний IP, Користувач $USER)
run_diagnostic "$LB_IP" "LB-SERVER" "$USER"

# 2. WEB-1 (Приватний IP, Користувач $WEBUSER1)
run_diagnostic "$WEB1_IP" "WEB-1" "$WEBUSER1"

# 3. WEB-2 (Приватний IP, Користувач $WEBUSER2)
run_diagnostic "$WEB2_IP" "WEB-2" "$WEBUSER2"

echo "Пауза 5 секунд, щоб агенти почали збір даних..."
sleep 5

echo "=== ФАЗА 2: НАВАНТАЖУВАЛЬНЕ ТЕСТУВАННЯ (Apache Bench) ==="
echo "Запускаємо тест: $REQUESTS запитів, $CONCURRENCY одночасних користувачів на http://$LB_IP/"
echo ""
echo "--- РЕЗУЛЬТАТИ AB ---"

# Виконуємо навантажувальний тест та зберігаємо результати
ab -n "$REQUESTS" -c "$CONCURRENCY" "http://$LB_IP/" | tee ab_results.txt

TEST_RC=$?
if [ $TEST_RC -ne 0 ]; then
    echo "Помилка AB: Тестування завершилося з кодом $TEST_RC"
fi

echo "=== ФАЗА 3: ЗУПИНКА ТА ЗБІР ЛОГІВ ==="

# Очікуємо завершення діагностичних процесів
for pid in "${DIAG_PIDS[@]}"; do
    wait "$pid" 2>/dev/null
done

echo "Діагностика завершена. Дані збережено у файлах LB-SERVER_diag.log та WEB-1_diag.log."
echo "Звіт AB збережено у ab_results.txt."

# Виведення ключових метрик
echo ""
echo "--- ОСНОВНІ МЕТРИКИ AB (RPS та Latency) ---"
grep "Requests per second" ab_results.txt
grep "90%" ab_results.txt
grep "Failed requests" ab_results.txt

echo "=== ЗАВДАННЯ ЗАВЕРШЕНО ==="