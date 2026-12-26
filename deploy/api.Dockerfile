# The public service: Java API, the built UI and the papers. Build from the folder above the repos.
FROM node:24-slim AS ui
WORKDIR /ui
COPY search-ui/package.json search-ui/package-lock.json ./
RUN npm ci
COPY search-ui ./
RUN npm run build

FROM maven:3.9-eclipse-temurin-21 AS api
WORKDIR /api
COPY search-api/pom.xml .
COPY search-api/src src
RUN mvn -q -B -DskipTests package

FROM eclipse-temurin:21-jre
WORKDIR /app
COPY --from=api /api/target/search-api-0.1.0-SNAPSHOT.jar app.jar
COPY --from=ui /ui/dist static
COPY infra/data/arxiv-subset.jsonl papers.jsonl
ENV DATA_FILE=/app/papers.jsonl INDEX_DIR=/tmp/index SPRING_WEB_RESOURCES_STATIC_LOCATIONS=file:/app/static/
USER 1000
CMD ["java", "-XX:MaxRAMPercentage=70", "-jar", "app.jar"]
