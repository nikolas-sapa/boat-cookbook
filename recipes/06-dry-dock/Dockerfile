# Dry dock: a one-line JSON endpoint in a python:alpine container.
FROM python:3.12-alpine

# Everything comes from the Python standard library: no pip installs, no
# virtualenvs. serve.py answers GET with one line of JSON on port 8080.
COPY serve.py /app/serve.py
CMD ["python3", "/app/serve.py"]
