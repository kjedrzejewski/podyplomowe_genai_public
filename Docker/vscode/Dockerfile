# Ten plik to przepis na obraz Dockera ze środowiskiem kursu:
# VS Code działający w przeglądarce i Python z potrzebnymi bibliotekami.
# Obraz buduje i uruchamia polecenie: docker compose up --build

# === Punkt wyjścia ===
# Gotowy obraz z code-serverem, czyli VS Code w przeglądarce
# https://coder.com/docs/code-server/FAQ
FROM codercom/code-server:latest

# === Python ===
# Programy systemowe instaluje administrator (root)
USER root
RUN apt-get update && apt-get install -y python3 python3-pip python3-venv

# Dalej działamy jako zwykły użytkownik o nazwie coder
# venv to osobne środowisko Pythona - biblioteki kursu nie mieszają się z systemowymi
USER coder
RUN python3 -m venv /home/coder/genai_venv

# === Biblioteki Pythona ===
# uv instaluje biblioteki tak jak pip, tylko dużo szybciej
RUN /home/coder/genai_venv/bin/pip install uv

# Lista bibliotek jest w pliku requirements.txt - żeby dodać nową, dopisz ją tam i przebuduj obraz
COPY --chown=coder:coder ./requirements.txt /tmp/requirements.txt

# Opcja --mount zachowuje pobrane pliki, więc przy następnym budowaniu nie trzeba ich ściągać od nowa
RUN --mount=type=cache,target=/home/coder/.cache/uv,uid=1000,gid=1000 \
    /home/coder/genai_venv/bin/uv pip install --python /home/coder/genai_venv/bin/python -r /tmp/requirements.txt

# PATH to lista katalogów z programami - dodajemy na początek środowisko kursu,
# żeby polecenie "python" uruchamiało Pythona z naszymi bibliotekami
ENV PATH="/home/coder/genai_venv/bin:$PATH"

# === Ustawienia VS Code ===
# config.yaml - ustawienia serwera, m.in. wejście bez hasła
# settings.json - ustawienia edytora, m.in. domyślne środowisko Pythona i ciemny motyw
COPY  --chown=coder:coder ./config.yaml /home/coder/.config/code-server/config.yaml
COPY  --chown=coder:coder ./settings.json /home/coder/.local/share/code-server/User/settings.json

# Rozszerzenia: obsługa Pythona i notebooków Jupytera
RUN code-server --install-extension ms-python.python
RUN code-server --install-extension ms-toolsai.jupyter

# Folder, który otwiera się na początku w przeglądarce: workspaces/main
WORKDIR /home/coder/workspaces/main

# === VS Code z komputera, podpięty przez Dev Containers ===
# Po podpięciu się do kontenera VS Code sam odczyta tę etykietę: zainstaluje wymienione
# rozszerzenia, a potem uruchomi skrypt, który otwiera folder workspaces/main
COPY --chown=coder:coder ./otworz_workspace.sh /home/coder/otworz_workspace.sh
LABEL devcontainer.metadata='[{ \
    "customizations": {"vscode": { \
        "extensions": ["ms-python.python", "ms-toolsai.jupyter"] \
    }}, \
    "postAttachCommand": "sh /home/coder/otworz_workspace.sh" \
}]'
