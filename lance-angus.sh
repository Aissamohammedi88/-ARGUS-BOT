cat > ~/argus.sh <<'EOF'
#!/usr/bin/env bash
cd ~/argus_bot/argus_bot && . .venv/bin/activate; pkill -f argus.py; sleep 1
P=$(python3 -c 'import socket;s=socket.socket();s.bind(("",0));print(s.getsockname()[1])')
(sleep 3; xdg-open "http://127.0.0.1:$P/") &
python3 argus.py crawl --port $P --seeds "${1:-https://www.python.org}" --pages 100
read -p "Entrée pour fermer"
EOF
chmod +x ~/argus.sh && ~/argus.sh
