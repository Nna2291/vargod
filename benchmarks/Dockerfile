FROM python:3.12-slim
WORKDIR /work
COPY benchmarks/requirements.txt ./requirements.txt
RUN pip install --no-cache-dir -r requirements.txt
COPY benchmarks/json_benchmark.py ./json_benchmark.py
ENTRYPOINT ["python", "json_benchmark.py"]
