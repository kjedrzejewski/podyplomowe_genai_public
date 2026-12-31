# Otwiera folder z notebookami w oknie VS Code, które podpięło się do kontenera.
# Uruchamia go sam VS Code, zaraz po podpięciu (patrz LABEL w pliku Dockerfile).

# Wystarczy jeden raz - później VS Code sam pamięta, który folder był otwarty
if [ -e /tmp/workspace_otwarty ]; then exit; fi

# Każde okno VS Code czeka na polecenia w osobnym pliku .sock. Szukamy tylko plików nowszych
# niż ten znacznik czasu, żeby nie trafić do okna otwartego wcześniej, np. w przeglądarce
touch -d '5 seconds ago' /tmp/podpiecie

# Nowe okno zgłasza się po chwili, więc sprawdzamy co sekundę, najwyżej przez minutę
for proba in $(seq 60); do
    code=$(ls -t ~/.vscode-server/bin/*/bin/remote-cli/code | head -1)  # program, który steruje oknem
    for okno in $(find /tmp -name 'vscode-ipc-*.sock' -newer /tmp/podpiecie); do
        if VSCODE_IPC_HOOK_CLI=$okno $code -r /home/coder/workspaces/main; then
            touch /tmp/workspace_otwarty
            exit
        fi
    done
    sleep 1
done
