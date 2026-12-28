# Browser tests in a container, so Jenkins and GitHub Actions run them the same way.
FROM mcr.microsoft.com/playwright/python:v1.55.0-noble
WORKDIR /tests
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY *.py ./
CMD ["pytest", "-v", "--junitxml=/results/ui-tests.xml"]
