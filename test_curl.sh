for i in {1..6}; do
  curl --max-time 3 -s http://35.246.155.197 | grep 'Web Server';
  sleep 1;
done
