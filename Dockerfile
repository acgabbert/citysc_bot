FROM python:3.13-slim-bookworm

# Install system dependencies as root
RUN apt-get update && apt-get install -y \
    wget \
    libatomic1 \
    unzip \
    chromium \
    chromium-driver \
    xvfb \
    libgbm1 \
    libnss3 \
    libxss1 \
    libasound2 \
    libatk-bridge2.0-0 \
    libgtk-3-0 \
    fonts-noto-color-emoji \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Create a non-root user with UID 1000
RUN useradd -u 1000 -m botuser 

# Create required directories with proper permissions
RUN mkdir -p assets models markdown log png data && \
    chown -R 1000:1000 /app && \
    chmod 755 /app/assets && \
    chmod 755 /app/markdown && \
    chmod 755 /app/models && \
    chmod 755 /app/log && \
    chmod 755 /app/png && \
    chmod 755 /app/data

# Switch to UID 1000 for subsequent commands
USER 1000

# Copy requirements first to leverage Docker cache
COPY --chown=1000:1000 requirements.txt .
RUN pip install --user --no-cache-dir -r requirements.txt

# Install the Playwright browser (playwright itself is pinned in requirements.txt)
ENV PATH="/home/botuser/.local/bin:${PATH}"
RUN playwright install chromium

# Copy the source code
COPY --chown=1000:1000 *.py ./
COPY --chown=1000:1000 models/*.py ./models/
RUN rm -f config*.py
COPY --chown=1000:1000 *.sh ./

# Add the app directory to PYTHONPATH
ENV PYTHONPATH=/app

# Set Chrome options for running in container
ENV CHROME_OPTIONS="--headless --no-sandbox --disable-dev-shm-usage"

RUN chmod +x entrypoint.sh

# async_controller.py touches this file every minute while its event loop runs
HEALTHCHECK --interval=1m --timeout=10s --start-period=2m --retries=3 \
    CMD python -c "import os, sys, time; sys.exit(time.time() - os.path.getmtime('/tmp/citysc_bot.heartbeat') > 300)"

ENTRYPOINT ["/bin/bash", "./entrypoint.sh"]
CMD ["python", "async_controller.py"]
